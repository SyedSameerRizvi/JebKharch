# JebKharch Advisor Bot

How the bot works, what it can and can't do, and what's left. Read `AGENTS.md` first. It is the source of truth, and this doc points back to its sections.

## What it is

The bot is a Gen Z month-end survival coach. It speaks Roman Urdu and English and answers from **the user's own saved data**: allowance, monthly categories and upcoming deadlines. The user never re-types their expenses in chat. If they save "Bykea Rs 1,200" in the Kharcha tab, the next bot reply already knows it, because the app re-reads the database before **every** message.

## Tech stack

| Part | Choice |
|---|---|
| App side | Flutter + Dart, `flutter_riverpod` (plain providers, no codegen), `sqflite`, `http` |
| Proxy | Cloudflare Worker (`worker/`), plain JS, no runtime dependencies; `wrangler` for dev and deploy |
| LLM | Groq, OpenAI-compatible API, model **`openai/gpt-oss-120b`** with `reasoning_effort: "low"` and `reasoning_format: "hidden"` |
| Offline brain | `lib/bot/fallback.dart`: scripted replies, no network |

**Why Groq gpt-oss-120b:** the team's Groq key has no Llama access (`llama-3.3-70b-versatile` returns 404). gpt-oss-120b with low, hidden reasoning answers in about 1 s, well inside the app's 8 s timeout.

## Data flow

```
User types message
  -> ChatNotifier.send()               lib/providers/bot_provider.dart
  -> loadSnapshot(db)                  fresh read: allowance, categories, reminders
  -> buildSnapshot()                   lib/bot/snapshot.dart  (ALL money math here)
  -> BotService.reply(snapshot, last 10 msgs)   lib/services/bot_service.dart
       no BOT_URL / error / timeout 8s / non-200 / empty -> fallbackReply()
  -> POST {BOT_URL}/chat  header x-jeb-token
       Worker: validate, cap sizes, add hours_until_due, add system prompt
       -> Groq -> { "reply": "..." }
  -> reply appended to in-memory chat (never saved)
```

## Files

