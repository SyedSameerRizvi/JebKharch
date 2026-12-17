import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/reminder.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12, 0);
  Reminder r(int id, DateTime due, {int lead = 1440, bool done = false, String kind = 'assignment'}) =>
      Reminder(id: id, title: 'secret $id', kind: kind, dueAt: due, remindBeforeMin: lead, done: done);

  group('triggerTime', () {
    test('due minus lead time', () {
      expect(triggerTime(r(1, DateTime(2026, 12, 20, 23, 59)), now), DateTime(2026, 12, 19, 23, 59));
      expect(triggerTime(r(1, DateTime(2026, 12, 20, 23, 59), lead: 0), now), DateTime(2026, 12, 20, 23, 59));
    });
    test('past trigger is not scheduled', () {
      // due in 2 h but reminder wanted 3 h before
      expect(triggerTime(r(1, DateTime(2026, 12, 18, 14), lead: 180), now), isNull);
      expect(triggerTime(r(1, DateTime(2026, 12, 17)), now), isNull);
    });
    test('done is never scheduled', () {
      expect(triggerTime(r(1, DateTime(2026, 12, 25), done: true), now), isNull);
    });
    test('demo lead fires 1 minute from now', () {
      expect(triggerTime(r(1, DateTime(2026, 12, 25), lead: Reminder.demoLead), now),
          DateTime(2026, 12, 18, 12, 1));
    });
  });

  test('statusOf', () {
    expect(statusOf(r(1, DateTime(2026, 12, 25)), now), ReminderStatus.upcoming);
    expect(statusOf(r(1, DateTime(2026, 12, 18, 14), lead: 180), now), ReminderStatus.dueSoon);
    expect(statusOf(r(1, DateTime(2026, 12, 17)), now), ReminderStatus.overdue);
    expect(statusOf(r(1, DateTime(2026, 12, 17), done: true), now), ReminderStatus.done);
  });

  test('sortForList: upcoming by date, then overdue, then done', () {
    final list = [
      r(1, DateTime(2026, 12, 30), done: true),
      r(2, DateTime(2026, 12, 10)),
      r(3, DateTime(2026, 12, 25)),
      r(4, DateTime(2026, 12, 18, 14), lead: 180),
    ];
    expect(sortForList(list, now).map((e) => e.id), [4, 3, 2, 1]);
  });

  test('upcomingForBot: next 3 within 7 days, kind + due only', () {
    final list = [
      r(1, DateTime(2026, 12, 20, 23, 59)),
      r(2, DateTime(2026, 12, 19, 9, 5), kind: 'bill'),
      r(3, DateTime(2026, 12, 17)), // past
      r(4, DateTime(2026, 12, 21), done: true), // done
      r(5, DateTime(2026, 12, 26)), // > 7 days
      r(6, DateTime(2026, 12, 22)),
      r(7, DateTime(2026, 12, 23)), // 4th, dropped
    ];
    final out = upcomingForBot(list, now);
    expect(out, [
      {'kind': 'bill', 'due': '2026-12-19T09:05'},
      {'kind': 'assignment', 'due': '2026-12-20T23:59'},
      {'kind': 'assignment', 'due': '2026-12-22T00:00'},
    ]);
    expect(out.toString().contains('secret'), isFalse);
    expect(upcomingForBot([], now), isEmpty);
  });

  test('toMap / fromMap round trip', () {
    final a = r(9, DateTime(2026, 12, 20, 23, 59), lead: 60, done: true, kind: 'bill');
    final b = Reminder.fromMap(a.toMap());
    expect([b.id, b.title, b.kind, b.dueAt, b.remindBeforeMin, b.done],
        [a.id, a.title, a.kind, a.dueAt, a.remindBeforeMin, a.done]);
  });

  test('formatDue', () {
    expect(formatDue(DateTime(2026, 12, 20, 23, 59)), 'Sun 20 Dec, 11:59 PM');
    expect(formatDue(DateTime(2026, 12, 21, 0, 5)), 'Mon 21 Dec, 12:05 AM');
  });
}
