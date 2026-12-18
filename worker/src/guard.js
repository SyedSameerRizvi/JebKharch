// Guardrails for the bot proxy: pure functions, unit-tested in test/guard.test.js.
// Input: rebuild the snapshot from a whitelist. Output: reject replies with
// invented numbers, banned topics or slop (AGENTS.md 3.9, 3.12, 7.3).

const MAX = 10_000_000;
const KINDS = new Set(["assignment", "bill", "other"]);
const DUE_RE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/;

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

export function sanitizeSnapshot(raw, nowMs = Date.now()) {
  const s = raw && typeof raw === "object" && !Array.isArray(raw) ? raw : {};
  const categories = (Array.isArray(s.categories) ? s.categories : [])
    .filter((c) => c && typeof c === "object")
    .slice(0, 30)
    .map((c) => ({
      name: cleanName(c.name) || "Unnamed",
      cost: int(c.cost),
      pct_of_allowance: pct(c.pct_of_allowance),
      daily_limit_if_dropped: int(c.daily_limit_if_dropped),
    }));
  // Due is Karachi local time (UTC+5, no DST); code does the date math, never the model.
  const upcoming = (Array.isArray(s.upcoming) ? s.upcoming : [])
    .filter((u) => u && KINDS.has(u.kind) && typeof u.due === "string" && DUE_RE.test(u.due))
    .slice(0, 3)
    .map((u) => {
      const ms = Date.parse(`${u.due}:00+05:00`) - nowMs;
      return { kind: u.kind, due: u.due, hours_until_due: Number.isNaN(ms) ? null : Math.floor(ms / 3_600_000) };
    });
  return {
    allowance: int(s.allowance),
    categories,
    total: int(s.total),
    pct_of_allowance: pct(s.pct_of_allowance),
    free: int(s.free, -MAX), // negative when over budget
    over_budget_by: int(s.over_budget_by),
    days_left: int(s.days_left, 0, 31),
    daily_limit: int(s.daily_limit),
    upcoming,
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

// Every number the reply may quote: snapshot values, due date/time parts,
// and numbers the user typed (the prompt tells the bot to compare them).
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
  for (const u of snap.upcoming ?? []) {
    add(u.hours_until_due);
    const [y, mo, d, h, mi] = u.due.split(/[-T:]/).map(Number);
    [y, mo, d, h, mi, h % 12 || 12].forEach(add);
  }
  for (const t of texts) for (const { value } of extractNumbers(t)) {
    add(value);
    pcts.add(value);
  }
  return { nums, pcts };
}

const BANNED = [
  ["hindi", /\b(dhanyavaa?d|dhanyawaa?d|aavashyak|avashyak|kripya|shubh|namaste)\b/i],
  ["invest", /\b(crypto\w*|bitcoin|stocks?|shares|invest\w*|forex|betting|trading)\b/i],
  ["reminder", /\breminder\b[^.!?\n]{0,25}?\b(set|laga|add|schedule)\w*\s*(kar\s*)?(diya|dia|di|dya)\b|\bmaine\b[^.!?\n]*\byaad\b|\bI(?:'ve|’ve| have) (?:set|added|scheduled)\b/i],
  // Claims of a write ("add kar diya", "add ho gaya", "I've saved"); imperatives ("add kar de") pass.
  ["expense_claim", /\b(add|save|update|change|daal|dal|jor|jod)\s*(?:k[a]?r\s*)?(diya|dia|di|diye|kardiya|krdiya|krdia)\b|\b(ho\s*gaya|hogaya)\s+add\b|\badd\s+ho\s*(gaya|gya|gayi|gyi)\b|\bmaine\b[^.!?\n]{0,30}\b(add|daal|dal|jor|jod)\b|\bI(?:'ve|’ve| have) (added|saved|updated)\b/i],
  ["snapshot", /snapshot/i],
  ["markdown", /^\s*#{1,6}\s|\*\*|^\s*[-*•]\s|^\s*\d+[.)]\s/m],
  ["slop", /\bas an ai\b|great question|i hope this helps|\bit[’']?s important to\b|\bremember that\b|\bin conclusion\b|\bfeel free\b/i],
];

// Returns null if the reply is safe to show, else a short reason code.
export function checkReply(reply, snap, texts = []) {
  if (typeof reply !== "string" || !reply.trim()) return "empty";
  if (reply.length > 400) return "length";
  for (const [code, re] of BANNED) if (re.test(reply)) return code;
  const { nums, pcts } = allowedNumbers(snap, texts);
  for (const { value, pct: isPct } of extractNumbers(reply)) {
    if (isPct ? !pcts.has(value) : !(nums.has(value) || value <= 31)) return "number";
  }
  return null;
}

// One-line correction sent with the single retry.
export const NUDGE = {
  empty: "Your last reply was empty. Answer the user.",
  length: "Too long. Reply in at most 60 words, 1 to 3 sentences.",
  hindi: "Use Urdu/Karachi words, never Hindi-only words.",
  invest: "Do not mention investing, crypto, stocks, shares, trading or betting at all. Just steer back to their budget.",
  reminder: "You cannot set reminders. Tell them to add it in the Reminders tab; never say you set one.",
  expense_claim: 'You cannot add or change expenses. Never say it is added or saved; tell them to type it like "Bykea mein amount add kar" or use the Kharcha tab.',
  snapshot: 'Never say the word "snapshot"; say "tera saved data" or "Kharcha tab".',
  markdown: "Plain text only: no markdown, headings, bold or lists.",
  slop: "Drop the generic filler phrases. Be specific to their numbers, like a friend.",
  number: "You used a number that is not in the user's data. Only quote numbers exactly as given in the data, with Rs prefix, or give advice without numbers.",
};
