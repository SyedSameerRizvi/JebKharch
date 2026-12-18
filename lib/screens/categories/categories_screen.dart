import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../bot/snapshot.dart';
import '../../models/category.dart';
import '../../providers/categories_provider.dart';
import '../../theme.dart';
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';
import '../account/account_screen.dart';
import 'category_form_screen.dart';

/// Kharcha tab (AGENTS.md 7.1): monthly costs as paper slips above the pocket
/// they go into, biggest first.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final allowance = ref.watch(allowanceProvider).value ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kharcha'),
        actions: const [AccountButton()],
      ),
      body: TabReveal(
        tab: 1,
        child: categories.when(
          loading: () => const PocketLoader(),
          error: (e, _) => const Center(
            child: Text('Kharcha load nahi hua. App restart karo.'),
          ),
          data: (list) {
            final s = buildSnapshot(
              allowance: allowance,
              categories: list,
              now: DateTime.now(),
            );
            return Column(
              children: [
                Expanded(
                  child: AnimatedRows<Category>(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
                    items: s.categories,
                    keyOf: (c) => c.id ?? c.name,
                    header: Rise(0, child: _Header(s: s)),
                    row: (c, i) => Rise(
                      i + 1,
                      lift: 150,
                      turn: i.isEven ? -.16 : .16,
                      child: _Slip(
                        category: c,
                        index: i,
                        perDay: allowance > 0 ? s.dailyIfDropped(c) : 0,
                      ),
                    ),
                  ),
                ),
                const _PocketEdge(),
              ],
            );
          },
        ),
      ),
    );
  }
}

void _openForm(BuildContext context, [Category? c]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => CategoryFormScreen(category: c)));

class _Header extends ConsumerWidget {
  const _Header({required this.s});
  final BotSnapshot s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Har mahine fixed',
          style: text.bodyLarge?.copyWith(color: context.colors.muted),
        ),
        CountingRupees(s.total, style: text.displayMedium),
        Text(
          s.allowance > 0
              ? '${s.pctOf(s.total)}% of ${formatRs(s.allowance)} allowance'
              : 'Allowance set nahi hai abhi.',
          style: text.bodyMedium,
        ),
        if (s.allowance > 0)
          Text(
            s.overBy > 0
                ? '${formatRs(s.overBy)} over budget'
                : '${formatRs(s.free)} free · ${formatRs(s.dailyLimit)}/day till month-end',
            style: text.bodyMedium?.copyWith(
              color: s.overBy > 0 ? context.colors.alert : context.colors.muted,
              fontWeight: s.overBy > 0 ? FontWeight.w700 : null,
            ),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.only(right: 12),
          ),
          onPressed: () => _editAllowance(context, ref, s.allowance),
          icon: const Icon(Icons.edit_rounded, size: 18),
          label: Text(s.allowance > 0 ? 'Edit allowance' : 'Set allowance'),
        ),
        const SizedBox(height: 14),
        if (s.categories.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Abhi koi kharcha nahi. Netflix, Bykea, etc. jeb mein daalo 👇',
            ),
          ),
      ],
    );
  }
}

class _Slip extends StatelessWidget {
  const _Slip({
    required this.category,
    required this.index,
    required this.perDay,
  });
  final Category category;
  final int index;

  /// Daily limit without this cost; 0 hides the line.
  final int perDay;

  @override
  Widget build(BuildContext context) {
    final c = category;
    final text = Theme.of(context).textTheme
        .apply(bodyColor: context.colors.ink, displayColor: context.colors.ink);
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final amount = Text(formatRs(c.monthlyCost), style: text.headlineSmall);
    final slip = Pressable(
      child: Material(
        color: context.colors.slips[index % context.colors.slips.length],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          // The ground-coloured edge keeps overlapping slips apart.
          side: BorderSide(color: context.colors.ground, width: 3),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openForm(context, c),
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 20, 18, large ? 20 : 34),
            child: Row(
              children: [
                Text(c.emoji ?? '💸', style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: text.titleMedium),
                      if (perDay > 0)
                        Text(
                          'Chora to ${formatRs(perDay)}/day',
                          style: text.bodySmall,
                        ),
                      if (large) amount,
                    ],
                  ),
                ),
                if (!large) ...[const SizedBox(width: 10), amount],
              ],
            ),
          ),
        ),
      ),
    );
    if (large) return slip;
    return Align(
      heightFactor: .86, // the next slip covers the empty bottom edge
      alignment: Alignment.topCenter,
      child: Transform.rotate(
        angle: const [-.022, .018, -.012][index % 3],
        child: slip,
      ),
    );
  }
}

/// The top of the pocket, fixed at the bottom: slips scroll in behind it.
class _PocketEdge extends StatelessWidget {
  const _PocketEdge();
  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colors.pocket,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 34,
          width: double.infinity,
          child: CustomPaint(painter: _LipPainter(context.colors)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
          child: Pressable(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: context.colors.stitch,
                foregroundColor: context.colors.ink,
              ),
              onPressed: () => _openForm(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Jeb mein kharcha daalo'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _LipPainter extends CustomPainter {
  const _LipPainter(this.colors);
  final Palette colors;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.pocketShade);
    final stitch = Paint()
      ..color = colors.stitch
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (double x = 18; x < size.width - 18; x += 19) {
      canvas.drawLine(Offset(x, 18), Offset(x + 9, 18), stitch);
    }
  }

  @override
  bool shouldRepaint(_LipPainter old) => colors != old.colors;
}

Future<void> _editAllowance(
  BuildContext context,
  WidgetRef ref,
  int current,
) async {
  final form = GlobalKey<FormState>();
  late int allowance;
  final value = await showDialog<int>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: const Text('Monthly allowance (Rs)'),
      content: Form(
        key: form,
        child: TextFormField(
          initialValue: current > 0 ? '$current' : '',
          onSaved: (text) => allowance = int.parse(text!.trim()),
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: '25000',
            prefixText: 'Rs ',
          ),
          validator: validateAllowance,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              form.currentState!.save();
              Navigator.pop(c, allowance);
            }
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (value == null || !context.mounted) return;
  try {
    await ref.read(allowanceProvider.notifier).set(value);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Allowance save nahi hua. Try again.')),
    );
  }
}
