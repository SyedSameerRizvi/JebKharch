# Handoff log

Newest entry on top. Every big update lands here (and in the branch's last commit message).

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
