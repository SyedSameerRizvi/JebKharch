import 'dart:async';
import 'dart:js_interop';

import 'shared/models/reminder.dart';

@JS('jugaarReminderSet')
external void _reminderSet();

@JS('jugaarAlert')
external void _alert(String title, String body);

/// Stands in for ../lib/services/notifications.dart (tool/build.mjs swaps it).
/// shortcut: rings only while the page is open; use Web Push for closed tabs.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _pending = <int, ({DateTime at, Reminder reminder})>{};

  /// Page opened: pick up the saved reminders again. The "in 1 minute" demo
  /// ones only ring after a save, or they would ring on every visit.
  void start(List<Reminder> saved) {
    for (final r in saved) {
      if (r.remindBeforeMin != Reminder.demoLead) _set(r);
    }
    // One clock instead of a timer each: browsers cut long timers short.
    Timer.periodic(const Duration(seconds: 1), (_) => _ring(DateTime.now()));
  }

  Future<void> sync(Reminder r) async {
    if (_set(r)) _reminderSet();
  }

  Future<void> cancel(int id) async => _pending.remove(id);

  bool _set(Reminder r) {
    _pending.remove(r.id);
    final at = triggerTime(r, DateTime.now());
    if (at == null) return false;
    _pending[r.id!] = (at: at, reminder: r);
    return true;
  }

  void _ring(DateTime now) {
    final due = _pending.values.where((p) => !p.at.isAfter(now)).toList();
    for (final (at: _, reminder: r) in due) {
      _pending.remove(r.id);
      _alert('⏰ ${r.title}', 'Due ${formatDue(r.dueAt)}. Lock in 🔒');
    }
  }
}
