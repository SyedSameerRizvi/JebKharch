// Jebby (Jugaar app) bot proxy (AGENTS.md 8): one route, POST /chat.
// Holds the API key, adds the system prompt, stores and logs nothing.
import { SYSTEM_PROMPT } from "./prompt.js";
import { NUDGE, checkReply, safeEqual, sanitizeSnapshot, stripControl, tidyReply } from "./guard.js";

const GROQ_URL = "https://api.groq.com/openai/v1/chat/completions";

const MAX_BODY = 12_000; // bytes
const MAX_MESSAGES = 10;
const MAX_CHARS = 500; // per message, same cap as the app's text field
const LLM_TIMEOUT_MS = 6_500; // answer before the app's 8 s timeout
const RETRY_BEFORE_MS = 3_500; // only retry a bad reply if there's time left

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

async function askGroq(env, messages) {
  const res = await fetch(GROQ_URL, {
    method: "POST",
    signal: AbortSignal.timeout(LLM_TIMEOUT_MS),
    headers: {
      authorization: `Bearer ${env.GROQ_API_KEY}`,
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model: env.MODEL || "openai/gpt-oss-120b",
      // Reasoning model: keep thinking short (8 s app timeout) and out of the reply.
      reasoning_effort: "low",
      reasoning_format: "hidden",
      max_completion_tokens: 1024, // includes reasoning tokens; replies are 2-4 sentences
      messages,
    }),
  });
  if (!res.ok) throw new Error(`status ${res.status}`);
  const data = await res.json();
  return tidyReply(data?.choices?.[0]?.message?.content ?? "");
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
      {
        role: "system",
        content: `${SYSTEM_PROMPT}\n\nCurrent time (Asia/Karachi): ${now}\n<snapshot>\n${JSON.stringify(snapshot)}\n</snapshot>`,
      },
      ...messages,
    ];
    // Numbers the user typed (or today's date) may be echoed back.
    const userTexts = [now, ...messages.filter((m) => m.role === "user").map((m) => m.content)];

    const started = Date.now();
    try {
      let reply = await askGroq(env, chat);
      let problem = checkReply(reply, snapshot, userTexts);
      if (problem && Date.now() - started < RETRY_BEFORE_MS) {
        console.error(`guard:${problem}`); // reason code only, never content
        reply = await askGroq(env, [
          ...chat,
          { role: "assistant", content: reply || "..." },
          { role: "system", content: `Rewrite your last reply. ${NUDGE[problem]}` },
        ]);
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
