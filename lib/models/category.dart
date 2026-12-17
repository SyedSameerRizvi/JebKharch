/// A monthly cost the user typed in (AGENTS.md 6 / 7.1). Money is whole PKR.
class Category {
  const Category({
    this.id,
    required this.name,
    required this.monthlyCost,
    this.emoji,
  });

  final int? id;
  final String name;
  final int monthlyCost;
  final String? emoji;

  factory Category.fromMap(Map<String, Object?> m) => Category(
    id: m['id'] as int,
    name: m['name'] as String,
    monthlyCost: m['monthly_cost'] as int,
    emoji: m['emoji'] as String?,
  );
}
