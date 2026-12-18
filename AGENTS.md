# JebKharch — project guide for all agents

> **JebKharch** (جیب خرچ, "pocket money"): a Gen Z **month-end survival coach** for Pakistani university students. It tells you how to make your pocket money last, around your deadlines. It is **not** an expense tracker.
> Working title was MMA (Money Management Advisor). Team: BanaoExpress.

This file is the single source of truth. Codex reads it directly; Claude reads it through `CLAUDE.md`.
If a decision changes, update it **here** in the same PR.

---

## 1. Context

- **Event:** hackathon, **Thu 17 Dec 2026 10:00 PM → Sun 20 Dec 2026 10:00 PM (PKT)**. 72 hours.
- **Goal:** impress the judges with a polished, working demo. Not a store launch.
- **Users:** university students in Karachi / Pakistan.
- **Platform:** Android first (Flutter, so iOS is possible later; not in scope).

## 2. Team and roles

| Who | Role |
|---|---|
| **Claude** (Claude Code) | Main developer: architecture, database, notifications, bot service, proxy, core logic. Commits on feature branches. |
| **Codex** | Reviewer + UI developer: reviews Claude's branches, fixes bugs and analyzer errors, owns visual design and screen polish, pushes branches and opens PRs on GitHub. |
| **Human devs (2)** | Test on a real phone, own the pitch, **merge PRs**. Nothing reaches `main` without a human merge. |

## 3. Product decisions (settled)

1. **Three modules:** Advisor Bot, Reminders, Categories.
2. **Nothing is automated.** The app never creates reminders, categories or expenses by itself. No reading SMS, email, or other apps. Everything is typed in by the user.
   - **Exception, decided 18 Dec: add an expense from chat.** The user can type "Bykea mein 500 mazeed add kar" or "naya kharcha 2000 Turf ka" in the Bot tab. The **app parses this locally in Dart** (`lib/bot/actions.dart`, no LLM), shows a proposal with **Confirm / Cancel**, and writes to SQLite **only after the user taps Confirm**. The LLM never writes anything and must never claim it added or saved something; the Worker guard rejects such replies. Reminders stay read-only from chat (item 9).
3. **Privacy is priority #1.** All data stays on the phone (SQLite). No login, no account, no analytics, no crash reporting that sends data.
4. **Categories = monthly costs.** A category is `name + monthly cost in PKR` (e.g. Netflix Rs 1,100, Bykea Rs 4,000 estimated). No per-transaction logging in v1.
5. **The bot reads categories from the database**, so the user never re-types their expenses in chat.
6. **Reminders are user-made**: title + due date/time (e.g. "OS assignment, 20 Dec 11:59 PM"). As the date gets close, a local notification pops up.
7. **Bot tone:** Gen Z slang, greets and talks in that style.
8. **The bot is the hero** (council verdict, 16 Dec). Categories and Reminders exist to feed it. Spend about half the build hours on the bot's prompt, persona and chat UI; the other screens can be plain.
9. **Reminders feed the bot**, so money and deadlines are one app, not two: e.g. "assignment kal due hai aur tu Foodpanda pe 3k uda raha hai? lock in bhai". Council verdict, 17 Dec:
   - **Notifications are fully local.** They are scheduled and shown on-device with fixed text; no LLM call, zero tokens.
   - **The bot reads reminders, never writes them.** No creating, editing or scheduling reminders from chat. If the user asks ("kal 5 baje yaad dila dena"), the bot says to add it in the Reminders tab; it must never claim it set one.
   - **The bot gets only the type and due time** of the next **3** not-done reminders due within **7 days**. Never the title (free text can hold personal info, e.g. "Ammi hospital bill").
