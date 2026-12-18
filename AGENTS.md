# Jugaar — project guide for all agents

> **Jugaar** (جگاڑ, "clever workaround"; called **JebKharch** until 18 Dec): a Gen Z **month-end survival coach** for Pakistani university students. It tells you how to make your pocket money last, around your deadlines. It is **not** an expense tracker.
> Working title was MMA (Money Management Advisor). Team: BanaoExpress.

**Names (decided 18 Dec):** the app is **Jugaar**, its bot is **Jebby** (the pocket with the face). Only what users see changed. The repo, Dart package, Android id `com.banaoexpress.jebkharch`, database file, encryption salts in `lib/services/vault.dart` and the Worker URL keep the old name: changing the id or salts would lock people out of their data.

This file is the single source of truth. Codex reads it directly; Claude reads it through `CLAUDE.md`.
If a decision changes, update it **here** in the same PR.

---

## 1. Context

- **Event:** hackathon, **Thu 17 Dec 2026 10:00 PM → Sun 20 Dec 2026 10:00 PM (PKT)**. 72 hours.
- **Goal:** impress the judges with a polished, working demo. Not a store launch.
- **Users:** university students in Karachi / Pakistan.
- **Platform:** Android first (Flutter, so iOS is possible later; not in scope). **Also a website since 19 Dec**, because a judge asked for an app that works at a URL: `web_app/`, built from the same `lib/` (read `web_app/README.md`).

## 2. Team and roles

| Who | Role |
|---|---|
| **Claude** (Claude Code) | Main developer for everything except the bot: database, notifications, accounts, backup, privacy. Commits on feature branches. |
| **Bot teammate** | Bot: guardrails, prompt, Worker (proxy, security, rate limit), evals, and conversation history. |
| **Codex** | Reviewer + UI developer: reviews Claude's branches, fixes bugs and analyzer errors, owns visual design and screen polish, pushes branches and opens PRs on GitHub. |
| **Human devs (2)** | Test on a real phone, own the pitch, **merge PRs**. Nothing reaches `main` without a human merge. |

## 3. Product decisions (settled)

1. **Three modules:** Advisor Bot, Reminders, Categories.
2. **Nothing is automated.** The app never creates reminders, categories or expenses by itself. No reading SMS, email, or other apps. Everything is typed in by the user.
   - **Exception, decided 18 Dec: add an expense from chat.** The user can type "Bykea mein 500 mazeed add kar" or "naya kharcha 2000 Turf ka" in the Bot tab. The **app parses this locally in Dart** (`lib/bot/actions.dart`, no LLM), shows a proposal with **Confirm / Cancel**, and writes to SQLite **only after the user taps Confirm**. The LLM never writes anything and must never claim it added or saved something; the Worker guard rejects such replies. Reminders stay read-only from chat (item 9).