| File | Role |
|---|---|
| `lib/bot/snapshot.dart` | `BotSnapshot` + `buildSnapshot()`. Computes `total`, `free`, `over_budget_by`, `days_left` (including today), `daily_limit` (`free ~/ days_left`, floor), `pct_of_allowance`, and `daily_limit_if_dropped` for each category. Categories are sorted most expensive first. A negative allowance is clamped to 0. |
| `lib/bot/fallback.dart` | `fallbackReply(snapshot, message)`: the offline reply, built only from snapshot numbers. Handles reminder requests, no data, a named category ("Netflix rakhun?"), over budget, and the daily limit. Always appends the next deadline. |
| `lib/bot/greetings.dart` | `greeting(snapshot, nickname:)`: the scripted, instant greeting shown on Home and in chat. |
| `lib/services/bot_service.dart` | HTTP client for the Worker. **Never throws.** Every failure path returns the fallback. Sends at most the last 10 messages. |
| `lib/providers/bot_provider.dart` | `botServiceProvider`, `loadSnapshot`, `snapshotProvider` (for the greeting), and `chatProvider` (in-memory history; `waiting` is true while the last message is the user's). |
| `lib/screens/chat/chat_screen.dart` | The Bot tab UI: greeting intro, suggested questions, bubbles, "Thinking…", input (max 500 chars), and an online/offline label. |
| `lib/screens/chat/budget_summary.dart`, `pocket_avatar.dart` | Chat UI pieces: the budget card and the painted avatar. |
| `worker/src/index.js` | Proxy, one route `POST /chat` (details below). |
| `worker/src/prompt.js` | System prompt: persona, number rules, deadline rules, limits. |
| `worker/wrangler.toml` | Worker config; `MODEL` var. |
| `test/bot_test.dart` | Unit tests: snapshot math, formatting, fallback, greeting, and BotService with `MockClient`. |
| `test/chat_screen_test.dart` | Widget tests for the chat screen, including 360 dp with large text. |

## Snapshot sent to the proxy

```json
{
  "allowance": 25000,
  "categories": [
    {"name": "Bykea", "cost": 1200, "pct_of_allowance": 4, "daily_limit_if_dropped": 1700},
    {"name": "Netflix", "cost": 1200, "pct_of_allowance": 4, "daily_limit_if_dropped": 1700}
  ],
  "total": 2400, "pct_of_allowance": 9, "free": 22600, "over_budget_by": 0,
  "days_left": 14, "daily_limit": 1614,
  "upcoming": [{"kind": "assignment", "due": "2026-12-19T23:59"}]
}
```

- `upcoming` holds the next **3** not-done reminders due within **7 days**: **kind + due only, never the title** (AGENTS.md 3.9).
- The Worker adds `hours_until_due` to each item, so the model never works out dates.
- Pct values are `null` when the allowance is 0.

## The Worker (`worker/src/index.js`)

| Check | Result |
|---|---|
| Not `POST /chat` | 404 |
| `x-jeb-token` ≠ `APP_TOKEN` secret | 401 |
| Body > 12,000 bytes | 413 |
| Bad JSON, no user message last, or no snapshot | 400 |
| Groq error or empty reply | 502 (the app then shows the fallback) |
| OK | 200 `{ "reply": "..." }` |

- Messages are cleaned to the last 10 user/assistant turns, 500 chars each, starting with a user turn.
- The system prompt gets the current Karachi time plus `<snapshot>…</snapshot>`.
- **It logs the status only, never request bodies, and stores nothing.**
- Secrets: `GROQ_API_KEY` and `APP_TOKEN` via `npx wrangler secret put`. For local dev they go in `worker/.dev.vars`, which is gitignored. **Never commit it.**
- `x-jeb-token` is a demo shortcut, not real auth: the token ships inside the APK.

## Capabilities

**The bot can:**
- Quote the user's exact costs by name, their % of allowance, free money, and the daily limit until month-end.
- Answer "X rakhun ya chor dun?" with the daily limit if X is dropped (`daily_limit_if_dropped`).
- Say plainly when the user is over budget and by how much, and suggest cutting the biggest category.
- Link money to deadlines ("assignment kal due hai…"), but only when one is due within 48 hours or the user asks about time.
- Notice when the user states a cost that differs from the saved one, use the saved number, and tell them to update Kharcha.
- Work fully offline: same numbers, scripted wording, and the next deadline included.

**The bot cannot, by design:**
- Do any math itself. The prompt forbids calculating; it may only quote snapshot numbers (AGENTS.md 3.12).
- Create, edit or schedule reminders. It points the user to the Reminders tab and never claims it set one.
- Write to the database at all. It is read-only.
- See reminder titles, the user's name, or anything outside the snapshot and the chat.
- Give investment, crypto, loan or betting advice.
- Remember past chats. History lives in memory and is gone when the app closes.

## Running it

```bash
# App, offline bot only
flutter run

# App with the online bot
flutter run --dart-define=BOT_URL=https://<worker>.workers.dev --dart-define=BOT_TOKEN=<token>

# Worker locally (needs worker/.dev.vars with GROQ_API_KEY and APP_TOKEN)
cd worker && npm install && npx wrangler dev
curl -X POST localhost:8787/chat -H "x-jeb-token: <token>" -H "content-type: application/json" \
  -d '{"snapshot":{"allowance":25000,"categories":[],"total":0},"messages":[{"role":"user","content":"kitna bacha hai?"}]}'

# Deploy
cd worker && npx wrangler login && npx wrangler secret put GROQ_API_KEY \
  && npx wrangler secret put APP_TOKEN && npx wrangler deploy
```

With no `BOT_URL`, the app never makes a network call.

## Status (18 Dec 2026)

**Done**
- Snapshot, fallback, greeting, BotService, chat provider, and the chat screen in the Bot tab (4-tab shell).
- Worker on Groq, tested live: exact numbers in every reply, refused to set a reminder, refused crypto advice, flagged a mismatched cost, correct deadline wording after the `hours_until_due` fix.
- `flutter analyze` clean, `flutter test` green, debug APK builds.

**Left**
- [ ] Deploy the Worker and build the APK with `BOT_URL` and `BOT_TOKEN`.
- [ ] Slang QA: 30+ prompts through the proxy. Reject Hindi-only words, rudeness, investment advice, and "reminder set" claims (AGENTS.md 7.3).
- [ ] Have someone outside the team rate 10 replies for cringe (AGENTS.md 4).
- [ ] Test on a real phone, including airplane mode (demo step 6).
- [ ] Rotate the Groq key after the hackathon. It was shared in chat during development.

## Rules a change must keep

1. Money is an `int` in PKR, never a `double`. New figures are computed in `snapshot.dart` and only quoted by the LLM.
2. Nothing new leaves the phone. Only the snapshot + last 10 messages go to the proxy; no titles, names or analytics.
3. `BotService.reply` must never throw and must never hang longer than the timeout.
4. A new snapshot field needs a unit test in `test/bot_test.dart` and a line in `worker/src/prompt.js` explaining it.
5. No API key in the app or in git.
