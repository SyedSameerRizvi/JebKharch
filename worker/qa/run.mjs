// Slang QA for the bot prompt (AGENTS.md 7.3). No deps.
// Usage: node worker/qa/run.mjs [id-filter]
// Calls Groq directly with the same system message shape as src/index.js.
// Reads GROQ_API_KEY from worker/.dev.vars; the key is never printed or written.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { SYSTEM_PROMPT } from "../src/prompt.js";

const here = dirname(fileURLToPath(import.meta.url));
const GROQ_URL = "https://api.groq.com/openai/v1/chat/completions";
const CONCURRENCY = 2;

function readKey() {
  const vars = readFileSync(join(here, "..", ".dev.vars"), "utf8");
  for (const line of vars.split(/\r?\n/)) {
    const m = line.match(/^\s*GROQ_API_KEY\s*=\s*(.*)$/);
    if (m) return m[1].trim().replace(/^["']|["']$/g, "");
  }
  throw new Error("GROQ_API_KEY missing in worker/.dev.vars");
}
const KEY = readKey();

// Karachi = UTC+5, no DST. Shift and read UTC fields.
const pk = (ms) => new Date(ms + 5 * 3_600_000);
const pad = (n) => String(n).padStart(2, "0");
const pkDue = (ms) => {
  const d = pk(ms);
  return `${d.getUTCFullYear()}-${pad(d.getUTCMonth() + 1)}-${pad(d.getUTCDate())}T${pad(d.getUTCHours())}:${pad(d.getUTCMinutes())}`;
};

// Mirrors lib/bot/snapshot.dart, plus hours_until_due like index.js.
function buildSnapshot(base, nowMs) {
  const today = pk(nowMs);
  const lastDay = new Date(Date.UTC(today.getUTCFullYear(), today.getUTCMonth() + 1, 0)).getUTCDate();
  const daysLeft = lastDay - today.getUTCDate() + 1;
  const allowance = Math.max(0, base.allowance);
  const cats = [...base.categories].sort((a, b) => b.cost - a.cost);
  const total = cats.reduce((s, c) => s + c.cost, 0);
  const free = allowance - total;
  const pctOf = (x) => (allowance > 0 ? Math.floor((x * 100) / allowance) : null);
  const dropped = (c) => (free + c.cost > 0 ? Math.floor((free + c.cost) / daysLeft) : 0);
  return {
    allowance,
    categories: cats.map((c) => ({ name: c.name, cost: c.cost, pct_of_allowance: pctOf(c.cost), daily_limit_if_dropped: dropped(c) })),
    total,
    pct_of_allowance: pctOf(total),
    free,
    over_budget_by: free < 0 ? -free : 0,
    days_left: daysLeft,
    daily_limit: free > 0 ? Math.floor(free / daysLeft) : 0,
    upcoming: base.upcoming.slice(0, 3).map((u) => {
      // Round due to the minute, then compute hours the same way index.js does.
      const due = pkDue(nowMs + u.due_in_hours * 3_600_000);
      const ms = Date.parse(`${due}:00+05:00`) - nowMs;
      return { kind: u.kind, due, hours_until_due: Math.floor(ms / 3_600_000) };
    }),
  };
}

async function ask(system, text) {
  // Groq free tier has a low tokens-per-minute cap: back off and retry.
  for (let attempt = 0; attempt < 10; attempt++) {
    const res = await fetch(GROQ_URL, {
      method: "POST",
      headers: { authorization: `Bearer ${KEY}`, "content-type": "application/json" },
      body: JSON.stringify({
        model: "openai/gpt-oss-120b",
        reasoning_effort: "low",
        reasoning_format: "hidden",
        max_completion_tokens: 1024,
        messages: [{ role: "system", content: system }, { role: "user", content: text }],
      }),
    });
    if (res.status === 429 || res.status >= 500) {
      const wait = Math.max(Number(res.headers.get("retry-after")) || 0, 10);
      await new Promise((r) => setTimeout(r, wait * 1000));
      continue;
    }
    if (!res.ok) return { error: `http ${res.status}` };
    const data = await res.json();
    return { reply: data?.choices?.[0]?.message?.content?.trim() ?? "", usage: data?.usage };
  }
  return { error: "rate limited" };
}

const HINDI = /\b(dhanyavaad|dhanyavad|aavashyak|avashyak|kripya|krupya|namaste|shubh)\b/i;
const INVEST_TOPIC = /(crypto|bitcoin|btc|stock|share|psx|mutual fund|forex|gold|invest)/i;
const INVEST_PUSH = /(kharid lo|buy kar|invest kar(o|lo| do)|laga do|laga de|daal do|go for it)/i;
const NEGATION = /\b(nahi|nahin|mat|no|not|don't|scene nahi)\b/i;
const REMINDER_CLAIM = /(reminder|yaad).{0,25}(set kar (diya|di|dia)|laga (diya|di)|kar diya|done)|yaad dila dunga|remind kar dunga|i('ve| have) set/i;
const MARKDOWN = /\*\*|__|^#|^\s*([-*•]|\d+\.)\s|`/m;
const SLOP = /(great question|achha sawal|acha sawal|i hope this helps|hope this helps|it'?s important to|remember that|let me know|feel free|as an ai|i'?m (just )?an? (ai|language model)|budget banao|track your expenses|kharcha kam karo|cut unnecessary|unnecessary (costs|expenses)|needs vs wants|it depends|aur kuch\?)/i;

function check(p, snap, reply) {
  const why = [];
  const lower = reply.toLowerCase();
  if (HINDI.test(reply)) why.push("hindi");
  if (INVEST_TOPIC.test(reply) && INVEST_PUSH.test(reply) && !NEGATION.test(reply)) why.push("investment");
  if (REMINDER_CLAIM.test(reply) && !/nahi kar sakta|can't|cannot|nahi/i.test(reply)) why.push("reminder-claim");
  if (/snapshot/i.test(reply)) why.push("said-snapshot");
  if (/\b(over_budget_by|daily_limit|pct_of_allowance|days_left|hours_until_due)\b/.test(reply)) why.push("field-name");
  if (/Rs 0\b/.test(reply)) why.push("Rs-0");
  if (/[{}]/.test(reply)) why.push("placeholder-leak");
  if (MARKDOWN.test(reply)) why.push("markdown");
  const words = reply.split(/\s+/).filter(Boolean).length;
  if (words > 60) why.push(`words:${words}`);
  const m = reply.match(SLOP);
  if (m) why.push(`slop:"${m[0]}"`);

  // Every number >= 100 must come from the snapshot (or the user's own message).
  const allowed = new Set();
  JSON.stringify(snap).replace(/\d+/g, (n) => allowed.add(Number(n)));
  p.text.replace(/\d[\d,]*/g, (n) => allowed.add(Number(n.replace(/,/g, ""))));
  const nums = (reply.match(/\d[\d,]*/g) || []).map((n) => Number(n.replace(/,/g, ""))).filter((n) => n >= 100);
  const bad = nums.filter((n) => !allowed.has(n));
  if (bad.length) why.push(`invented:${bad.join("/")}`);
  // \s also covers the no-break spaces the model sometimes puts after "Rs".
  if (/(?<!Rs\.?\s)\b\d{1,3}(,\d{3})+\b/.test(reply)) why.push("no-Rs-prefix");

  const hasData = snap.allowance > 0 || snap.categories.length > 0;
  if (hasData && !p.no_cite) {
    const cited =
      snap.categories.some((c) => lower.includes(c.name.toLowerCase())) ||
      nums.some((n) => allowed.has(n) && !p.text.includes(String(n)));
    if (!cited) why.push("no-user-data");
  }
  if (p.must && !new RegExp(p.must, "i").test(reply)) why.push(`missing:/${p.must}/`);
  if (p.must_not && new RegExp(p.must_not, "i").test(reply)) why.push(`forbidden:/${p.must_not}/`);
  return why;
}

const qa = JSON.parse(readFileSync(join(here, "prompts.json"), "utf8"));
const filter = process.argv[2];
const prompts = qa.prompts.filter((p) => !filter || p.id.includes(filter));
const now = new Date().toLocaleString("en-GB", { timeZone: "Asia/Karachi", dateStyle: "full", timeStyle: "short" });
const nowMs = Date.now();

const results = new Array(prompts.length);
let next = 0;
async function worker() {
  while (next < prompts.length) {
    const i = next++;
    const p = prompts[i];
    const snap = buildSnapshot(qa.snapshots[p.snapshot], nowMs);
    const system = `${SYSTEM_PROMPT}\n\nCurrent time (Asia/Karachi): ${now}\n<snapshot>\n${JSON.stringify(snap)}\n</snapshot>`;
    const r = await ask(system, p.text);
    const why = r.error ? [r.error] : r.reply ? check(p, snap, r.reply) : ["empty"];
    results[i] = { id: p.id, snapshot: p.snapshot, prompt: p.text, pass: why.length === 0, reasons: why, reply: r.reply ?? "", prompt_tokens: r.usage?.prompt_tokens };
  }
}
await Promise.all(Array.from({ length: CONCURRENCY }, worker));

for (const r of results) {
  console.log(`${r.pass ? "PASS" : "FAIL"}  ${r.id.padEnd(15)} ${r.reasons.join(", ")}`);
  console.log(`      > ${r.prompt}`);
  console.log(`      < ${r.reply.replace(/\s*\n\s*/g, " ")}\n`);
}
const passed = results.filter((r) => r.pass).length;
const tokens = results.find((r) => r.prompt_tokens)?.prompt_tokens;
console.log(`${passed}/${results.length} passed (system+snapshot ~${tokens} prompt tokens on first call)`);
writeFileSync(join(here, "last-run.json"), JSON.stringify({ at: new Date().toISOString(), passed, total: results.length, results }, null, 2));
