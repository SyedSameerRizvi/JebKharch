import 'package:jebkharch/bot/fallback.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/presets.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 9);
  Category c(String name, int cost, {int? id}) => Category(
    id: id,
    name: name,
    monthlyCost: cost,
    emoji: '🎬',
    createdAt: t0,
  );

  test('monthlyTotal', () {
    expect(monthlyTotal([]), 0);
    expect(monthlyTotal([c('Netflix', 1100), c('Bykea', 4000)]), 5100);
  });

  test('percentOfAllowance floors and handles 0 allowance', () {
    expect(percentOfAllowance(5100, 25000), 20);
    expect(percentOfAllowance(5100, 0), 0);
    expect(percentOfAllowance(5100, -5), 0);
    expect(percentOfAllowance(30000, 25000), 120);
    expect(percentOfAllowance(1, 3), 33);
  });

  test('formatRs', () {
    expect(formatRs(0), 'Rs 0');
    expect(formatRs(999), 'Rs 999');
    expect(formatRs(1000), 'Rs 1,000');
    expect(formatRs(1100), 'Rs 1,100');
    expect(formatRs(25000), 'Rs 25,000');
    expect(formatRs(1000000), 'Rs 1,000,000');
    expect(formatRs(-1500), '-Rs 1,500');
  });

  group('dailyLimit', () {
    test('last day of month = all free money', () {
      expect(dailyLimit(650, DateTime(2026, 12, 31, 23)), 650);
      expect(dailyLimit(650, DateTime(2026, 2, 28)), 650);
    });
    test('mid-month counts today, floors', () {
      // 17 Dec -> 15 days left incl. today
      expect(dailyLimit(19900, DateTime(2026, 12, 17)), 1326);
      // 1 Feb 2026 -> 28 days
      expect(dailyLimit(28000, DateTime(2026, 2, 1)), 1000);
    });
    test('zero or negative free -> 0', () {
      expect(dailyLimit(0, DateTime(2026, 12, 17)), 0);
      expect(dailyLimit(-3000, DateTime(2026, 12, 17)), 0);
    });
  });

  test('toMap/fromMap round trip', () {
    final a = c('Netflix', 1100, id: 7);
    final m = a.toMap();
    expect(m['monthly_cost'], 1100);
    final b = Category.fromMap(m);
    expect(
      [b.id, b.name, b.monthlyCost, b.emoji, b.createdAt],
      [7, 'Netflix', 1100, '🎬', t0],
    );
    expect(c('x', 1).toMap().containsKey('id'), isFalse);
  });

  test('validators', () {
    expect(validateCategoryName('  '), isNotNull);
    expect(validateCategoryName('a' * 41), isNotNull);
    expect(validateCategoryName('Netflix'), isNull);
    expect(validateCost(''), isNotNull);
    expect(validateCost('-1'), isNotNull);
    expect(validateCost('1000001'), isNotNull);
    expect(validateCost('12.5'), isNotNull);
    expect(validateCost('0'), isNull);
    expect(validateCost('1000000'), isNull);
  });

  test('presets are valid categories', () {
    for (final p in presets) {
      expect(validateCategoryName(p.name), isNull);
      expect(validateCost('${p.cost}'), isNull);
    }
  });

  test('validateAllowance: 1..1,000,000 whole rupees', () {
    expect(validateAllowance(''), isNotNull);
    expect(validateAllowance('0'), isNotNull);
    expect(validateAllowance('-5'), isNotNull);
    expect(validateAllowance('1000001'), isNotNull);
    expect(validateAllowance('2500.5'), isNotNull);
    expect(validateAllowance('1'), isNull);
    expect(validateAllowance(' 25000 '), isNull);
    expect(validateAllowance('1000000'), isNull);
  });

  test('a one-time cost counts only in its own month and is never a cut', () {
    final all = [
      c('Petrol', 5000),
      Category(
        name: 'Movie ticket',
        monthlyCost: 9000,
        once: true,
        createdAt: DateTime(2026, 12, 18),
      ),
    ];
    final dec = buildSnapshot(
      allowance: 25000,
      categories: all,
      now: DateTime(2026, 12, 18),
    );
    expect((dec.total, dec.free, dec.dailyLimit), (14000, 11000, 785));
    expect(dec.monthly.map((c) => c.name), ['Petrol']);
    final ticket = (dec.toJson()['categories'] as List).first as Map;
    expect(ticket['one_time'], true);
    expect(ticket.containsKey('daily_limit_if_dropped'), false);
    final lastDay = buildSnapshot(
      allowance: 25000,
      categories: all,
      now: DateTime(2026, 12, 31, 23, 59),
    );
    expect((lastDay.total, lastDay.dailyLimit), (14000, 11000));
    final newMonth = buildSnapshot(
      allowance: 25000,
      categories: all,
      now: DateTime(2027, 1, 1),
    );
    expect(
      (newMonth.total, newMonth.daysLeft, newMonth.dailyLimit),
      (5000, 31, 645),
    );
    expect(comparisonCost(dec, 'movie chor dun?'), null);
    expect(fallbackReply(dec, 'movie?'), contains('lag chuke'));
    for (final now in [DateTime(2027, 1, 1), DateTime(2027, 12, 18)]) {
      final s = buildSnapshot(allowance: 25000, categories: all, now: now);
      expect(s.total, 5000);
    }
    expect(Category.fromMap(all[1].copyWith(id: 1).toMap()).once, true);
    expect(
      Category.fromMap(all[0].copyWith(id: 1).toMap()..remove('once')).once,
      false,
    );
  });

  test('over budget from one-time costs alone never crashes', () {
    final s = buildSnapshot(
      allowance: 1000,
      categories: [
        Category(name: 'Trip', monthlyCost: 5000, once: true, createdAt: t0),
      ],
      now: t0,
    );
    expect(fallbackReply(s, 'kya cut karun'), contains('Rs 4,000'));
  });
}
