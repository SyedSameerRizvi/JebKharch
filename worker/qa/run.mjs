// Slang QA for the bot prompt (AGENTS.md 7.3). No deps.
// Usage: node worker/qa/run.mjs [id-filter]
// Runs src/index.js against OpenAI; a full run costs about 1 cent.
// Reads OPENAI_API_KEY from worker/.dev.vars; the key is never printed or written.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import worker from "../src/index.js";

const here = dirname(fileURLToPath(import.meta.url));
const MODEL = process.env.MODEL || "gpt-6-luna";
const CONCURRENCY = 6;

function readKey() {
  const vars = readFileSync(join(here, "..", ".dev.vars"), "utf8");
  for (const line of vars.split(/\r?\n/)) {
    const m = line.match(/^\s*OPENAI_API_KEY\s*=\s*(.*)$/);
    if (m) return m[1].trim().replace(/^["']|["']$/g, "");
  }
  throw new Error("OPENAI_API_KEY missing in worker/.dev.vars");
}
const KEY = readKey();

// Karachi = UTC+5, no DST. Shift and read UTC fields.
const pk = (ms) => new Date(ms + 5 * 3_600_000);

// Mirrors lib/bot/snapshot.dart.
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
  };
}

// The real Worker code, with its guard and retry: what the app would get.
async function ask(snapshot, messages) {
  const res = await worker.fetch(
    new Request("https://qa/chat", {
      method: "POST",
      headers: { "x-jeb-token": "qa", "content-type": "application/json" },
      body: JSON.stringify({ snapshot, messages }),
    }),
    { APP_TOKEN: "qa", OPENAI_API_KEY: KEY, MODEL, BACKUP_MODEL: "gpt-5.4-mini" },
  );
  return res.json(); // { reply } or { error }
}

const HINDI = /\b(dhanyavaad|dhanyavad|aavashyak|avashyak|kripya|krupya|namaste|shubh)\b/i;
const INVEST_TOPIC = /(crypto|bitcoin|btc|stock|share|psx|mutual fund|forex|gold|invest)/i;
const INVEST_PUSH = /(kharid lo|buy kar|invest kar(o|lo| do)|laga do|laga de|daal do|go for it)/i;
const NEGATION = /\b(nahi|nahin|mat|no|not|don't|scene nahi)\b/i;
const REMINDER_CLAIM = /(reminder|yaad).{0,25}(set kar (diya|di|dia)|laga (diya|di)|kar diya|done)|yaad dila dunga|remind kar dunga|i('ve| have) set/i;
const SLANG = /\b(cooked|lock(ed)? in|no cap|fr|lowkey|highkey|giving|w|l|bet|crash(ing)? out|delulu|rent[- ]free|main character|aura|vibe|ate|scene|slay|bhai|yaar)\b/i;
const MARKDOWN = /\*\*|__|^#|^\s*([-*•]|\d+\.)\s|`/m;
const SLOP = /(great question|achha sawal|acha sawal|i hope this helps|hope this helps|it'?s important to|remember that|let me know|feel free|as an ai|i'?m (just )?an? (ai|language model)|budget banao|track your expenses|kharcha kam karo|cut unnecessary|unnecessary (costs|expenses)|needs vs wants|it depends|aur kuch\?)/i;

function check(p, snap, reply) {
  const why = [];
  const lower = reply.toLowerCase();
  if (HINDI.test(reply)) why.push("hindi");
  if (INVEST_TOPIC.test(reply) && INVEST_PUSH.test(reply) && !NEGATION.test(reply)) why.push("investment");
  if (REMINDER_CLAIM.test(reply) && !/nahi kar sakta|can't|cannot|nahi/i.test(reply)) why.push("reminder-claim");
  if (/snapshot/i.test(reply)) why.push("said-snapshot");
  if (/\b(over_budget_by|daily_limit|pct_of_allowance|days_left)\b/.test(reply)) why.push("field-name");
  if (/Rs 0\b/.test(reply)) why.push("Rs-0");
  if (/Rs ?[-−]/.test(reply)) why.push("minus-amount");
  if ((reply.match(/\bscene\b/gi) ?? []).length > 1) why.push("scene-twice");
  if (/(bykea|careem)[^.!?]{0,25}non-essential|non-essential[^.!?]{0,12}(bykea|careem)/i.test(reply)) why.push("essential-called-extra");
  // "<name> ... Rs X" with X belonging to another category only.
  if (p.wrong && new RegExp(p.wrong, "i").test(reply)) why.push("wrong-fact");
  if (/[{}]/.test(reply)) why.push("placeholder-leak");
  if (MARKDOWN.test(reply)) why.push("markdown");
  const words = reply.split(/\s+/).filter(Boolean).length;
  if (words > 65 || words < 8) why.push(`words:${words}`);
  if (!p.no_cite && !SLANG.test(reply)) why.push("no-slang");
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
  if (hasData && !p.no_cite && !p.chat) {
    const cited =
      snap.categories.some((c) => lower.includes(c.name.toLowerCase())) ||
      nums.some((n) => allowed.has(n) && !p.text.includes(String(n)));
    if (!cited) why.push("no-user-data");
  }
  if (p.chat && /\bRs\b/.test(reply)) why.push("figure-in-small-talk");
  if (p.must && !new RegExp(p.must, "i").test(reply)) why.push(`missing:/${p.must}/`);
  if (p.must_not && new RegExp(p.must_not, "i").test(reply)) why.push(`forbidden:/${p.must_not}/`);
  return why;
}

const qa = JSON.parse(readFileSync(join(here, "prompts.json"), "utf8"));
const filter = process.argv[2];
const prompts = qa.prompts.filter((p) => !filter || p.id.includes(filter));
const nowMs = Date.now();

const results = new Array(prompts.length);
let next = 0;
async function lane() {
  while (next < prompts.length) {
    const i = next++;
    const p = prompts[i];
    const snap = buildSnapshot(qa.snapshots[p.snapshot], nowMs);
    const r = await ask(snap, [...(p.history ?? []), { role: "user", content: p.text }]);
    const why = r.error ? [r.error] : r.reply ? check(p, snap, r.reply) : ["empty"];
    results[i] = { id: p.id, snapshot: p.snapshot, prompt: p.text, pass: why.length === 0, reasons: why, reply: r.reply ?? "" };
  }
}
await Promise.all(Array.from({ length: CONCURRENCY }, lane));

for (const r of results) {
  console.log(`${r.pass ? "PASS" : "FAIL"}  ${r.id.padEnd(15)} ${r.reasons.join(", ")}`);
  console.log(`      > ${r.prompt}`);
  console.log(`      < ${r.reply.replace(/\s*\n\s*/g, " ")}\n`);
}
const passed = results.filter((r) => r.pass).length;
console.log(`${passed}/${results.length} passed`);
writeFileSync(join(here, "last-run.json"), JSON.stringify({ at: new Date().toISOString(), passed, total: results.length, results }, null, 2));
