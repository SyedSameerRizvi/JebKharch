/// Quick-pick chips for Categories and onboarding (AGENTS.md 7.1).
/// Typical monthly PKR for a Karachi student; editable once picked.
class Preset {
  const Preset(this.name, this.emoji, this.cost);
  final String name;
  final String emoji;
  final int cost;
}

const presets = [
  Preset('Bykea', '🏍️', 4000),
  Preset('Careem', '🚗', 3000),
  Preset('Netflix', '🎬', 1100),
  Preset('Spotify', '🎧', 350),
  Preset('YouTube Premium', '▶️', 480),
  Preset('Foodpanda', '🍔', 3000),
  Preset('Mobile package', '📱', 1000),
  Preset('Canteen', '🍟', 4000),
  Preset('Petrol', '⛽', 5000),
];
