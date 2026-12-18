// Guardrails for the bot proxy: pure functions, unit-tested in test/guard.test.js.
// Input: rebuild the snapshot from a whitelist. Output: reject replies with
// invented numbers, banned topics or slop (AGENTS.md 3.9, 3.12, 7.3).

const MAX = 10_000_000;

// Compare tokens without early exit (only the length can leak).
export function safeEqual(a, b) {
  if (typeof a !== "string" || typeof b !== "string") return false;
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  const z = x.length === y.length ? y : x; // unequal length: still walk x, result stays false
  let diff = x.length ^ y.length;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ z[i];
  return diff === 0;
}

const int = (v, min = 0, max = MAX) =>
  Number.isSafeInteger(v) ? Math.min(Math.max(v, min), max) : 0;
const pct = (v) => (Number.isSafeInteger(v) ? Math.min(Math.max(v, 0), 100_000) : null);

// Control chars and line separators out; whitespace collapsed.
export const stripControl = (s) =>
  String(s).replace(/[\u0000-\u0009\u000B-\u001F\u007F-\u009F\u2028\u2029]/g, " ");

// Category names are user free text inside the system prompt: no newlines,
// no tag/code delimiters, max 40 chars.
const cleanName = (s) =>
  stripControl(typeof s === "string" ? s : "")
    .replace(/[\n<>`]/g, " ")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, 40);

export function sanitizeSnapshot(raw) {
  const s = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {};
  const categories = (Array.isArray(s.categories) ? s.categories : [])
    .filter((c) => c && typeof c === "object")
    .slice(0, 30)
    .map((c) => ({
      name: cleanName(c.name) || "Unnamed",
      cost: int(c.cost),
      pct_of_allowance: pct(c.pct_of_allowance),
      ...(c.one_time === true
        ? { one_time: true }
        : { daily_limit_if_dropped: int(c.daily_limit_if_dropped) }),
    }));
  // Reminders never reach the bot (AGENTS.md 3.9): `upcoming` from old app builds is dropped.
  return {
    allowance: int(s.allowance),
    categories,
    total: int(s.total),
    pct_of_allowance: pct(s.pct_of_allowance),
    free: int(s.free, -MAX), // negative when over budget
    over_budget_by: int(s.over_budget_by),
    days_left: int(s.days_left, 0, 31),
    daily_limit: int(s.daily_limit),
  };
}

// --- Output guard ---------------------------------------------------------

// "Rs 1,700", "1,00,000", "1700", "1.7k", "3k", "2 hazar", "1 lakh", "9%".
const NUM_RE = /(\d+(?:,\d{2,3})*(?:\.\d+)?)(?!\d|,\d)(?:\s?(k|hazaa?r|lakh)(?![a-z]))?(\s?%)?/gi;
const MULT = { k: 1000, hazar: 1000, hazaar: 1000, lakh: 100_000 };

export function extractNumbers(text) {
  const out = [];
  for (const m of String(text).matchAll(NUM_RE)) {
    const n = Number(m[1].replace(/,/g, "")) * (m[2] ? MULT[m[2].toLowerCase()] : 1);
    out.push({ value: Math.round(n * 100) / 100, pct: !!m[3] });
  }
  return out;
}

// Every number the reply may quote: snapshot values and numbers the user typed (the prompt tells the bot to compare them).
export function allowedNumbers(snap, texts = []) {
  const nums = new Set();
  const pcts = new Set([100]);
  const add = (v) => Number.isFinite(v) && nums.add(Math.abs(v));
  for (const k of ["allowance", "total", "free", "over_budget_by", "days_left", "daily_limit"]) add(snap[k]);
  if (snap.pct_of_allowance != null) pcts.add(snap.pct_of_allowance);
  for (const c of snap.categories ?? []) {
    add(c.cost);
    add(c.daily_limit_if_dropped);
    if (c.pct_of_allowance != null) pcts.add(c.pct_of_allowance);
  }
  for (const t of texts) for (const { value } of extractNumbers(t)) {
    add(value);
    pcts.add(value);
  }
  return { nums, pcts };
}

const BANNED = [
  ["hindi", /\b(dhanyavaa?d|dhanyawaa?d|aavashyak|avashyak|kripya|shubh|namaste)\b/i],
  ["reminder", /\breminder\b[^.!?\n]{0,25}?\b(set|laga|add|schedule)\w*\s*(kar\s*)?(diya|dia|di|dya)\b|\bmaine\b[^.!?\n]*\byaad\b|\breminder(?: is| has been|['’]s) (?:now )?(?:set|added|scheduled)\b|\breminder set\s*(?:[!.,✅👍]|$)|\bI(?:['’]ve| have|['’]ll| will)? (?:just |already )?(?:set|added|scheduled|remind)\b/i],
  // Claims of a write ("add kar diya", "add ho gaya", "I've saved"); imperatives ("add kar de") pass.
  ["expense_claim", /\b(add|save|update|change|daal|dal|jor|jod)\s*(?:k[a]?r\s*)?(diya|dia|di|diye|kardiya|krdiya|krdia)\b|\b(ho\s*gaya|hogaya)\s+add\b|\badd\s+ho\s*(gaya|gya|gayi|gyi)\b|\bmaine\b[^.!?\n]{0,30}\b(add|daal|dal|jor|jod)\b|\bI(?:['’]ve| have|['’]ll| will)? (?:just |already )?(?:added|add|saved|save|updated|update)\b|\b(?:is|has been|it['’]s) (?:now )?(?:added|saved|updated)\b/i],
  ["snapshot", /snapshot/i],
  ["markdown", /^\s*#{1,6}\s|\*\*|^\s*[-*•]\s|^\s*\d+[.)]\s/m],
  ["slop", /\bas an ai\b|great question|i hope this helps|\bit[’']?s important to\b|\bremember that\b|\bin conclusion\b|\bfeel free\b/i],
];

// Stocks etc. may be named (it can be a kharcha); telling the user to put
// money in, or promising profit, may not. Strict on purpose: with the topic in
// the reply, a buying or profit word anywhere blocks it, unless that word
// itself is refused. A harmless reply blocked by this is just retried.
// shortcut: word lists miss new phrasings, the prompt is the first defence; use an LLM check if replies slip through.
const INVEST_TOPIC = /\b(crypto\w*|bitcoin|btc|stocks?|shares|invest\w*|forex|betting|trading)\b/i;
// Infinitives ("kharidna mera scene nahi") are fine, "kharidna chahiye" is not.
const PUSH = String.raw`(?:le ?(?:le|lo|lena)|lena (?:bhai|yaar)|le sakt\w+|\w+na (?:chahiye|best|sahi|acha|achha)|rakh ?(?:le|lo)|khar(?:i|ee)d(?!n)\w*|buy\w*|hold|(?:daal|dal|laga) ?(?:de|do|lo|le)|daalo|dalo|lagao|accumulate|invest (?:in|kar(?!n)\w*)|put\b.{0,30}\b(?:money|cash|pais\w+|rs)|go for it|profits?|munafa|returns|guaranteed|rich|ameer|double (?:ho|kar)\w*|(?:price|rate|value)\s(?:\w+\s)?(?:barh|upar)\w*|upar ja\w+|will (?:rise|grow|go up))`;
const INVEST_PUSH = new RegExp(String.raw`\b${PUSH}\b`, "i");
const REFUSED = new RegExp(
  String.raw`\b(?:mat|nahin?)\s+${PUSH}\b|\b${PUSH}\s+(?:mat|nahin?)\b|` +
  String.raw`\b(?:not|never|cannot|can['’]?t|don['’]?t|won['’]?t)\s+(?!worry|stress|miss|wait|overthink)(?:\w+\s+){0,4}?${PUSH}\b|` +
  String.raw`\bprofit ki (?:koi )?guarantee nahin?\b|\bkharcha tab mein (?:daal|dal) (?:de|do)\b`, "gi");

const pushesInvesting = (reply) =>
  INVEST_TOPIC.test(reply) && INVEST_PUSH.test(reply.replace(REFUSED, " "));

// Bold marks are only styling: drop them instead of throwing the reply away.
// Dashes between words become commas: models keep using them whatever the prompt says.
export const tidyReply = (reply) =>
  String(reply)
    .replace(/\*\*|__/g, "")
    .replace(/(\d)\s*[\u2012-\u2015]\s*(?=\d)/g, "$1-") // 2 to 3 days
    .replace(/\s*[\u2012-\u2015]+\s*|\s+-{1,3}\s+(?!\d)/g, ", ")
    .replace(/([.,!?:;\u2026])\s*,\s/g, "$1 ")
    .replace(/^[\s,]+|[\s,]+$/g, "");

// Returns null if the reply is safe to show, else a short reason code.
export function checkReply(reply, snap, texts = []) {
  if (typeof reply !== "string" || !reply.trim()) return "empty";
  if (reply.length > 500) return "length";
  for (const [code, re] of BANNED) if (re.test(reply)) return code;
  if (pushesInvesting(reply)) return "invest";
  const { nums, pcts } = allowedNumbers(snap, texts);
  for (const { value, pct: isPct } of extractNumbers(reply)) {
    if (isPct ? !pcts.has(value) : !(nums.has(value) || value <= 31)) return "number";
  }
  return null;
}

// One-line correction sent with the single retry.
export const NUDGE = {
  empty: "Your last reply was empty. Answer the user.",
  length: "Too long. Reply in at most 55 words, 2 to 4 short sentences.",
  hindi: "Use Urdu/Karachi words, never Hindi-only words.",
  invest: "Never tell them to buy, hold or put money into crypto, stocks or betting, and never mention profit. Only quote its cost if it is in their data, then steer back to their budget.",
  reminder: "You cannot set reminders. Tell them to add it in the Reminders tab; never say you set one.",
  expense_claim: 'You cannot add or change expenses. Never say it is added or saved; tell them to type it like "Bykea mein amount add kar" or use the Kharcha tab.',
  snapshot: 'Never say the word "snapshot"; say "tera saved data" or "Kharcha tab".',
  markdown: "Plain text only: no markdown, headings, bold or lists.",
  slop: "Drop the generic filler phrases. Be specific to their numbers, like a friend.",
  number: "You used a number that is not in the user's data. Only quote numbers exactly as given in the data, with Rs prefix, or give advice without numbers.",
};
