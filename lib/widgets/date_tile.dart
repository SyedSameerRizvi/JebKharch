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

class DateTile extends StatelessWidget {
  const DateTile({super.key, required this.due, this.done = false});
  final DateTime due;
  final bool done;
  @override
  Widget build(BuildContext context) {
    final label = done ? 'Done' : deadlineLabel(due, DateTime.now());
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: label == 'Late'
            ? PocketColors.coral
            : label == 'Aaj' || label == 'Kal'
            ? PocketColors.note
            : PocketColors.mint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: PocketColors.ink),
      ),
    );
  }
}