10. **Honest privacy pitch:** "Your data is stored only on your phone. The bot gets just your category costs and upcoming deadline dates, with no name or account, and nothing is saved. Offline mode sends nothing." Never claim "nothing leaves the phone" while the online bot exists.
11. **Positioning vs Batwa** (council verdict, 16 Dec). [Batwa](https://play.google.com/store/apps/details?id=com.batwa.app) is an existing Pakistani app that auto-reads bank SMS/PDFs on-device to show past spending. Line: **"Batwa tells you where your money went. JebKharch tells you how to make it last."** We look forward (allowance, fixed costs, deadlines, Rs/day), Batwa looks backward. Privacy is *not* our differentiator (Batwa is on-device too). Never build features that look like Batwa-lite.
12. **Code does the math, the LLM only phrases it.** Every rupee figure (totals, free money, daily limit, % of allowance) is computed in Dart and sent in the snapshot. The system prompt forbids the model from calculating or inventing numbers; it may only quote snapshot values. A wrong number on stage ends the pitch.

## 4. Defaults assumed (not yet confirmed by the humans — confirm or change)

- [ ] Reminder lead time: user picks **1 day / 3 hours / 1 hour before / at due time**, default 1 day.
- [ ] One **monthly allowance** number asked on first launch (the bot compares spending to it).
- [ ] Slang is a **Roman Urdu + English mix** ("bhai Netflix aur Spotify dono? ek chor de, fr fr").
- [ ] Bot = **real LLM via a tiny proxy** (Cloudflare Worker) + **scripted fallback** replies when offline.
- [x] Bot sees only: allowance, category names + costs, type + due time of the next 3 reminders (no titles, see section 3 item 9). No name, no phone number. The proxy stores nothing.
- [ ] Demo on a **real Android phone**, mirrored to the projector with `scrcpy`.
- [ ] Hackathon rules allow setup before the start but no feature code. **Check the rules page.** Also check the theme and judging criteria.
- [ ] **Validate the pitch claim** "students spend mostly cash, JazzCash and money from parents, which bank SMS misses": ask 5 to 10 classmates before saying it on stage.
- [ ] Get someone outside the team to read 10 bot replies and say if the slang feels natural or cringe/condescending.

## 5. Tech stack

| Layer | Choice | Note |
|---|---|---|
| App | Flutter (stable) + Dart | |
| IDE | Android Studio + Flutter/Dart plugins | Emulator for dev, real phone for demo |
| Database | `sqflite` | 3 small tables, raw SQL, no code generation |
| State | `flutter_riverpod` | Plain providers, no codegen |
| Notifications | `flutter_local_notifications` + `timezone` + `flutter_timezone` | Scheduled on-device, works offline |
| HTTP | `http` | Bot calls to the proxy |
| Charts (nice-to-have) | `fl_chart` | Spending pie on home |
| Bot proxy | Cloudflare Worker (`worker/`) | Holds the LLM API key as a secret |
| LLM | **Groq `openai/gpt-oss-120b`** (decided 17 Dec) | Via the Worker; key in Worker secret `GROQ_API_KEY` |

Do not add packages beyond this list without a one-line reason in the PR.

## 6. Data model (SQLite)

```sql
CREATE TABLE settings   (key TEXT PRIMARY KEY, value TEXT NOT NULL);
-- keys: allowance (int PKR), nickname (optional, for greeting), onboarded ('1')

CREATE TABLE categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  monthly_cost INTEGER NOT NULL CHECK (monthly_cost >= 0),  -- whole PKR, never double
  emoji TEXT,
  created_at INTEGER NOT NULL                               -- epoch ms
);

CREATE TABLE reminders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,                     -- also the notification id
  title TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'assignment',                  -- assignment | bill | other
  due_at INTEGER NOT NULL,                                  -- epoch ms
  remind_before_min INTEGER NOT NULL DEFAULT 1440,          -- 1440 | 180 | 60 | 0
  done INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE messages (                                     -- bot chat, on-device only (db v2)
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  role TEXT NOT NULL CHECK (role IN ('user','assistant')),
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL                               -- epoch ms
);
```

Money is always **integer rupees**. Never use `double` for money.

## 7. Modules

### 7.1 Categories
- List, add, edit, delete. Fields: name, monthly cost (PKR), emoji.
- Quick-pick chips for common ones: Bykea, Careem, Netflix, Spotify, YouTube Premium, Foodpanda, Mobile package, Canteen, Petrol.
- Shows monthly total and % of allowance.
- Onboarding must take about 30 seconds: allowance, then tap preset chips with prefilled typical amounts (editable). This is the answer to "who types all this in?".

### 7.2 Reminders
- List (upcoming first, overdue highlighted, done at the bottom), add, edit, delete, mark done.
- On save: schedule a notification at `due_at - remind_before_min`. On edit: cancel and reschedule. On delete or done: cancel.
- If the trigger time is already past, do not schedule; show "due soon" in the list instead.
- **Demo helper:** a hidden "in 1 minute" lead time (enabled via a long-press on the app title) so the notification can fire live on stage.
- Android specifics:
  - Ask `POST_NOTIFICATIONS` permission (Android 13+) the first time the user saves a reminder.
  - Use exact alarms (`SCHEDULE_EXACT_ALARM`) if granted, else `inexactAllowWhileIdle`.
  - Register the plugin's boot receiver (`RECEIVE_BOOT_COMPLETED`) so notifications survive a reboot.
  - Timezone: `Asia/Karachi` from `flutter_timezone`.

### 7.3 Advisor Bot
- **Home greeting:** scripted, local, instant (e.g. "Assalam o alaikum bestie 👋 Rs 5,100 already gaya subscriptions mein, 20% of your jeb kharch. Not bad, not great 💀").
- **Chat screen:** the user types; the app sends a **snapshot** + the chat history to the proxy:

```json
{
  "snapshot": {
    "allowance": 25000,
    "categories": [{"name": "Netflix", "cost": 1100}, {"name": "Bykea", "cost": 4000}],
    "total": 5100,
    "upcoming": [{"kind": "assignment", "due": "2026-12-20T23:59"}]
  },
  "messages": [{"role": "user", "content": "kya main Spotify bhi le loon?"}]
}
```

- The proxy adds the system prompt (persona + rules: Gen Z Roman Urdu/English, short replies, concrete rupee numbers, no investment advice, no judging) and returns `{ "reply": "..." }`.
- **Offline / error / timeout (8 s):** reply from `lib/bot/fallback.dart` (canned slang tips computed from the snapshot). The demo must never show a stack trace or spinner forever.
- **Chat history is saved on the phone** (SQLite `messages` table, newest 500 kept) so the user can scroll back through past questions and advice after a restart (decided 18 Dec). It never leaves the phone except the last 10 messages sent with each bot request. A "Clear chat" button deletes it.
- **Real advice, not just roasts.** Computed in Dart, never by the model (section 3, item 12). The snapshot also carries `free = allowance - total` and `daily_limit = free / days left in the month` (integer PKR, floor). The bot uses it: "survive till month-end: Rs 650/day max".
- **Deadlines in advice:** the bot mentions upcoming deadlines only when one is within 48 hours or the question is about time (see section 3, item 9). The offline fallback also quotes the next deadline, so airplane-mode demo step 6 keeps the money + deadline link.
- **Slang QA:** by Friday night, run 30+ test prompts through the proxy. Reject replies that use Hindi-only words ("dhanyavaad", "aavashyak", "kripya"; Urdu/Karachi words like "shukriya", "zaroorat" are what we want), are rude about the user, give investment advice, or claim to have set a reminder. Fix the system prompt until they pass.

## 8. Bot proxy (`worker/`)

- One Cloudflare Worker, one route: `POST /chat`.
- API key in a Worker secret. **Never** put any key in the Flutter app or in git.
- Does not log request bodies. Caps input size and message count (last 10 messages).
- Simple shared header token to stop random abuse during the hackathon (shortcut: not real auth; fine for a demo).

## 9. Folder layout

```
lib/
  main.dart
  app.dart                 # theme, routes
  db/database.dart         # open db, migrations, queries
  models/                  # category.dart, reminder.dart
  providers/               # riverpod providers
  services/notifications.dart
  services/bot_service.dart
  bot/fallback.dart
  bot/greetings.dart
  screens/onboarding/ home/ categories/ reminders/ chat/
  widgets/
worker/                    # Cloudflare Worker (bot proxy)
test/
```

## 10. Git workflow

1. `main` is protected by convention: only humans merge into it.
2. **Claude** builds a feature on `feat/<short-name>` (e.g. `feat/reminders-db`), commits, runs `flutter analyze` + `flutter test`, then writes a handoff note in the last commit message: what's done, what's left, how to test.
3. **Codex** checks out that branch, reviews (checklist below), fixes errors, does UI polish, commits, pushes, and opens a PR to `main` with `gh pr create`.
4. **A human** tests on a phone and merges.
5. Only one agent works on a branch at a time. Never force-push `main`. Never commit secrets, `.env`, keystores or `worker/.dev.vars`.
6. Commit messages: imperative, short (`Add reminder scheduling`). **No AI attribution lines** (no `Co-Authored-By`, no "Generated with" footers) in commits or PRs.

## 11. Codex review checklist

- [ ] `flutter analyze` clean, `flutter test` green, app builds (`flutter build apk --debug`).
- [ ] No money stored or computed as `double`.
- [ ] No data leaves the phone except the bot snapshot in section 7.3. No new network calls, no analytics.
- [ ] No API key or secret in the app or the repo.
- [ ] Notifications: scheduled on save, rescheduled on edit, cancelled on delete/done; past times not scheduled.
- [ ] Bot: offline/timeout falls back to scripted replies; no crash with zero categories or zero allowance.
- [ ] Every input validated: empty names, negative or absurd costs, due dates in the past.
- [ ] UI works at small screen sizes (360 dp wide) and with large system font.
- [ ] Every button has a label or semantics description (accessibility).

## 12. UI direction (Codex owns this)

- Gen Z vibe but readable: dark theme default, one bold accent color, rounded cards, big numbers.
- Bottom nav with 4 tabs: **Home**, **Kharcha** (categories), **Reminders**, **Bot**.
- Home: greeting bubble, monthly total vs allowance (ring or bar), next 3 reminders, "Ask the bot" button.
- Emoji over custom icons (fast, fits the tone).
- Rupee format: `Rs 1,100` (comma thousands, no decimals).

## 13. Build schedule (PKT)

| When | Goal |
|---|---|
| **Wed 16 (before start)** | Install Flutter SDK, `flutter doctor` green, emulator + real phone run hello world, create GitHub repo, install `scrcpy`. **No feature code.** |
| Thu 10 PM → Fri 8 AM | Scaffold, theme, bottom nav, database, onboarding (allowance), Categories CRUD |
| Fri | Reminders CRUD + notifications working on a **real phone**; Worker deployed |
| Fri night | Fallback replies done; slang QA (30+ prompts) |
| Sat | Bot chat + greeting; home dashboard; Codex UI polish pass |
| **Sat night** | Full demo run on the **exact demo phone**: all permissions granted, battery optimisation off for the app, notification fires; record a backup screen video |
| Sun until 4 PM | Bug bash, seed demo data, release APK, rehearse demo |
| **Sun 4 PM** | **Feature freeze.** Only fixes after this. |
| Sun 10 PM | Submit |

## 14. Demo script (about 3 minutes)

Pitch slide 2, before the demo: name Batwa yourselves. "Batwa tracks bank spending for earners. We coach students through the month." Treat it as proof that Pakistanis install local money apps, not as a threat.
Prepared answer to "why type it when Batwa reads SMS?": students' money is mostly cash and JazzCash, which bank SMS misses (only if validated, section 4); setup takes 30 seconds and only changes when your subscriptions do.

1. Onboarding: allowance Rs 25,000.
2. Add Netflix, Spotify, Bykea from quick chips. Home ring fills up.
3. Bot greets in slang with the real numbers. Ask "Spotify rakhun ya chor dun?" and get an answer that uses the user's own categories.
4. Add reminder "OS assignment" with the hidden 1-minute lead time; lock the phone; **notification pops up on stage**.
5. Privacy line (section 3, item 10): "Your data is stored only on your phone. The bot gets just your category costs and upcoming deadline dates, with no name or account, and nothing is saved."
6. Turn on airplane mode: "and offline mode sends nothing at all". Ask the bot again; it still answers with the real numbers.
7. If anything fails live, play the backup video recorded Saturday night.

## 15. Out of scope (do not build)

Any SMS or email reading, including pasting SMS text (that's Batwa's ground; dropped by council 16 Dec), past-spending charts or history (also Batwa's ground), bank/JazzCash/Easypaisa integration, login or cloud sync, per-transaction expense logs, iOS build, Google Classroom sync, investment advice.
