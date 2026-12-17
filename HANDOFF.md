# Handoff log

Newest entry on top. Every big update lands here (and in the branch's last commit message).

---

## 17 Dec, night 1 — `feat/agent` (Claude): Advisor Bot

**Scope change:** Claude builds the bot after all (overrides the note in the reminders entry below).

### Done
- **The bot learns the user's own data.** Before *every* message the app re-reads allowance, categories and reminders from SQLite (`loadSnapshot` in `providers/bot_provider.dart`). So if the user has Bykea Rs 1,200 + Netflix Rs 1,200, the very next reply quotes those exact numbers, and an edit in Kharcha shows up in the next reply. Nothing is retyped in chat.
- `bot/snapshot.dart`: all money math in Dart (int PKR): total, free, over_budget_by, days_left, daily_limit, % of allowance, and per category `daily_limit_if_dropped` (answers "Spotify chor dun?" with a real number the model only quotes). `rs()` formats `Rs 1,100`.
- `bot/fallback.dart`: offline/error/timeout replies built from the snapshot (category asked about, totals, daily limit, next deadline). Reminder requests → "add it in the Reminders tab".
- `bot/greetings.dart`: scripted local greeting with the real numbers (first bubble in chat; Home can reuse it).
- `services/bot_service.dart`: POST to the Worker with an 8 s timeout, last 10 messages; any failure → fallback. Never throws.
- `screens/chat/chat_screen.dart`: plain chat, history in memory only. Reached via the 🤖 button on the Reminders app bar until the 4-tab shell lands.
- `db/database.dart`: read-only `categories()`, `setting()`, `allowance()`. `models/category.dart`.
- `worker/`: Cloudflare Worker `POST /chat`, shared `x-jeb-token` header, body ≤ 12 KB, last 10 messages ≤ 500 chars, logs status only. System prompt in `worker/src/prompt.js` (persona, snapshot-only numbers, no reminder writing, no investment advice).
- Added `http` (allowed in AGENTS.md 5).

### Decisions / defaults used
- **LLM: Groq `llama-3.3-70b-versatile`** (team choice, 17 Dec; `MODEL` var in `wrangler.toml`). Plain `fetch` to Groq's OpenAI-compatible API, no SDK. Non-reasoning model, so no `<think>` output. Watch Roman Urdu quality in slang QA; `openai/gpt-oss-120b` is the fallback option to try.
- Section 4 defaults used: proxy + scripted fallback, Roman Urdu + English slang.
- No allowance set → bot asks for it, no daily limit shown.

### Left
- Categories CRUD + onboarding (allowance) don't exist yet, so on a phone the bot currently sees zero categories. It works and says "add your kharchay". The bot picks them up as soon as those screens write to the `categories` / `settings` tables.
- Slang QA (30+ prompts) once the Worker is deployed.
- `flutter pub get` needed (pubspec changed; lock not updated: Flutter isn't installed on Claude's machine, so `flutter analyze` / `flutter test` were **not run** here).

### How to test
1. `cd worker && npm install && npx wrangler secret put GROQ_API_KEY && npx wrangler secret put APP_TOKEN && npx wrangler deploy`.
2. `flutter pub get && flutter analyze && flutter test`.
3. `flutter run --dart-define=BOT_URL=https://<worker>.workers.dev --dart-define=BOT_TOKEN=<token>` → tap 🤖 → greeting → ask "Netflix rakhun?".
4. Airplane mode → ask again → scripted reply with real numbers, no spinner.
5. Without `--dart-define` the bot runs fully offline (fallback only).

---

## 17 Dec, night 1 — `feat/reminders` (Claude)

**Scope change:** Claude builds **Reminders**; the **bot is built by another teammate** (AGENTS.md section 2 still says Claude owns the bot service — update it if this split is final).

### Done
- `git init` on `main` with the Flutter scaffold (first commit). No remote yet: add the GitHub remote before pushing.
- Packages: `sqflite`, `flutter_riverpod`, `flutter_local_notifications` (v23), `timezone`, `flutter_timezone` (all in AGENTS.md section 5).
- `lib/db/database.dart`: opens `jebkharch.db`, creates the **full section 6 schema** (settings, categories, reminders) so other owners need no migration. Only reminders queries live here; categories/settings owners add theirs.
- `lib/models/reminder.dart`: model + pure logic, unit-tested in `test/reminder_test.dart` (9 tests):
  - `triggerTime` = due − lead; `null` if done or already past (not scheduled).
  - `statusOf`: upcoming / dueSoon (reminder time passed, not due yet) / overdue / done.
  - `sortForList`: upcoming by date → overdue → done.
  - **`upcomingForBot(list, now)`** → `[{kind, due: "2026-12-20T23:59"}]`, next 3 not-done within 7 days, **no titles** (section 3.9).
- `lib/services/notifications.dart`: local notifications only. `sync(r)` cancels and reschedules (save, edit, done). Delete cancels. Exact alarm if allowed, otherwise `inexactAllowWhileIdle`. Timezone from `flutter_timezone`, falling back to `Asia/Karachi`.
- Permissions are asked on the first scheduled save: `POST_NOTIFICATIONS`, plus the exact-alarm settings page if not granted (once per app run).
- Android: desugaring on, `POST_NOTIFICATIONS` / `RECEIVE_BOOT_COMPLETED` / `SCHEDULE_EXACT_ALARM`, plugin receivers incl. the boot receiver. App label `JebKharch`.
- Screens (plain Material): `screens/reminders/reminders_screen.dart` (list, done checkbox, delete with confirm, overdue/due-soon labels) and `reminder_form_screen.dart` (title, kind, due date+time, lead time). Validation: empty title, max 80 chars, due in the past (allowed only if an existing reminder's date is unchanged).
- **Demo helper:** long-press the **"Reminders" title** → "In 1 minute (demo)" lead time appears.

### For the bot teammate
```dart
final list = ref.read(remindersProvider).value ?? [];
final upcoming = upcomingForBot(list, DateTime.now()); // goes in snapshot.upcoming
```

### Left / decisions taken (section 4 defaults used)
- Lead times: 1 day / 3 h / 1 h / at due time, default 1 day (unconfirmed default).
- `app.dart` home is **Reminders only** for now. The 4-tab shell, theme, onboarding and categories belong to their owners. Swap `home` when the shell lands.
- The demo long-press is on the Reminders title, not the app title (the shell doesn't exist yet). Move it when it does.
- Editing a reminder saved with the demo lead re-fires it 1 minute after that save.
- Notifications are not re-synced on app start (the boot receiver restores them after a reboot). Fine for the demo.
- Not tested on a real phone yet.

### How to test on a phone
1. `flutter run` on the phone. Add "OS assignment", due tomorrow 11:59 PM → list shows it; allow notifications.
2. Long-press "Reminders" title → snackbar "Demo mode on". Add a reminder, lead "In 1 minute (demo)", lock the phone → notification within ~1 min.
3. Tick it done before it fires → no notification. Delete → gone and nothing fires.
4. Add one due in 2 h with lead "3 hours before" → shows **Due soon**, no notification.
5. Reboot the phone with a reminder pending → it still fires.
6. Demo phone: grant "Alarms & reminders" and turn off battery optimisation for JebKharch.
