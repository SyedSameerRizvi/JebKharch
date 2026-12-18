import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../bot/snapshot.dart';
import '../../models/category.dart';
import '../../providers/bot_provider.dart';
import '../../theme.dart';
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';
import '../shell.dart';

/// "Le lun?": type a price or tap costs to drop, and the pocket shows what the
/// daily limit would become. Nothing is saved.
class CheckScreen extends ConsumerStatefulWidget {
  const CheckScreen({super.key});
  @override
  ConsumerState<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends ConsumerState<CheckScreen> {
  final _price = TextEditingController();
  final _dropped = <int?>{};

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_price.text) ?? 0;

  void _setPrice(int amount) => setState(() {
    final text = amount == 0 ? '' : '$amount';
    _price.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });

  void _ask(BotSnapshot now, BotSnapshot after) {
    final question = checkQuestion(now, after, _amount);
    Navigator.of(context).popUntil((r) => r.isFirst);
    ref.read(tabProvider.notifier).select(botTab);
    ref.read(askProvider.notifier).ask(question);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(snapshotProvider).value;
    if (now == null) return const Scaffold(body: Center(child: PocketLoader()));
    final text = Theme.of(context).textTheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final priceError = _price.text.trim().isEmpty
        ? null
        : validateCost(_price.text);
    final after = priceError != null
        ? now
        : now.tryOut(price: _amount, dropped: _dropped);
    final changed = _price.text.isNotEmpty || _dropped.isNotEmpty;
    final worse = after.free < now.free;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Le lun?'),
        actions: [
          AnimatedOpacity(
            opacity: changed ? 1 : 0,
            duration: still ? Duration.zero : const Duration(milliseconds: 200),
            child: TextButton(
              onPressed: changed
                  ? () {
                      _dropped.clear();
                      _setPrice(0);
                    }
                  : null,
              child: const Text('Reset'),
            ),
          ),
        ],
      ),
      body: PageReveal(
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            TextField(
              controller: _price,
              keyboardType: TextInputType.number,
              style: text.headlineSmall,
              decoration: InputDecoration(
                labelText: 'Kitne ka hai?',
                prefixText: 'Rs ',
                errorText: priceError,
                errorMaxLines: 3,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final more in const [500, 1000, 5000])
                  ActionChip(
                    label: Text('+${formatRs(more)}'),
                    onPressed:
                        priceError != null || _amount + more > Category.maxCost
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            _setPrice(_amount + more);
                          },
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: PocketGauge(snapshot: after),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              liveRegion: true,
              child: AnimatedSwitcher(
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 250),
                child: Text(
                  checkVerdict(now, after),
                  key: ValueKey(checkVerdict(now, after)),
                  textAlign: TextAlign.center,
                  style: text.titleLarge?.copyWith(
                    color: worse && after.overBy > 0
                        ? context.colors.alert
                        : null,
                  ),
                ),
              ),
            ),
            if (now.monthly.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('Is ke badle kya chhorun?', style: text.titleMedium),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 12,
                children: [
                  for (final (i, c) in now.monthly.indexed)
                    Rise(
                      i,
                      turn: i.isEven ? -.16 : .16,
                      child: _Slip(
                        cost: c,
                        color: context
                            .colors
                            .slips[i % context.colors.slips.length],
                        dropped: _dropped.contains(c.id),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(
                            () => _dropped.remove(c.id) || _dropped.add(c.id),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            Pressable(
              child: FilledButton.icon(
                onPressed:
                    (_amount > 0 || _dropped.isNotEmpty) && priceError == null
                    ? () => _ask(now, after)
                    : null,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
                label: const Text('Jebby se poocho'),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Sirf check hai, kuch save nahi hota.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: context.colors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// A cost on its paper slip. Dropped, it shrinks, tilts and is crossed out.
class _Slip extends StatelessWidget {
  const _Slip({
    required this.cost,
    required this.color,
    required this.dropped,
    required this.onTap,
  });
  final Category cost;
  final Color color;
  final bool dropped;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final time = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 350);
    final ink = context.colors.ink;
    return Semantics(
      button: true,
      selected: dropped,
      label:
          '${cost.name}, ${formatRs(cost.monthlyCost)}, '
          '${dropped ? 'chhor diya' : 'rakha hai'}',
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedRotation(
        turns: dropped ? -.012 : 0,
        duration: time,
        curve: Curves.easeOutBack,
        child: AnimatedScale(
          scale: dropped ? .92 : 1,
          duration: time,
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: dropped ? .7 : 1,
            duration: time,
            child: Material(
              color: color,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Text.rich(
                      TextSpan(
                        text: '${cost.emoji ?? '💸'}  ${cost.name}\n',
                        style: TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w700,
                          decoration: dropped
                              ? TextDecoration.lineThrough
                              : null,
                          decorationColor: ink,
                          decorationThickness: 2,
                        ),
                        children: [
                          TextSpan(
                            text: formatRs(cost.monthlyCost),
                            style: const TextStyle(fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
