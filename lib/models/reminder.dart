/// A user-made reminder (AGENTS.md 6 / 7.2). `id` is also the notification id.
class Reminder {
  const Reminder({
    this.id,
    required this.title,
    this.kind = 'assignment',
    required this.dueAt,
    this.remindBeforeMin = 1440,
    this.done = false,
  });

  final int? id;
  final String title;
  final String kind; // assignment | bill | other
  final DateTime dueAt;
  final int remindBeforeMin; // 1440 | 180 | 60 | 0, or [demoLead]
  final bool done;

  static const kindLabels = {
    'assignment': '📚 Assignment',
    'bill': '💸 Bill',
    'other': '📌 Other',
  };

  /// Hidden demo lead time: the notification fires 1 minute after saving.
  static const demoLead = -1;

  /// Lead times the user can pick, label by minutes.
  static const leadLabels = {
    1440: '1 day before',
    180: '3 hours before',
    60: '1 hour before',
    0: 'At due time',
  };

  Reminder copyWith({
    int? id,
    String? title,
    String? kind,
    DateTime? dueAt,
    int? remindBeforeMin,
    bool? done,
  }) => Reminder(
    id: id ?? this.id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    dueAt: dueAt ?? this.dueAt,
    remindBeforeMin: remindBeforeMin ?? this.remindBeforeMin,
    done: done ?? this.done,
  );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'title': title,
    'kind': kind,
    'due_at': dueAt.millisecondsSinceEpoch,
    'remind_before_min': remindBeforeMin,
    'done': done ? 1 : 0,
  };

  factory Reminder.fromMap(Map<String, Object?> m) => Reminder(
    id: m['id'] as int,
    title: m['title'] as String,
    kind: m['kind'] as String,
    dueAt: DateTime.fromMillisecondsSinceEpoch(m['due_at'] as int),
    remindBeforeMin: m['remind_before_min'] as int,
    done: (m['done'] as int) == 1,
  );
}

/// When the notification should fire, or null if it must not be scheduled
/// (done, or the trigger time is already past).
DateTime? triggerTime(Reminder r, DateTime now) {
  if (r.done) return null;
  // shortcut: demo lead re-fires 1 min after every save/edit, fine for the stage demo; drop after the hackathon.
  if (r.remindBeforeMin == Reminder.demoLead) {
    return now.add(const Duration(minutes: 1));
  }
  final t = r.dueAt.subtract(Duration(minutes: r.remindBeforeMin));
  return t.isAfter(now) ? t : null;
}

enum ReminderStatus { upcoming, dueSoon, overdue, done }

/// dueSoon = not due yet but the reminder time has passed (nothing scheduled).
ReminderStatus statusOf(Reminder r, DateTime now) {
  if (r.done) return ReminderStatus.done;
  if (!r.dueAt.isAfter(now)) return ReminderStatus.overdue;
  if (triggerTime(r, now) == null) return ReminderStatus.dueSoon;
  return ReminderStatus.upcoming;
}

/// List order (7.2): upcoming by due date, then overdue, then done.
List<Reminder> sortForList(List<Reminder> all, DateTime now) {
  int group(Reminder r) => switch (statusOf(r, now)) {
    ReminderStatus.upcoming || ReminderStatus.dueSoon => 0,
    ReminderStatus.overdue => 1,
    ReminderStatus.done => 2,
  };
  return [...all]..sort((a, b) {
    final g = group(a).compareTo(group(b));
    return g != 0 ? g : a.dueAt.compareTo(b.dueAt);
  });
}

/// The only reminder data the bot may see (AGENTS.md 3.9): kind + due time of
/// the next 3 not-done reminders due within 7 days. Never the title.
List<Map<String, String>> upcomingForBot(List<Reminder> all, DateTime now) {
  final limit = now.add(const Duration(days: 7));
  final next =
      all
          .where((r) => !r.done && r.dueAt.isAfter(now) && !r.dueAt.isAfter(limit))
          .toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  return [
    for (final r in next.take(3)) {'kind': r.kind, 'due': _isoMinute(r.dueAt)},
  ];
}

String _two(int n) => n.toString().padLeft(2, '0');

/// Local time as `2026-12-20T23:59`, the format in the snapshot example.
String _isoMinute(DateTime d) =>
    '${d.year}-${_two(d.month)}-${_two(d.day)}T${_two(d.hour)}:${_two(d.minute)}';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `Sun 20 Dec, 11:59 PM`
String formatDue(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final ampm = d.hour < 12 ? 'AM' : 'PM';
  return '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}, '
      '$h:${_two(d.minute)} $ampm';
}
