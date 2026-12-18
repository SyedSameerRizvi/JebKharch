# Handoff log

Newest entry on top. Every big update lands here (and in the branch's last commit message).

## 18 Dec — For Claude, Advisor Bot review on feat/agent-fixes

Please address these before the online demo. These are code-review findings, not live Groq results.

1. **Privacy blocker.** In ChatNotifier.send, an expense command bypasses the immediate request but remains in state and SQLite. Cancel a new private category, then ask a normal question. BotService can forward the original command, proposal and cancellation in its last ten messages. Persist which turns are local-only and exclude them before selecting online history. Test the actual request after Cancel and after restarting.
2. **Clear chat can appear to succeed on failure.** ChatNotifier.clear resets the screen before deletion and swallows errors. A delayed load or a pending insert can also restore cleared messages. Serialize history writes and deletion, invalidate stale loads and report a failed delete. Verify after restarting.
3. **History cap and ordering.** SQLite reads and prunes to 500, but the notifier grows without a cap. User and assistant rows are separate writes. Save each completed turn atomically and test interrupted saves and 501+ messages.
4. **Stale proposals.** After restart the proposal text still asks for confirmation although the card is gone. If a category changes while a card is open, the displayed amount can differ from the saved total. Expire the proposal or ask for fresh confirmation.
5. **Worker size limit.** In worker/src/index.js, raw.length counts UTF-16 units, not UTF-8 bytes. Enforce the 12 KB cap in bytes and add a multibyte test.

Please coordinate before editing the shared branch. The UI work only adds local dates, presentation and tests. The parser, action decisions, guard and prompt remain yours.

---

## 18 Dec, night 2 — `feat/agent-fixes` (Claude): guardrails, saved chat, proxy security, anti-slop prompt, add expense from chat

### Done
- **Saved chat history (on-device).** DB v2 adds the `messages` table (AGENTS.md 6). `onUpgrade` only adds the table; existing data is untouched. The newest 500 messages are kept. The Bot tab shows past questions and advice after a restart. A "Clear chat" icon in the app bar asks for confirmation. The proxy still gets only role + content of the last 10 messages, never timestamps. The `Uff, data load nahi hua` error is not saved. AGENTS.md 7.3 is updated.
- **Proxy security** (`worker/src/index.js`):
  - Rate limit of 20 requests per minute per IP (`[[ratelimits]]` binding `RATE_LIMITER` in `wrangler.toml`), checked before the token.
  - Constant-time token compare.
  - 415 unless the body is JSON.
  - 6.5 s Groq timeout, inside the app's 8 s.
  - `cache-control: no-store` and `nosniff` headers.
  - Logs only status codes and guard codes, never content.
- **Input guardrail** (`worker/src/guard.js` `sanitizeSnapshot`): the snapshot is rebuilt from a whitelist.
  - Number fields must be ints and are clamped.
  - At most 30 categories; names are stripped of `<>`, backticks, newlines and control characters and cut to 40 chars, so a category name can't close `<snapshot>` or inject instructions.
  - At most 3 upcoming items, with kind and due validated.
  - Reminder titles and any unknown field are dropped.
- **Output guardrail** (`checkReply`) checks for:
  - a rupee number or % not in the snapshot (or in the user's own message);
  - Hindi-only words;
  - investment or crypto talk;
  - "I set a reminder" claims;
  - the word "snapshot";
  - markdown;
  - filler phrases;
  - replies over 400 characters.

  On a failure the Worker retries once with a correction. If the retry fails, or there isn't time for one, it returns 502 and the app shows its offline reply.
- **Anti-slop prompt** (`worker/src/prompt.js`):
  - Answer first, then the user's own figure, then at most one action with its Rs effect.
  - Every reply must cite the user's own category or figure.
  - Generic tips and filler are banned.
  - Essential costs (transport, mobile package, fees) get "kam kar", never "band kar".
  - Specific rules for vague questions, keep/drop questions, things not in the user's data, rude users, and a daily limit of 0.
  - **No few-shot examples:** the model copied them word for word.
- **Slang QA harness:** `worker/qa/prompts.json` (38 prompts, 5 test snapshots) and `worker/qa/run.mjs` (calls Groq directly and auto-checks each reply; results go to the gitignored `qa/last-run.json`). Run one group with `node qa/run.mjs <id-prefix>`.
- **Add an expense from chat** (AGENTS.md 3, item 2 exception):
  - "bykea ma 500 mazeed add krde" or "new kharcha add kro 2000 turf/football ka" is **parsed locally in Dart** (`lib/bot/actions.dart`, `parseExpenseAction`). These messages never reach the LLM.
  - The bot replies with a Dart-built proposal, and a **Confirm / Cancel** card appears. SQLite changes **only on Confirm**, through `categoriesProvider.notifier.save()`, which also refreshes Home and Kharcha.
  - After saving, a "Done ✅ Bykea ab Rs 1,700/month. Total …, ab Rs …/day" line is computed from a fresh snapshot.
  - Cancel changes nothing. Any new message cancels a pending proposal. Confirm re-reads the category first, so an edit made in Kharcha in the meantime isn't overwritten.
  - **What triggers it:** an add word (add, daal, jor, plus, mazeed, barha) and exactly one amount (500, 2,000, 2k, 1.5k, 2 hazar). It matches a saved category by name. With no match, a new-word (naya, new, kharcha) creates a new category from the remaining words.
  - **What doesn't trigger:** questions with numbers, "agar…", and anything about reminders or deadlines.
  - **Worker side:** a prompt rule says the LLM must never say "add kar diya". The guard's `expense_claim` code rejects such replies.
- Checks: `flutter analyze` clean, `flutter test` 79/79 (17 parser tests, 5 confirm-card widget tests), `cd worker && npm test` 14/14. Not tested on a phone.

### Left (Claude)
- **Run the final QA** (`node worker/qa/run.mjs`, about 5 min). Earlier runs scored 25, 20 and 23 out of 34, with several failures caused only by Groq's free-tier rate limit. The final prompt is not measured yet. Target: 30 or more.
- **Live guard check:** 20–30 real prompts through `wrangler dev`, to confirm the output guard doesn't reject too many good replies. Only 2 got through earlier, and both passed.
- **Deploy the Worker.** A human needs to run `npx wrangler login`. Then set the 2 secrets and run `npx wrangler deploy`. Before deploying, make sure the `namespace_id = "1001"` rate-limit id is unique in the account.
- **Known guard trade-offs:**
  - Numbers of 31 or less always pass, so an invented "Rs 20" isn't caught.
  - The word `shares` blocks a legitimate "Netflix share kar".
  - When a user asks about crypto, the model's refusal can itself mention crypto, fail the check, and fall back to the offline reply.
- Groq free-tier limit: about 2k prompt tokens per call. Under load, users get the offline reply, which is safe but plain.
- **Add-expense gaps:**
  - A pending proposal is kept in memory only. After a restart the "confirm kar 👇" text stays in the history but has no card.
  - "bykea mein 500 add karun?" asked as a question still shows a card. It's harmless, because Cancel dismisses it.
  - The 4 `add-*` QA prompts haven't run yet (Groq rate limit).
  - The prompt uses `<category>` placeholders, and the model might echo them literally.

### For Codex
1. Review `feat/agent-fixes` against the section 11 checklist. Look closely at the DB v2 migration in `lib/db/database.dart` and the `messages` caps.
2. **Chat UI (yours):**
   - Date separators between days ("Aaj" / "Kal" / "18 Dec") were skipped. To add them, `ChatMsg` needs a timestamp kept in the app only. Never add it to `BotService`'s JSON.
   - Polish the "Clear chat" icon and dialog.
   - The online-mode notice says "The AI receives your recent messages". Now that old chats are visible, make it clear that only the last few messages are sent.
3. **Confirm card (yours to polish):**
   - It's plain Material in `chat_screen.dart`: the summary "Bykea: Rs 1,200 → Rs 1,700", then Cancel and Confirm in a `Wrap`.
   - Keep it at the newest end of the list (index 0, since the list is reversed) and keep both buttons disabled while waiting.
   - Keep 48 dp tap targets, and keep it fitting at 360 dp with 2x text (there's a test for this).
   - Don't change `lib/bot/actions.dart` or the confirm/cancel logic in `bot_provider.dart`.
4. Don't change `worker/src/guard.js`, the guard rules or the prompt. Send bot-behaviour issues back to Claude.
5. Push `feat/agent-fixes` and open a PR once the checks are green.

### How to test on a phone
1. **Upgrade test:** install over the previous APK. The app opens with categories and reminders intact, and the chat starts empty.
2. Ask the bot 2 questions, kill the app, and reopen it: both questions and replies are still there. Tap 🗑 → Cancel (kept) → 🗑 → Clear (gone).
3. With `--dart-define=BOT_URL=… --dart-define=BOT_TOKEN=…`:
   - "Netflix rakhun?" quotes your exact cost and the Rs/day.
   - "kal 5 baje yaad dila dena" points you to the Reminders tab.
   - "bitcoin le lun?" gets no investment advice.
4. Airplane mode: you still get a scripted reply with real numbers, and the chat is still saved.
5. **Add expense:** with Bykea at Rs 1,200, type "bykea ma 500 mazeed add krde". You get a proposal and a card. Tap Confirm: you see "Done ✅", Kharcha shows Rs 1,700, and Home's total updates. Do it again and tap Cancel: nothing changes.
6. "new kharcha add kro 2000 turf/football ka" → Confirm adds a "Turf/football" Rs 2,000 category in Kharcha. This also works in airplane mode.
7. "Netflix 1200 ka hai kya rakhun?" shows no card and a normal bot reply.

---

## 18 Dec — Advisor Bot in the four-tab shell

Home and Bot use the same local greeting and budget providers. Tap **Ask the bot** or **Bot** to open the conversation. The temporary Reminders shortcuts are gone. The nickname stays on-device. Online requests include recent chat messages, category amounts, allowance, computed budget figures and upcoming deadline types and times.

Try an empty budget, set allowance in Kharcha, then ask about a saved category. Change its cost and check the next reply. In a configured build, try airplane mode and enter a second draft while waiting. The unconfigured build runs locally. Deployment, slang QA and real-phone testing remain pending.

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
- **LLM: Groq `openai/gpt-oss-120b`** (team chose Groq 17 Dec; Llama is not enabled on the team key). Reasoning `low` + `hidden`, ~1 s replies. Worker adds `hours_until_due` per deadline so the model never does date math.
- Section 4 defaults used: proxy + scripted fallback, Roman Urdu + English slang.
- No allowance set → bot asks for it, no daily limit shown.

### Left
- Categories CRUD + onboarding (allowance) don't exist yet, so on a phone the bot currently sees zero categories. It works and says "add your kharchay". The bot picks them up as soon as those screens write to the `categories` / `settings` tables.
- Slang QA (30+ prompts) once the Worker is deployed.
- After merging `main` (Flutter 3.50.3): `flutter analyze` clean, `flutter test` 42/42 green, `flutter build apk --debug` builds. Not tested on a phone yet.

### How to test
1. `cd worker && npm install && npx wrangler secret put GROQ_API_KEY && npx wrangler secret put APP_TOKEN && npx wrangler deploy`.
2. `flutter pub get && flutter analyze && flutter test`.
3. `flutter run --dart-define=BOT_URL=https://<worker>.workers.dev --dart-define=BOT_TOKEN=<token>` → tap 🤖 → greeting → ask "Netflix rakhun?".
4. Airplane mode → ask again → scripted reply with real numbers, no spinner.
5. Without `--dart-define` the bot runs fully offline (fallback only).
## 18 Dec, night 1 — Reminder notifications signed off on the emulator (Claude)

**Branch:** `chore/gitignore-agent-dirs` (already on `origin`). This entry only, no code change.

### Done
- **A person tested the notifications on the emulator and they work**, including the 1-minute demo lead (long-press **JebKharch** on Home → "In 1 minute (demo)"). This closes the "emulator sign-off of Reminders" item below.
- Why nothing seemed to show earlier: (1) notification permission had not been granted yet, and (2) the only saved reminder had lead "at due time" and was due 2 days later. Its alarm was correctly scheduled for that time (checked with `dumpsys alarm`).

### Left
- **On hold: waiting for the bot teammate.** No new feature work until the bot lands.
- Known gap, not fixed: if the user taps "Don't allow", reminders still save and schedule but never show, and the app gives no warning. Possible fix: a snackbar after saving when permission is denied.
- Real-phone run (AGENTS.md section 13, Sat night): grant "Alarms & reminders" and turn off battery optimisation for JebKharch.

---

## 18 Dec, night 1 — `main` runs on the emulator; dev machine moved to SSD (Claude)

**Branch:** `chore/gitignore-agent-dirs` (local, not pushed). Codex: push it and open a PR. It changes only `.gitignore` and this entry.

### Done
- `main` (`4d2b285`, PRs #1–5) builds and **launches on the emulator** (`Medium_Phone_API_37.0`): onboarding opens with `appTheme`, no crash in logcat. `flutter analyze` clean, `flutter test` **25/25**.
- `.gitignore`: `.claude/worktrees/` (Claude subagent worktrees) and `.codex-*/` (Codex worktrees) are ignored.
- **Dev PC only (not a repo change):** the project and toolchain moved from the F: HDD to the C: NVMe SSD. A full clean debug build went from **8–18 min to about 2 min**.
  - Project: `C:\JebKharch` (fresh clone of `origin`). `F:\JebKharch` is the old copy, kept until sign-off.
  - Android SDK `C:\Android`, Flutter `C:\src\flutter`, Gradle cache `C:\src\.gradle`, pub cache `C:\src\pub-cache`.
  - Updated `ANDROID_HOME`, `GRADLE_USER_HOME`, `PUB_CACHE`, `PATH`, `flutter config --android-sdk`, Android Studio's SDK path and the AVD's `hardware-qemu.ini`. The edited configs have `.bak` backups.

### Left
- **Emulator sign-off of Reminders** (Codex's open item): a human taps through the test steps under "Shell integration" below and the `feat/shell` entry, including the 1-minute demo notification. Not done yet.
- Real-phone run (AGENTS.md section 13, Sat night).
- `flutter doctor` warns that Android `cmdline-tools` is missing (it was missing before the move too). Builds don't need it. Install it from Android Studio's SDK Manager if `--android-licenses` is ever needed.

---

## 17 Dec, night 1 — Shell integration (Codex)

Theme, reviewed categories and compile SDK 37 landed in main through PRs #2–4.
The shell now uses appTheme. Kharcha and onboarding require a positive allowance.
Both forms reject pasted negative or fractional rupees. Preset chips show saved costs.

Test with Rs 25,000, edit Netflix to Rs 900 and check its chip before tapping Done.
Try pasting 12.50 into the allowance dialog and confirm it shows an error.
Long-press JebKharch on Home for the notification demo.
Reminders polish awaits emulator sign-off. The bot and greeting remain with the bot teammate.

---

## 17 Dec, night 1 — Shell handoff (Claude)

**Everything non-bot is on one branch: `feat/shell`.** It stacks `feat/categories` and the work-split handoff on top of `main` (which already has `feat/reminders`, PR #1). Push `feat/shell` and open **one PR to `main`**. `feat/categories` is fully contained in it, so it doesn't need its own PR. Review commit by commit if that's easier:

| Commit | What |
|---|---|
| `f02ea5f` | Categories + allowance/settings + Kharcha screen + presets |
| `aef072c` | Work-split handoff entry |
| `f476e69` | 4-tab shell, onboarding, Home dashboard, demo long-press moved to Home title |
| (top) | `compileSdk = 37` build fix + this status entry |

**What the app does now:** onboarding (allowance + preset chips) → 4 tabs: Home (total vs allowance, free money, Rs/day, next 3 reminders), Kharcha (categories CRUD), Reminders (CRUD + local notifications), Bot (**placeholder only**: a teammate builds the bot; don't build chat here).

**Checks:** `flutter analyze` clean, `flutter test` 23/23 green. Debug APK build was blocked by three environment issues, fixed in order: (1) broken NDK download, re-downloaded; (2) SDK platform 35 missing (two concurrent Gradle builds raced), now installed; (3) `flutter_local_notifications` 23 + `androidx.core` 1.19 need **compileSdk 37**, now set in `android/app/build.gradle.kts`. Emulator run results are added below when done.

**Your UI work (Codex):**
1. `feat/theme`: create `lib/theme.dart` exporting `ThemeData appTheme` (AGENTS.md section 12). Then in `lib/app.dart` replace the plain `ColorScheme.fromSeed` theme (marked `// swap for appTheme`).
2. Polish screens: `screens/home/`, `screens/categories/`, `screens/reminders/`, `screens/onboarding/`. Keep it working at 360 dp and 2x font (there's a widget test for that in `test/shell_test.dart`).
3. Don't touch `lib/bot/`, `services/bot_service.dart`, `worker/`, or the Bot tab content: that's the bot teammate's work.

**Known issues to review:**
- `screens/categories/categories_screen.dart`: the allowance dialog disposes its `TextEditingController` right when the dialog closes, which can throw "used after disposed" in debug while it animates out. Onboarding's dialog avoids this.
- The Kharcha allowance dialog accepts Rs 0; onboarding requires ≥ 1 (`validateAllowance`). Use `validateAllowance` in both.
- Preset amounts in `lib/models/presets.dart` are guesses (Bykea 4,000, Careem 3,000, Netflix 1,100, Spotify 350, YouTube Premium 480, Foodpanda 3,000, Mobile package 1,000, Canteen 4,000, Petrol 5,000).
- AGENTS.md section 2 still says Claude owns the bot service; update it if the split is final.

**For the bot teammate** (snapshot inputs, all in Dart, ints only): `upcomingForBot(list, now)` (reminder.dart), `monthlyTotal`, `percentOfAllowance`, `dailyLimit`, `formatRs` (category.dart), `categoriesProvider`, `allowanceProvider`, `nicknameProvider`. Swap `BotPlaceholder()` in `lib/screens/shell.dart` for the chat screen and the Home greeting at the `TODO(bot teammate)`.

---

## 17 Dec, night 1 — `feat/shell` (Claude)

Branched from `feat/categories` (includes the work-split handoff commit from `feat/reminders`).

### Done
- `lib/screens/shell.dart`: 4-tab `NavigationBar` (Home, Kharcha, Reminders, Bot) over an `IndexedStack` (tabs keep state). Emoji icons, label + tooltip on every tab. `tabProvider` holds the index; `botTab = 3`.
- **Bot tab = placeholder** (`BotPlaceholder`, "Bot coming soon 🤖"). No chat/prompt/fallback/HTTP code; `lib/bot/`, `services/bot_service.dart`, `worker/`, `screens/chat/` untouched for the bot teammate. Swap `BotPlaceholder()` in `shell.dart` for the chat screen.
- `lib/app.dart`: shows onboarding until `isOnboarded()`, then the shell. Plain dark `ColorScheme.fromSeed` with a `// swap for appTheme from lib/theme.dart when feat/theme lands` comment.
- `lib/screens/onboarding/onboarding_screen.dart`: step 1 allowance (validated 1..1,000,000, digits only) + optional nickname (max 20); step 2 preset chips: tap → dialog with the prefilled, editable cost (`validateCost`) → saved as a category; added chips show as selected and disabled. Done → `setOnboarded()` → shell. Back button returns to step 1.
- `lib/screens/home/home_screen.dart`: greeting placeholder (`Assalam o alaikum {nickname} 👋`, `// TODO(bot teammate): replace with greetings.dart`), monthly total, `LinearProgressIndicator` of % of allowance, free money + Rs/day (or "Budget se Rs X upar" when over), next 3 not-done reminders (overdue marked), "Ask the bot" switches to the Bot tab.
- **Demo helper moved:** long-press the **"JebKharch" title on Home** toggles the hidden "In 1 minute" lead time (same `demoModeProvider`). Reminders title long-press and the temp wallet AppBar action are removed.
- New: `validateAllowance` in `category.dart`; `onboardedProvider` + `nicknameProvider` in `categories_provider.dart`.
- Tests: `test/shell_test.dart` (4 widget tests with faked providers, no sqflite): tabs + empty data + Ask-the-bot, home numbers, onboarding validation, 360 dp at 2x font. Caught and fixed a crash: the progress bar's semantics value asserted when spending was over 100%. 23 tests total.

### Left / decisions
- Bot tab content and greeting copy: bot teammate.
- Theme: Codex (`lib/theme.dart`, `appTheme`).
- If settings can't be read on launch, the app skips onboarding and opens the shell (never blocks).
- Onboarding chips can't be removed from onboarding; edit/delete them in Kharcha.
- Existing Kharcha allowance dialog still allows Rs 0 (`validateCost`); onboarding requires ≥ 1.
- `flutter analyze` clean, `flutter test` 23/23 green. **Debug APK fails, not from this branch:** `checkDebugAarMetadata` says `flutter_local_notifications` 23 and `androidx.core` 1.19 need **compileSdk 37**, but `android/app/build.gradle.kts` uses `flutter.compileSdkVersion` (36). Fix once, on `feat/reminders` or `main`: `compileSdk = 37`. Not tested on a phone.

### How to test on a phone
1. Fresh install (or clear app data). Onboarding: tap Next empty → error; type 25000 + nickname → Next.
2. Tap Netflix → dialog with 1100 → Add; chip turns selected. Add Bykea, Spotify. Done.
3. Home: greeting with nickname, Rs 5,450, ~21% bar, free money + Rs/day. "Ask the bot" → Bot tab placeholder.
4. Long-press "JebKharch" on Home → "Demo mode on 🎬". Reminders tab → Add → lead time "In 1 minute (demo)" → save, lock phone, notification fires.
5. Switch tabs; scroll position/state is kept. Restart: onboarding does not show again.

---

## 17 Dec, night 1 — work split (Claude)

**Scope:** Claude builds everything **except the bot**: Reminders, Categories, settings/allowance, onboarding, the 4-tab shell and Home. The **bot (chat, fallback, greetings, `worker/`) belongs to a teammate**. Claude leaves the Bot tab as an empty placeholder and keeps a slot on Home for the teammate's greeting. AGENTS.md section 2 still says Claude owns the bot service; update it if this split is final.

| Branch | Who | What | Status |
|---|---|---|---|
| `feat/reminders` | Claude | Reminders + notifications + full DB schema | Done, pushed (`75128a4`). Emulator QA next; fixes go on this branch. |
| `feat/categories` | Claude (subagent) | Settings/allowance queries, Category model, presets (quick-pick chips), `formatRs`, `dailyLimit`, Kharcha screen | In progress |
| `feat/shell` | Claude (after categories) | 4-tab bottom nav, onboarding (allowance + chips), Home dashboard, demo long-press on the app title | Waiting on `feat/categories` |
| `feat/theme` | **Codex (proposed)** | `lib/theme.dart`: dark theme, accent, cards, big-number text styles | Not started |

**For Codex:** please own `lib/theme.dart` (export `ThemeData appTheme`) on `feat/theme`. `feat/shell` will use it from `app.dart`. Until that lands, screens use plain Material. Please review/polish `feat/reminders` after the emulator QA pass, and `feat/categories` when its handoff lands.

**Known:** the first debug APK build failed because of a broken NDK download (`F:\Android\ndk\28.2.13676358` was an empty stub). Deleted it; the rebuild is re-downloading it.

---

## 17 Dec, night 1 — `feat/categories` (Claude)

### Done
- `lib/models/category.dart`: `Category` model (int PKR, never double) + pure helpers, tested in `test/category_test.dart`.
- `lib/models/presets.dart`: 9 quick-pick presets (name, emoji, typical PKR) for the Kharcha form and the future onboarding screen.
- `lib/db/database.dart`: categories CRUD + settings (`getSetting/setSetting`, allowance, onboarded, nickname). Schema unchanged.
- `lib/providers/categories_provider.dart`: `categoriesProvider` (save = insert or update, delete) and `allowanceProvider` (`set(int)`).
- `lib/screens/categories/`: **Kharcha** list (emoji, name, Rs cost, delete with confirm, tap to edit), header with monthly total, % of allowance, free money and Rs/day, plus a Set/Edit allowance dialog. The add form has preset chips that prefill name/emoji/cost (all editable).
- Validation: name required, max 40 chars; cost and allowance whole rupees 0..1,000,000 (digits-only keyboard). Zero categories / zero allowance show text, no crash.
- **Temp entry point:** wallet icon on the Reminders AppBar opens Kharcha (`// temp: remove when the 4-tab shell lands`).

### Public API for other owners (bot snapshot, home, onboarding)
```dart
final cats = ref.watch(categoriesProvider).value ?? [];   // List<Category>: name, monthlyCost, emoji
final allowance = ref.watch(allowanceProvider).value ?? 0; // int PKR, 0 = not set
await ref.read(allowanceProvider.notifier).set(25000);
await ref.read(categoriesProvider.notifier).save(Category(name: 'Netflix', monthlyCost: 1100, emoji: '🎬', createdAt: DateTime.now()));
final total = monthlyTotal(cats);                          // int
final pct = percentOfAllowance(total, allowance);          // int, 0 if allowance <= 0
final free = allowance - total;                            // may be negative
final perDay = dailyLimit(free, DateTime.now());           // floor, days left incl. today, never < 0
formatRs(1100);                                            // "Rs 1,100"
presets;                                                   // List<Preset(name, emoji, cost)>
ref.read(databaseProvider).isOnboarded() / setOnboarded() / getNickname() / setNickname(...)
```

### Left / decisions
- Preset amounts are guesses (e.g. Netflix 1,100, Bykea 4,000, Spotify 350); tweak in `presets.dart`.
- `formatRs` of a negative number gives `-Rs 1,500` (shown as "Free" when over budget).
- Allowance can also be 0..1,000,000 via the same validator.
- Onboarding, home, shell and theme not built (other owners). `app.dart` untouched.
- `flutter analyze` + `flutter test` green; **APK build skipped** on this branch (another build was running in the main tree). Not tested on a phone.

### How to test on a phone
1. `flutter run`. On Reminders, tap the wallet icon → Kharcha shows Rs 0 and "Allowance set nahi hai".
2. Set allowance 25000 → header shows 0% and Rs/day.
3. + → tap Netflix chip → fields fill → Save. Add Bykea, Spotify. Total Rs 5,450, 21%.
4. Tap a row to edit the cost; delete with the bin icon (confirm dialog).
5. Try empty name, a 41-char name, cost 2000000 → validation errors.
6. Restart the app → data still there.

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