3. **Privacy is priority #1** (changed 18 Dec). SQLite on the phone is the main store and the app works fully without an account. An **optional** account (Supabase) stores one backup that is **encrypted on the phone**, so the team cannot read it. No analytics, no crash reporting that sends data.
4. **Categories = monthly costs.** A category is `name + monthly cost in PKR` (e.g. Netflix Rs 1,100, Bykea Rs 4,000 estimated). **One-time costs, added 18 Dec at the user's request:** something bought today (a movie ticket) is a category with `once = 1`. It counts only in the month of `created_at`, lowers the daily limit, and is never suggested as a cut because it is already spent. Still no past-spending history or charts.
5. **The bot reads categories from the database**, so the user never re-types their expenses in chat.
6. **Reminders are user-made**: title + due date/time (e.g. "OS assignment, 20 Dec 11:59 PM"). As the date gets close, a local notification pops up.
7. **Bot tone:** Gen Z slang, greets and talks in that style. Jebby is a friend first: small talk gets small talk, figures only for money questions. Replies are 2 to 4 short sentences (20 to 55 words) in Roman Urdu + English, also when the user writes in English (18 Dec).
8. **The bot is the hero** (council verdict, 16 Dec). Categories and Reminders exist to feed it. Spend about half the build hours on the bot's prompt, persona and chat UI; the other screens can be plain.
9. **The bot sees kharcha only, never reminders** (changed 18 Dec; the Reminders tab and its notifications stay). Notifications are fully local: scheduled on-device with fixed text, no LLM call. If the user asks the bot to remind them, it points to the Reminders tab and never claims it set one.
10. **Honest privacy pitch:** "Your data lives on your phone. Want a backup? Sign up, and it's locked with your password, so even we can't read it. The bot gets only your budget and your recent messages to answer you." Never claim "nothing leaves the phone" or "nobody sees your kharcha": online bot messages go to our Worker and OpenAI, which keeps them up to 30 days.
11. **Positioning vs Batwa** (council verdict, 16 Dec). [Batwa](https://play.google.com/store/apps/details?id=com.batwa.app) is an existing Pakistani app that auto-reads bank SMS/PDFs on-device to show past spending. Line: **"Batwa tells you where your money went. Jugaar tells you how to make it last."** We look forward (allowance, fixed costs, deadlines, Rs/day), Batwa looks backward. Privacy is *not* our differentiator (Batwa is on-device too). Never build features that look like Batwa-lite.
12. **Code does the math, the LLM only phrases it.** Every rupee figure (totals, free money, daily limit, % of allowance) is computed in Dart and sent in the snapshot. The system prompt forbids the model from calculating or inventing numbers; it may only quote snapshot values. A wrong number on stage ends the pitch.

## 4. Defaults assumed (not yet confirmed by the humans — confirm or change)

- [ ] Reminder lead time: user picks **1 day / 3 hours / 1 hour before / at due time**, default 1 day.
- [ ] One **monthly allowance** number asked on first launch (the bot compares spending to it).
- [ ] Slang is a **Roman Urdu + English mix** ("bhai Netflix aur Spotify dono? ek chor de, fr fr").
- [ ] Bot = **real LLM via a tiny proxy** (Cloudflare Worker) + **scripted fallback** replies when offline.
- [x] Bot sees only: allowance, category names + costs, totals computed from them, and the last 10 chat messages. No reminders, name, email or phone number. The proxy stores nothing; OpenAI keeps messages up to 30 days against abuse.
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
| Accounts + backup | `supabase_flutter` | Email + password, verification and reset by emailed code |
| Encryption | `cryptography` | Argon2id + AES-GCM for the backup |
| Charts (nice-to-have) | `fl_chart` | Spending pie on home |
| Bot proxy | Cloudflare Worker (`worker/`) | Holds the LLM API key as a secret |
| LLM | **OpenAI `gpt-6-luna`**, backup `gpt-5.4-mini` (decided 18 Dec) | Via the Worker; key in Worker secret `OPENAI_API_KEY` |

Do not add packages beyond this list without a one-line reason in the PR.

## 6. Data model (SQLite)

```sql
CREATE TABLE settings   (key TEXT PRIMARY KEY, value TEXT NOT NULL);
-- keys: allowance (int PKR), nickname (optional, for greeting), onboarded ('1')
-- palette (the chosen look, this phone only)
-- account keys, never backed up: backup_key, backup_seen, backup_recovery, backup_card_hidden, bot_consent

CREATE TABLE categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  monthly_cost INTEGER NOT NULL CHECK (monthly_cost >= 0),  -- whole PKR, never double
  emoji TEXT,
  created_at INTEGER NOT NULL,                              -- epoch ms
  once INTEGER NOT NULL DEFAULT 0                           -- db v4; 1 = counts only in created_at's month
);

CREATE TABLE reminders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,                     -- also the notification id
  title TEXT NOT NULL,
  kind TEXT NOT NULL DEFAULT 'assignment',                  -- assignment | bill | other
  due_at INTEGER NOT NULL,                                  -- epoch ms
  remind_before_min INTEGER NOT NULL DEFAULT 1440,          -- 1440 | 180 | 60 | 0
  done INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE messages (                                     -- bot chat (db v2; v3 adds local)
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  role TEXT NOT NULL CHECK (role IN ('user','assistant')),
  content TEXT NOT NULL,
  created_at INTEGER NOT NULL,                              -- epoch ms
  local INTEGER NOT NULL DEFAULT 0                          -- 1 = handled on the phone, never sent to the bot
);
```

Cloud (Supabase, `supabase/migrations/`): one table, `backups(user_id, payload, recovery, updated_at)`. `payload` and `recovery` are ciphertext. Row-level security limits each user to their own row.

Money is always **integer rupees**. Never use `double` for money.

## 7. Modules

### 7.1 Categories
- List, add, edit, delete. Fields: name, monthly cost (PKR), emoji.
- Quick-pick chips for common ones: Bykea, Careem, Netflix, Spotify, YouTube Premium, Foodpanda, Mobile package, Canteen, Petrol.
- "Aaj kuch liya? Ek dafa ka kharcha" adds a one-time cost; the form shows the daily limit before → after.
- Shows this month's total and % of allowance.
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
    "total": 5100
  },
  "messages": [{"role": "user", "content": "kya main Spotify bhi le loon?"}]
}
```

- The proxy adds the system prompt (persona + rules: Gen Z Roman Urdu/English, short replies, concrete rupee numbers, no investment advice, no judging) and returns `{ "reply": "..." }`.
- **Offline / error / timeout (8 s):** reply from `lib/bot/fallback.dart` (canned slang tips computed from the snapshot). The demo must never show a stack trace or spinner forever.
- **Conversation history** (changed 18 Dec, bot teammate): chats are saved in SQLite (`messages` table, newest 500) so the user can reopen, continue or delete them ("Clear chat"). Only the last 10 **non-local** messages go to the bot: add-expense commands, proposals and their Confirm/Cancel results are marked `local` and never sent. Chat is part of the encrypted backup (`exportData` / `importData` in `lib/db/database.dart`), so it comes back on log in; log out wipes it from the phone.
- **Real advice, not just roasts.** Computed in Dart, never by the model (section 3, item 12). The snapshot also carries `free = allowance - total` and `daily_limit = free / days left in the month` (integer PKR, floor). The bot uses it: "survive till month-end: Rs 650/day max".
- **No deadlines in the bot** (changed 18 Dec): remove `upcoming` from the snapshot, fallback, chat screen, Worker, prompt and tests.
- **Slang QA:** by Friday night, run 30+ test prompts through the proxy. Reject replies that use Hindi-only words ("dhanyavaad", "aavashyak", "kripya"; Urdu/Karachi words like "shukriya", "zaroorat" are what we want), are rude about the user, give investment advice, or claim to have set a reminder. Fix the system prompt until they pass.

### 7.4 Account and backup (optional)
- Sign up, log in, log out, verify email, reset password, back up now, restore, delete account. Nothing else in the app needs a login.
- The phone derives two values from the password (Argon2id): one is the Supabase login password, the other is the encryption key. The real password never leaves the phone.
- New passwords need 10+ characters with a capital, a small letter, a number and a special character, and must not be guessable (`lib/models/password.dart`). Logging in does not apply these rules, so older accounts still work.
- **Logging out backs up, then wipes the phone**, so the next user sees nothing. If the backup fails, ask before losing changes. Logging in on an empty phone restores automatically. Deleting the account keeps the phone's data.
- **Login comes first** on a fresh or cleared phone, with "Continue without an account" below it; then allowance and nickname. Without a nickname, greetings use the name in the email. The nickname can be changed on the Account page and is saved in that account's backup. Names stay out of AI messages.
- Verification and reset use a code typed into the app, not a link.
- **Recovery code:** 20 random characters made on the phone at sign-up and shown once. Supabase stores only the backup key locked with it (`backups.recovery`). Entering it during a password reset moves the old backup to the new password, and the same code keeps working. Without it the old backup cannot be opened, so log out + forgotten password + lost code = data lost. A new code can be made on the Account page.
- Restore replaces the phone's data after a warning, then reschedules notifications. No merging, no automatic sync.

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
- [ ] No data leaves the phone except the bot snapshot in section 7.3 and the encrypted backup in section 7.4. No analytics.
- [ ] No API key or secret in the app or the repo.
- [ ] Notifications: scheduled on save, rescheduled on edit, cancelled on delete/done; past times not scheduled.
- [ ] Bot: offline/timeout falls back to scripted replies; no crash with zero categories or zero allowance.
- [ ] Every input validated: empty names, negative or absurd costs, due dates in the past.
- [ ] UI works at small screen sizes (360 dp wide) and with large system font.
- [ ] Every button has a label or semantics description (accessibility).

## 12. UI direction (Codex owns this)

- The approved design is **The Pocket**: brief and mockups in `docs/design/pocket/`. Colours changed on 18 Dec: the user picks one of four looks (Night denim by default, Clean, Rooh Afza, Pista) with the palette button on Home. Use `context.colors`, never fixed colours. The colours in the old mockups no longer apply.
- Bottom nav with 4 tabs: **Home**, **Kharcha** (categories), **Reminders**, **Jebby** (the bot).
- Home: today's limit on a note in the pocket, fixed vs free bar, next deadline (or the biggest cost when over budget), "Jebby se poocho" button. Over budget it becomes "Kya cut karun?" and asks Jebby that question straight away.
- "Le lun?" (from Home and Jebby): try a price or drop costs and see the new daily limit. Never saves anything.
- Kharcha: paper slips above a pocket edge. Reminders: date tiles. Tap a row to edit; delete is inside the form.
- Motion uses `lib/widgets/motion.dart` and Flutter's own tools: short, never blocks a tap, off when the phone asks for reduced motion. The login page alone has a 3-second welcome (a tap skips it) and keeps drifting (18 Dec).
- Rounded icons in the nav, emoji for costs.
- Rupee format: `Rs 1,100` (comma thousands, no decimals).

## 13. Build schedule (PKT)

| When | Goal |
|---|---|
| **Wed 16 (before start)** | Install Flutter SDK, `flutter doctor` green, emulator + real phone run hello world, create GitHub repo, install `scrcpy`. **No feature code.** |
| Thu 10 PM → Fri 8 AM | Scaffold, theme, bottom nav, database, onboarding (allowance), Categories CRUD |
| Fri | Reminders CRUD + notifications working on a **real phone**; Worker deployed |
| Fri night | Fallback replies done; slang QA (30+ prompts) |
| Sat | Accounts + backup, privacy page, conversation history, bot guardrails and evals |
| **Sat night** | **10 PM: accounts work on the demo phone or are left out.** Full demo run on the **exact demo phone**: all permissions granted, battery optimisation off for the app, notification fires; record a backup screen video. Then the Codex UI pass. |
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
5. Privacy line (section 3, item 10), showing the "Wanna save all this?" card.
6. No airplane-mode step (dropped 18 Dec). The offline replies stay as a safety net for bad Wi-Fi.
7. If anything fails live, play the backup video recorded Saturday night.

## 15. Out of scope (do not build)

Any SMS or email reading, including pasting SMS text (that's Batwa's ground; dropped by council 16 Dec), past-spending charts or history (also Batwa's ground), bank/JazzCash/Easypaisa integration, automatic cloud sync, social login, spending history (one-time costs count for their month only), iOS build, Google Classroom sync, investment advice.
