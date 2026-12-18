/// A cost the user typed in (AGENTS.md 6 / 7.1): every month, or [once].
/// Money is whole PKR.
class Category {
  const Category({
    this.id,
    required this.name,
    required this.monthlyCost,
    this.emoji,
    this.once = false,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final int monthlyCost;
  final String? emoji;

  /// Bought one time, e.g. a movie ticket: counts only in the month of
  /// [createdAt].
  final bool once;
  final DateTime createdAt;

  bool countsIn(DateTime month) =>
      !once ||
      (createdAt.year == month.year && createdAt.month == month.month);

  static const maxName = 40;
  static const maxCost = 1000000;

  Category copyWith({int? id, String? name, int? monthlyCost, String? emoji}) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        monthlyCost: monthlyCost ?? this.monthlyCost,
        emoji: emoji ?? this.emoji,
        once: once,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'name': name,
    'monthly_cost': monthlyCost,
    'emoji': emoji,
    'once': once ? 1 : 0,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  factory Category.fromMap(Map<String, Object?> m) => Category(
    id: m['id'] as int,
    name: m['name'] as String,
    monthlyCost: m['monthly_cost'] as int,
    emoji: m['emoji'] as String?,
    once: m['once'] == 1, // not in older backups
    createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
  );
}

/// Sum of all monthly costs, PKR.
int monthlyTotal(List<Category> all) =>
    all.fold(0, (sum, c) => sum + c.monthlyCost);

/// Whole-number percent of the allowance; 0 when no allowance is set.
int percentOfAllowance(int total, int allowance) =>
    allowance <= 0 ? 0 : total * 100 ~/ allowance;

/// Free money per day until month-end (today included), floored, never
/// negative. `free` = allowance - total.
int dailyLimit(int free, DateTime now) {
  if (free <= 0) return 0;
  final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
  return free ~/ (daysInMonth - now.day + 1);
}

/// `Rs 1,100`: comma thousands, no decimals (AGENTS.md 12).
String formatRs(int amount) {
  final digits = amount.abs().toString();
  final grouped = digits.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${amount < 0 ? '-' : ''}Rs $grouped';
}

/// Form validators (7.1): name required, max 40 chars; cost 0..1,000,000.
String? validateCategoryName(String? v) {
  final s = v?.trim() ?? '';
  if (s.isEmpty) return 'Naam likho pehle';
  if (s.length > Category.maxName) return 'Max ${Category.maxName} characters';
  return null;
}

String? validateCost(String? v) {
  final n = int.tryParse(v?.trim() ?? '', radix: 10);
  if (n == null) return 'Whole rupees only, e.g. 1100';
  if (n < 0 || n > Category.maxCost) return 'Rs 0 to ${formatRs(Category.maxCost)}';
  return null;
}

/// Allowance (onboarding): whole rupees 1..1,000,000; 0 would make every %
/// and Rs/day meaningless.
String? validateAllowance(String? v) {
  final n = int.tryParse(v?.trim() ?? '', radix: 10);
  if (n == null) return 'Whole rupees only, e.g. 25000';
  if (n < 1 || n > Category.maxCost) return 'Rs 1 to ${formatRs(Category.maxCost)}';
  return null;
}
