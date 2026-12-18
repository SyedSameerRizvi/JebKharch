import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../bot/greetings.dart';
import '../../bot/snapshot.dart';
import '../../providers/bot_provider.dart';
import '../../models/category.dart';
import '../../models/reminder.dart';
import '../../providers/account_provider.dart';
import '../../providers/reminders_provider.dart';
import '../../theme.dart';
import '../../widgets/motion.dart';
import '../../widgets/palette_button.dart';
import '../../widgets/pocket.dart';
import '../../widgets/date_tile.dart';
import '../account/account_screen.dart';
import '../categories/category_form_screen.dart';
import '../shell.dart';
import 'check_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeState();
}

class _HomeState extends ConsumerState<HomeScreen> {
  BotSnapshot? _shown;
  @override
  Widget build(BuildContext context) {
    final data = ref.watch(snapshotProvider);
    final visible = ref.watch(tabProvider) == 0;
    if (_shown == null || visible) {
      final next = data.value;
      if (next != null) {
        if (_shown != null &&
            _shown!.overBy == 0 &&
            next.overBy > 0 &&
            visible) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) HapticFeedback.lightImpact();
          });
        }
        _shown = next;
      }
    }
    final s = _shown;
    final name = ref.watch(displayNameProvider);
    final now = DateTime.now();
    final next = sortForList(
      ref.watch(remindersProvider).value ?? [],
      now,
    ).where((r) => !r.done).firstOrNull;
    final text = Theme.of(context).textTheme;
    void tab(int i) => ref.read(tabProvider.notifier).select(i);
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () {
            ref.read(demoModeProvider.notifier).toggle();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  ref.read(demoModeProvider)
                      ? 'Demo mode on 🎬'
                      : 'Demo mode off',
                ),
              ),
            );
          },
          child: const Text('Jugaar'),
        ),
        actions: const [PaletteButton(), AccountButton()],
      ),
      body: s == null
          ? Center(
              child: data.hasError
                  ? TextButton(
                      onPressed: () => ref.invalidate(snapshotProvider),
                      child: const Text('Couldn’t load budget. Retry'),
                    )
                  : const PocketLoader(),
            )
          : TabReveal(
              tab: 0,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  Rise(
                    0,
                    child: Text(
                      homeGreeting(s, nickname: name),
                      style: text.bodyLarge?.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 390),
                      child: PocketGauge(snapshot: s, active: visible),
                    ),
                  ),
                  if (s.allowance == 0) ...[
                    Text('Allowance set nahi hai', style: text.titleLarge),
                    FilledButton(
                      onPressed: () => tab(1),
                      child: const Text('Set allowance in Kharcha'),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    Rise(1, child: _BudgetBar(s: s)),
                    if (s.categories.isEmpty)
                      TextButton(
                        onPressed: () => tab(1),
                        child: const Text('Add your first cost in Kharcha'),
                      ),
                  ],
                  const SizedBox(height: 14),
                  Rise(
                    2,
                    child: Pressable(
                      child: s.overBy > 0 && s.monthly.isNotEmpty
                          ? Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => CategoryFormScreen(
                                      category: s.monthly.first,
                                      index: s.categories.indexOf(
                                        s.monthly.first,
                                      ),
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      Text(
                                        s.monthly.first.emoji ?? '💸',
                                        style: const TextStyle(fontSize: 28),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.dailyIfDropped(
                                                        s.monthly.first,
                                                      ) >
                                                      0
                                                  ? '${s.monthly.first.name} chora to ${formatRs(s.dailyIfDropped(s.monthly.first))}/day'
                                                  : s.monthly.first.name,
                                              style: text.titleMedium,
                                            ),
                                            Text(
                                              'Sab se bara monthly kharcha, ${formatRs(s.monthly.first.monthlyCost)}',
                                              style: text.bodySmall?.copyWith(
                                                color: context.colors.muted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : Card(
                              child: InkWell(
                                onTap: () => tab(2),
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: next == null
                                      ? const Text(
                                          'Koi deadline nahi abhi. Chill 😌',
                                        )
                                      : Row(
                                          children: [
                                            SizedBox(
                                              width: 64,
                                              child: Text(
                                                deadlineLabel(next.dueAt, now),
                                                style: text.headlineSmall
                                                    ?.copyWith(
                                                      color:
                                                          context.colors.pocket,
                                                    ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    next.title,
                                                    style: text.titleMedium,
                                                  ),
                                                  Text(
                                                    '${formatDue(next.dueAt)}${statusOf(next, now) == ReminderStatus.overdue ? ' · Overdue' : ''}',
                                                    style: text.bodySmall,
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const Icon(
                                              Icons.arrow_forward_rounded,
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Rise(
                    3,
                    child: Pressable(
                      child: FilledButton.icon(
                        onPressed: () {
                          tab(botTab);
                          if (s.overBy > 0) {
                            ref
                                .read(askProvider.notifier)
                                .ask('Kya cut karun?');
                          }
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded),
                        label: Text(
                          s.overBy > 0 ? 'Kya cut karun?' : 'Jebby se poocho',
                        ),
                      ),
                    ),
                  ),
                  if (s.allowance > 0) ...[
                    const SizedBox(height: 4),
                    Rise(
                      4,
                      child: Pressable(
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CheckScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.shopping_bag_outlined),
                          label: const Text('Kuch lena hai? Pehle check karo'),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const Rise(5, child: BackupCard()),
                ],
              ),
            ),
    );
  }
}

/// This month's costs against free money, resized as they change.
class _BudgetBar extends StatelessWidget {
  const _BudgetBar({required this.s});
  final BotSnapshot s;
  @override
  Widget build(BuildContext context) {
    final over = s.overBy > 0;
    Widget figure(int amount, String what) => Text.rich(
      TextSpan(
        text: formatRs(amount),
        style: const TextStyle(fontWeight: FontWeight.w700),
        children: [
          TextSpan(
            text: ' $what',
            style: TextStyle(
              fontWeight: FontWeight.w400,
              color: context.colors.muted,
            ),
          ),
        ],
      ),
    );
    Widget part(Color color) => DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: '${s.pctOf(s.total)}% of allowance kharcha',
          child: SizedBox(
            height: 12,
            child: LayoutBuilder(
              builder: (context, c) => TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: (s.total / s.allowance).clamp(0.0, 1.0),
                ),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (_, share, _) {
                  // No gap when one side is all there is.
                  final gap = share > .01 && share < .99 ? 4.0 : 0.0;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: (c.maxWidth - gap) * share,
                        child: part(
                          over ? context.colors.alert : context.colors.rivet,
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(child: part(context.colors.pocket)),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 20,
          runSpacing: 4,
          children: [
            figure(s.total, 'kharcha'),
            over ? figure(s.allowance, 'allowance') : figure(s.free, 'free'),
          ],
        ),
      ],
    );
  }
}
