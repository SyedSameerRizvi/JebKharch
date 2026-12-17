// JebKharch bot proxy (AGENTS.md 8): one route, POST /chat.
// Holds the API key, adds the system prompt, stores and logs nothing.
import { SYSTEM_PROMPT } from "./prompt.js";

const GROQ_URL = "https://api.groq.com/openai/v1/chat/completions";

const MAX_BODY = 12_000; // bytes
const MAX_MESSAGES = 10;
const MAX_CHARS = 500; // per message, same cap as the app's text field

const json = (data, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json" },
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
    .map((m) => ({ role: m.role, content: m.content.slice(0, MAX_CHARS) }));
  while (msgs.length && msgs[0].role !== "user") msgs.shift();
  return msgs;
}

export default {
  async fetch(req, env) {
    const { pathname } = new URL(req.url);
    if (req.method !== "POST" || pathname !== "/chat") {
      return json({ error: "not found" }, 404);
    }
    // shortcut: shared token ships inside the APK, only stops random abuse; use real auth after the hackathon.
    if (!env.APP_TOKEN || req.headers.get("x-jeb-token") !== env.APP_TOKEN) {
      return json({ error: "unauthorized" }, 401);
    }

    const raw = await req.text();
    if (raw.length > MAX_BODY) return json({ error: "too large" }, 413);
    let body;
    try {
      body = JSON.parse(raw);
    } catch {
      return json({ error: "bad json" }, 400);
    }
    const messages = cleanMessages(body?.messages);
    const snapshot = body?.snapshot;
    if (!messages.length || messages.at(-1).role !== "user" ||
        !snapshot || typeof snapshot !== "object") {
      return json({ error: "bad request" }, 400);
    }

    // Code does the date math too: hours left per deadline (due is Karachi local time, UTC+5, no DST).
    if (Array.isArray(snapshot.upcoming)) {
      snapshot.upcoming = snapshot.upcoming.slice(0, 3).map((u) => {
        const ms = Date.parse(`${u?.due}:00+05:00`) - Date.now();
        return { kind: u?.kind, due: u?.due, hours_until_due: Number.isNaN(ms) ? null : Math.floor(ms / 3_600_000) };
      });
    }

    const now = new Date().toLocaleString("en-GB", {
      timeZone: "Asia/Karachi",
      dateStyle: "full",
      timeStyle: "short",
    });

    try {
      const res = await fetch(GROQ_URL, {
        method: "POST",
        headers: {
          authorization: `Bearer ${env.GROQ_API_KEY}`,
          "content-type": "application/json",
        },
        body: JSON.stringify({
          model: env.MODEL || "openai/gpt-oss-120b",
          // Reasoning model: keep thinking short (8 s app timeout) and out of the reply.
          reasoning_effort: "low",
          reasoning_format: "hidden",
          max_completion_tokens: 1024, // includes reasoning tokens; replies are 1-3 sentences
          messages: [
            {
              role: "system",
              content: `${SYSTEM_PROMPT}\n\nCurrent time (Asia/Karachi): ${now}\n<snapshot>\n${JSON.stringify(snapshot)}\n</snapshot>`,
            },
            ...messages,
          ],
        }),
      });
      if (!res.ok) {
        // Status only, never the request body.
        console.error("llm call failed", res.status);
        return json({ error: "upstream" }, 502);
      }
      const data = await res.json();
      const reply = data?.choices?.[0]?.message?.content?.trim();
      // Empty reply: the app shows its offline fallback instead.
      return reply ? json({ reply }) : json({ error: "empty" }, 502);
    } catch (e) {
      console.error("llm call failed", e?.name);
      return json({ error: "upstream" }, 502);
    }
  },
};
