import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Calendar dates, not rounded durations: tonight is still Aaj.
String deadlineLabel(DateTime due, DateTime now) {
  if (due.isBefore(now)) return 'Late';
  final days = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  return switch (days) {
    0 => 'Aaj',
    1 => 'Kal',
    _ => '$days din',
  };
}

/// Days left as a small calendar tile: "2 din", "Aaj", "Kal" or "Late".
class DateTile extends StatelessWidget {
  const DateTile({super.key, required this.due});
  final DateTime due;
  @override
  Widget build(BuildContext context) {
    final label = deadlineLabel(due, DateTime.now());
    final text = Theme.of(context).textTheme;
    final days = label.endsWith(' din');
    final soon = label == 'Aaj' || label == 'Kal';
    final on = soon ? context.colors.ink : context.colors.onPocket;
    return Container(
      width: 66,
      height: 66,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: switch (label) {
          'Late' => context.colors.alert,
          'Aaj' || 'Kal' => context.colors.stitch,
          _ => context.colors.pocket,
        },
        borderRadius: BorderRadius.circular(16),
      ),
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                days ? label.split(' ').first : label,
                style: text.headlineSmall?.copyWith(
                  color: on,
                  fontSize: days ? 30 : null,
                  height: 1,
                ),
              ),
              if (days)
                Text(
                  'din',
                  style: text.bodySmall?.copyWith(color: on, height: 1.1),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
