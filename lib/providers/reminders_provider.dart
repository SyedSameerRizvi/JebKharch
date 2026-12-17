import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../models/reminder.dart';
import '../services/notifications.dart';

final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

/// Hidden demo switch (7.2): long-press the app title on Home to show the
/// "in 1 minute" lead time. In memory only.
final demoModeProvider = NotifierProvider<DemoMode, bool>(DemoMode.new);

class DemoMode extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

/// All reminders. Every write also syncs its notification.
/// The bot reads this through `upcomingForBot(list, DateTime.now())`.
final remindersProvider =
    AsyncNotifierProvider<RemindersNotifier, List<Reminder>>(
      RemindersNotifier.new,
    );

class RemindersNotifier extends AsyncNotifier<List<Reminder>> {
  AppDatabase get _db => ref.read(databaseProvider);
  NotificationService get _notes => NotificationService.instance;

  @override
  Future<List<Reminder>> build() => _db.reminders();

  Future<void> save(Reminder r) async {
    final Reminder saved;
    if (r.id == null) {
      saved = await _db.insertReminder(r);
    } else {
      await _db.updateReminder(r);
      saved = r;
    }
    await _notes.sync(saved);
    ref.invalidateSelf();
  }

  Future<void> setDone(Reminder r, bool done) => save(r.copyWith(done: done));

  Future<void> delete(Reminder r) async {
    await _db.deleteReminder(r.id!);
    await _notes.cancel(r.id!);
    ref.invalidateSelf();
  }
}
