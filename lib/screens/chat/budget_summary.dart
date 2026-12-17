import 'package:material_ui/material_ui.dart';

import '../../bot/snapshot.dart';
import '../../models/category.dart';

class BudgetSummary extends StatelessWidget {
  const BudgetSummary({super.key, required this.snapshot});
  final BotSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    if (snapshot.allowance == 0) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final over = snapshot.overBy > 0;
    final days = snapshot.daysLeft;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              over
                  ? 'Over allowance by'
                  : 'Daily limit  ·  ${days == 1 ? "Last day" : "$days days left"}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              formatRs(over ? snapshot.overBy : snapshot.dailyLimit),
              style: theme.textTheme.displaySmall?.copyWith(
                color: over ? colors.error : colors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
