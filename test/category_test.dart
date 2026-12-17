import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/presets.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 9);
  Category c(String name, int cost, {int? id}) =>
      Category(id: id, name: name, monthlyCost: cost, emoji: '🎬', createdAt: t0);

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
    expect([b.id, b.name, b.monthlyCost, b.emoji, b.createdAt],
        [7, 'Netflix', 1100, '🎬', t0]);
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
}
