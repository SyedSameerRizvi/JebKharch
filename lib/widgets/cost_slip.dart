import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'motion.dart';
import 'pocket.dart';

/// A monthly cost as a paper slip. With the same [heroTag] on two pages, the
/// slip flies from one to the other.
class CostSlip extends StatelessWidget {
  const CostSlip({
    super.key,
    this.heroTag,
    required this.name,
    required this.cost,
    required this.emoji,
    required this.index,
    required this.line,
    this.lineAlert = false,
    this.onTap,
  });
  final int? heroTag;
  final String name;
  final int cost;
  final String? emoji;

  /// Picks the paper colour.
  final int index;

  /// Small text under the name.
  final String? line;
  final bool lineAlert;
  final VoidCallback? onTap;

  /// The amount goes below the name.
  static bool isLarge(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) > 22;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme
        .apply(bodyColor: colors.ink, displayColor: colors.ink);
    final large = isLarge(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final icon = emoji ?? '💸';
    final amount = CountingRupees(
      cost,
      style: text.headlineSmall?.copyWith(fontSize: 16),
    );
    final slip = Pressable(
      child: Material(
        color: colors.slips[index % colors.slips.length],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          // The ground-coloured edge keeps overlapping slips apart.
          side: BorderSide(color: colors.ground, width: 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 20, 16, large ? 20 : 34),
            child: Row(
              children: [
                // A new emoji pops in.
                AnimatedSwitcher(
                  duration: still
                      ? Duration.zero
                      : const Duration(milliseconds: 350),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: Text(
                    icon,
                    key: ValueKey(icon),
                    style: const TextStyle(fontSize: 28),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleMedium),
                      if (line != null)
                        Text(
                          line!,
                          style: text.bodySmall?.copyWith(
                            fontWeight: lineAlert ? FontWeight.w700 : null,
                          ),
                        ),
                      if (large) amount,
                    ],
                  ),
                ),
                if (!large) ...[const SizedBox(width: 8), amount],
              ],
            ),
          ),
        ),
      ),
    );
    return heroTag == null ? slip : Hero(tag: 'slip $heroTag', child: slip);
  }
}
