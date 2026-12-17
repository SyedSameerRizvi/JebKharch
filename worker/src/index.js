// JebKharch bot proxy (AGENTS.md 8): one route, POST /chat.
// Holds the API key, adds the system prompt, stores and logs nothing.
import Anthropic from "@anthropic-ai/sdk";
import { SYSTEM_PROMPT } from "./prompt.js";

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

    const now = new Date().toLocaleString("en-GB", {
      timeZone: "Asia/Karachi",
      dateStyle: "full",
      timeStyle: "short",
    });

    try {
      const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY });
      const res = await client.messages.create({
        model: env.MODEL || "claude-haiku-5-5",
        max_tokens: 2048,
        output_config: { effort: "low" }, // short chat replies; the app times out at 8 s
        system: [
          { type: "text", text: SYSTEM_PROMPT },
          {
            type: "text",
            text: `Current time (Asia/Karachi): ${now}\n<snapshot>\n${JSON.stringify(snapshot)}\n</snapshot>`,
          },
        ],
        messages,
      });
      if (res.stop_reason === "refusal") return json({ error: "refused" }, 502);
      const reply = res.content
        .filter((b) => b.type === "text")
        .map((b) => b.text)
        .join("")
        .trim();
      // Empty reply: the app shows its offline fallback instead.
      return reply ? json({ reply }) : json({ error: "empty" }, 502);
    } catch (e) {
      // Status only, never the request body.
      console.error("llm call failed", e?.status ?? e?.name);
      return json({ error: "upstream" }, 502);
    }
  },
};
