import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/bot/greetings.dart';
import 'package:jebkharch/bot/fallback.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/widgets/pocket.dart';
import 'package:jebkharch/widgets/date_tile.dart';

void main() {
  BotSnapshot budget(int total, {int allowance = 100}) => BotSnapshot(
    allowance: allowance,
    categories: [
      Category(
        name: 'Foodpanda',
        monthlyCost: total,
        createdAt: DateTime(2026),
      ),
    ],
    daysLeft: 14,
  );
  test('Pocket mood uses exact overage, including a rounded 100 percent', () {
    expect(pocketMood(budget(59)), PocketMood.happy);
    expect(pocketMood(budget(60)), PocketMood.worried);
    expect(pocketMood(budget(100)), PocketMood.worried);
    expect(pocketMood(budget(10001, allowance: 10000)), PocketMood.broke);
    expect(pocketMood(budget(0, allowance: 0)), PocketMood.waiting);
  });
  test('Calendar labels cover tonight and month boundary', () {
    final now = DateTime(2026, 12, 31, 12);
    expect(deadlineLabel(DateTime(2026, 12, 31, 23, 59), now), 'Aaj');
    expect(deadlineLabel(DateTime(2027, 1, 1), now), 'Kal');
    expect(deadlineLabel(DateTime(2027, 1, 2), now), '2 din');
    expect(deadlineLabel(DateTime(2026, 12, 31, 11), now), 'Late');
  });
  test('Comparison needs a saved cost and keep/drop intent', () {
    final s = budget(20);
    expect(
      comparisonCost(s, 'Foodpanda rakhun ya chor dun?')?.name,
      'Foodpanda',
    );
    expect(comparisonCost(s, 'Netflix chor dun?'), isNull);
    expect(comparisonCost(s, 'Foodpanda mein 500 add kar'), isNull);
    expect(comparisonCost(s, 'Foodpanda cost?'), isNull);
  });
  test('Short greeting contains hello and vibe, no figures', () {
    expect(
      homeGreeting(budget(59), nickname: 'Ali'),
      'Assalam o alaikum Ali. Not bad, not great.',
    );
    expect(homeGreeting(budget(101)), isNot(matches(RegExp(r'\d'))));
  });
}
