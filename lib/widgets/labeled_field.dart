import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// A label above its field. All labels and fields share the same edges.
class LabeledField extends StatelessWidget {
  const LabeledField(this.label, {super.key, required this.child});
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: context.colors.muted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(label: label, child: child),
      ],
    ),
  );
}

/// The character counter, only when the limit is close.
Widget? nearLimitCounter(
  BuildContext context, {
  required int currentLength,
  required int? maxLength,
  required bool isFocused,
}) => maxLength == null || currentLength < maxLength * .8
    ? null
    : Text(
        '$currentLength/$maxLength',
        style: Theme.of(context).textTheme.bodySmall,
      );
