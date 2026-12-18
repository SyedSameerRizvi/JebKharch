// Jebby (Jugaar app) bot proxy (AGENTS.md 8): one route, POST /chat.
// Holds the API key, adds the system prompt, stores and logs nothing.
import { systemMessage } from "./prompt.js";
import { NUDGE, checkReply, safeEqual, sanitizeSnapshot, stripControl, tidyReply } from "./guard.js";

const LLM_URL = "https://api.openai.com/v1/chat/completions";

const MAX_BODY = 12_000; // bytes
const MAX_MESSAGES = 10;
const MAX_CHARS = 500; // per message, same cap as the app's text field
const LLM_TIMEOUT_MS = 6_500; // for the whole answer, before the app's 8 s timeout
const SECOND_TRY_MS = 2_200; // replies take 1 to 3 s, but now and then one hangs
const RETRY_BEFORE_MS = 4_000; // only retry a bad reply if there's time left

const json = (data, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: {
      "content-type": "application/json",
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    },
  });

// Last 10 user/assistant text messages, starting with a user turn.
function cleanMessages(raw) {
  if (!Array.isArray(raw)) return [];
  const msgs = raw
    .filter(
      (m) =>
        m &&
        (m.role === "user" || m.role === "assistant") &&
        typeof m.content === "string" &&
        m.content.trim(),
    )
    .slice(-MAX_MESSAGES)
    .map((m) => ({ role: m.role, content: stripControl(m.content.slice(0, MAX_CHARS)) }));
  while (msgs.length && msgs[0].role !== "user") msgs.shift();
  return msgs;
}

async function ask(env, messages, signal, model = env.MODEL) {
  const res = await fetch(LLM_URL, {
    method: "POST",
    signal,
    headers: {
      authorization: `Bearer ${env.OPENAI_API_KEY}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model,
      reasoning_effort: "none", // the app waits 8 s at most
      store: false, // keep chats out of the OpenAI dashboard
      max_completion_tokens: 300, // replies are 2 or 3 sentences
      messages,
    }),
  });
  if (!res.ok) throw new Error(`status ${res.status}`);
  const data = await res.json();
  return tidyReply(data?.choices?.[0]?.message?.content ?? "");
}

// Failed, or nothing yet: ask the backup model too (when one model hangs, asking
// it again hangs as well) and take the faster reply.
async function askFast(env, messages, signal) {
  const first = ask(env, messages, signal);
  const reply = await Promise.race([
    first.catch(() => null),
    new Promise((done) => setTimeout(done, SECOND_TRY_MS)),
  ]);
  if (reply != null) return reply;
  return Promise.any([first, ask(env, messages, signal, env.BACKUP_MODEL)]).catch((e) => {
    throw e.errors[1];
  });
}

export default {
  async fetch(req, env) {
    const { pathname } = new URL(req.url);
    if (req.method !== "POST" || pathname !== "/chat") {
      return json({ error: "not found" }, 404);
    }
    // Per-IP limit (wrangler.toml [[ratelimits]]); absent in tests, skipped.
    if (env.RATE_LIMITER) {
      const key = req.headers.get("cf-connecting-ip") || "unknown";
      const { success } = await env.RATE_LIMITER.limit({ key });
      if (!success) return json({ error: "rate limited" }, 429);
    }
    // shortcut: shared token ships inside the APK, only stops random abuse; use real auth after the hackathon.
    if (!env.APP_TOKEN || !safeEqual(req.headers.get("x-jeb-token") ?? "", env.APP_TOKEN)) {
      return json({ error: "unauthorized" }, 401);
    }
    if (!(req.headers.get("content-type") ?? "").toLowerCase().startsWith("application/json")) {
      return json({ error: "unsupported media type" }, 415);
    }

    // Cap in UTF-8 bytes, not JS chars (Urdu/emoji are 2-4 bytes each).
    if (Number(req.headers.get("content-length")) > MAX_BODY) {
      return json({ error: "too large" }, 413);
    }
    const buf = await req.arrayBuffer();
    if (buf.byteLength > MAX_BODY) return json({ error: "too large" }, 413);
    const raw = new TextDecoder().decode(buf);
    let body;
    try {
      body = JSON.parse(raw);
    } catch {
      return json({ error: "bad json" }, 400);
    }
    const messages = cleanMessages(body?.messages);
    if (!messages.length || messages.at(-1).role !== "user" ||
        !body?.snapshot || typeof body.snapshot !== "object") {
      return json({ error: "bad request" }, 400);
    }
    const snapshot = sanitizeSnapshot(body.snapshot);

    const now = new Date().toLocaleString("en-GB", {
      timeZone: "Asia/Karachi",
      dateStyle: "full",
      timeStyle: "short",
    });
    const chat = [
      { role: "system", content: systemMessage(snapshot, now) },
      ...messages,
    ];
    // Numbers the user typed (or today's date) may be echoed back.
    const userTexts = [now, ...messages.filter((m) => m.role === "user").map((m) => m.content)];

    const started = Date.now();
    const signal = AbortSignal.timeout(LLM_TIMEOUT_MS);
    try {
      let reply = await askFast(env, chat, signal);
      let problem = checkReply(reply, snapshot, userTexts);
      if (problem && Date.now() - started < RETRY_BEFORE_MS) {
        console.error(`guard:${problem}`); // reason code only, never content
        reply = await ask(env, [
          ...chat,
          { role: "assistant", content: reply || "..." },
          { role: "system", content: `Rewrite your last reply. ${NUDGE[problem]}` },
        ], signal, env.BACKUP_MODEL);
        problem = checkReply(reply, snapshot, userTexts);
      }
      if (problem) {
        console.error(`guard:${problem}`);
        return json({ error: "guardrail" }, 502); // app shows its offline reply
      }
      return json({ reply });
    } catch (e) {
      // Status or error name only, never the request body.
      console.error("llm call failed", e?.name === "Error" ? e.message : e?.name);
      return json({ error: "upstream" }, 502);
    }
  },
};
