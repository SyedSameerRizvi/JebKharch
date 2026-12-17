import '../models/category.dart';
import '../models/reminder.dart';

/// Everything the bot may know about the user (AGENTS.md 3.9, 7.3).
/// Built fresh from the database before every message, so the bot always
/// works from the user's latest kharchay. All rupee math happens here; the
/// LLM only quotes these numbers (AGENTS.md 3.12).
class BotSnapshot {
  BotSnapshot({
    required this.allowance,
    required List<Category> categories,
    required this.upcoming,
    required this.daysLeft,
  }) : categories = [...categories]
         ..sort((a, b) => b.monthlyCost.compareTo(a.monthlyCost));

  final int allowance;
  final List<Category> categories; // most expensive first
  final List<Map<String, String>> upcoming; // kind + due only, never titles
  final int daysLeft; // including today

  int get total => categories.fold(0, (sum, c) => sum + c.monthlyCost);
  int get free => allowance - total;
  int get overBy => free < 0 ? -free : 0;
  int get dailyLimit => free > 0 ? free ~/ daysLeft : 0;

  /// % of allowance, or null when no allowance is set.
  int? pctOf(int cost) => allowance > 0 ? cost * 100 ~/ allowance : null;

  /// Daily limit if the user dropped [c] this month.
  int dailyIfDropped(Category c) {
    final f = free + c.monthlyCost;
    return f > 0 ? f ~/ daysLeft : 0;
  }

  /// Sent to the proxy. Every number is precomputed so the model never does math.
  Map<String, Object?> toJson() => {
    'allowance': allowance,
    'categories': [
      for (final c in categories)
        {
          'name': c.name,
          'cost': c.monthlyCost,
          'pct_of_allowance': pctOf(c.monthlyCost),
          'daily_limit_if_dropped': dailyIfDropped(c),
        },
    ],
    'total': total,
    'pct_of_allowance': pctOf(total),
    'free': free,
    'over_budget_by': overBy,
    'days_left': daysLeft,
    'daily_limit': dailyLimit,
    'upcoming': upcoming,
  };
}

BotSnapshot buildSnapshot({
  required int allowance,
  required List<Category> categories,
  required List<Reminder> reminders,
  required DateTime now,
}) => BotSnapshot(
  allowance: allowance < 0 ? 0 : allowance,
  categories: categories,
  upcoming: upcomingForBot(reminders, now),
  // Day 0 of next month = last day of this month.
  daysLeft: DateTime(now.year, now.month + 1, 0).day - now.day + 1,
);

/// `Rs 1,100` (AGENTS.md 12).
String rs(int n) {
  final digits = n.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return '${n < 0 ? '-' : ''}Rs $out';
}
