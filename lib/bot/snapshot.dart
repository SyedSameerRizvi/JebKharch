import '../models/category.dart';

/// Everything the bot may know about the user (AGENTS.md 3.9, 7.3): kharcha
/// only, never reminders.
/// Built fresh from the database before every message, so the bot always
/// works from the user's latest kharchay. All rupee math happens here; the
/// LLM only quotes these numbers (AGENTS.md 3.12).
class BotSnapshot {
  BotSnapshot({
    required this.allowance,
    required List<Category> categories,
    required this.daysLeft,
  }) : categories = [...categories]
         ..sort((a, b) => b.monthlyCost.compareTo(a.monthlyCost));

  final int allowance;
  final List<Category> categories; // most expensive first
  final int daysLeft; // including today

  /// Costs that can still be cut; one-time costs are already spent.
  List<Category> get monthly => [
    for (final c in categories)
      if (!c.once) c,
  ];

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

  /// What this month would look like after buying something for [price] and
  /// dropping the costs with ids in [dropped]. Nothing is saved.
  BotSnapshot tryOut({int price = 0, Set<int?> dropped = const {}}) =>
      BotSnapshot(
        allowance: allowance,
        daysLeft: daysLeft,
        categories: [
          for (final c in categories)
            if (!dropped.contains(c.id)) c,
          if (price > 0)
            Category(name: '', monthlyCost: price, createdAt: DateTime(0)),
        ],
      );

  /// Sent to the proxy. Every number is precomputed so the model never does math.
  Map<String, Object?> toJson() => {
    'allowance': allowance,
    'categories': [
      // The Worker keeps 30 too; a long list would pass its size limit.
      for (final c in categories.take(30))
        {
          'name': c.name,
          'cost': c.monthlyCost,
          'pct_of_allowance': pctOf(c.monthlyCost),
          if (c.once)
            'one_time': true
          else
            'daily_limit_if_dropped': dailyIfDropped(c),
        },
    ],
    'total': total,
    'pct_of_allowance': pctOf(total),
    'free': free,
    'over_budget_by': overBy,
    'days_left': daysLeft,
    'daily_limit': dailyLimit,
  };
}

BotSnapshot buildSnapshot({
  required int allowance,
  required List<Category> categories,
  required DateTime now,
}) => BotSnapshot(
  allowance: allowance < 0 ? 0 : allowance,
  categories: [
    for (final c in categories)
      if (c.countsIn(now)) c,
  ],
  // Day 0 of next month = last day of this month.
  daysLeft: DateTime(now.year, now.month + 1, 0).day - now.day + 1,
);

/// The "Le lun?" answer in one line.
String checkVerdict(BotSnapshot now, BotSnapshot after) {
  if (after.free == now.free) return 'Price likho ya koi kharcha tap karo';
  if (after.overBy > 0) {
    return now.overBy == 0
        ? 'L. Budget ${formatRs(after.overBy)} se over ho jayega'
        : after.overBy < now.overBy
        ? 'Behtar, par abhi bhi ${formatRs(after.overBy)} over'
        : 'Pehle se over ho, ab ${formatRs(after.overBy)}';
  }
  if (now.overBy > 0) return 'W! Budget wapas line pe';
  final change = after.dailyLimit - now.dailyLimit;
  if (change == 0) return 'Farq hi nahi parta, chill';
  if (change > 0) return 'W! Roz ${formatRs(change)} zyada';
  return after.dailyLimit * 2 < now.dailyLimit
      ? 'Soch lo, roz ${formatRs(-change)} kam'
      : 'Ho jayega, roz ${formatRs(-change)} kam';
}

/// The same check as a question for Jebby. The new limit is worked out here, so
/// the model only has to quote it.
String checkQuestion(BotSnapshot now, BotSnapshot after, int price) {
  final kept = {for (final c in after.categories) c.id};
  final gone = [
    for (final c in now.categories)
      if (!kept.contains(c.id)) c.name,
  ];
  // Long lists would not fit in a message.
  final names = gone.length > 3
      ? '${gone.take(3).join(', ')} wagera'
      : gone.join(' aur ');
  final plan = [
    if (price > 0) '${formatRs(price)} ki cheez loon',
    if (gone.isNotEmpty) '$names chhor dun',
  ].join(' aur ');
  final result = after.overBy > 0
      ? 'budget ${formatRs(after.overBy)} se over hoga'
      : 'roz ka limit ${formatRs(after.dailyLimit)} hoga';
  return 'Agar $plan to $result. Theek hai?';
}
