# Handoff log

Newest entry on top. Every big update lands here (and in the branch's last commit message).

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
