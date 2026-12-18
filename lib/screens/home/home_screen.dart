import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../bot/greetings.dart';
import '../../providers/bot_provider.dart';
import '../../models/category.dart';
import '../../models/reminder.dart';
import '../../providers/account_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/reminders_provider.dart';
import '../account/account_screen.dart';
import '../shell.dart';

/// Home tab (AGENTS.md 12): greeting, total vs allowance, next 3 reminders,
/// "Ask the bot".
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final nickname = ref.watch(nicknameProvider).value;
    final total = monthlyTotal(ref.watch(categoriesProvider).value ?? []);
    final allowance = ref.watch(allowanceProvider).value ?? 0;
    final now = DateTime.now();
    final next = sortForList(
      ref.watch(remindersProvider).value ?? [],
      now,
    ).where((r) => !r.done).take(3).toList();
    final pct = percentOfAllowance(total, allowance);
    final free = allowance - total;

    return Scaffold(
      appBar: AppBar(
        // Long-press = hidden demo switch for the "in 1 minute" lead time (7.2).
        title: GestureDetector(
          onLongPress: () {
            ref.read(demoModeProvider.notifier).toggle();
            final on = ref.read(demoModeProvider);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(on ? 'Demo mode on 🎬' : 'Demo mode off')),
            );
          },
          child: const Text('JebKharch'),
        ),
        actions: [
          if (ref.watch(cloudProvider) != null)
            IconButton(
              tooltip: 'Account',
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => openAccount(context),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                ref
                        .watch(snapshotProvider)
                        .whenOrNull(
                          data: (s) => greeting(s, nickname: nickname),
                        ) ??
                    'Assalam o alaikum${nickname == null || nickname.isEmpty ? '' : ' $nickname'} 👋',
                style: text.titleMedium,
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Monthly kharcha', style: text.labelLarge),
                  Text(
                    formatRs(total),
                    style: text.displaySmall?.copyWith(
                      color: free < 0 && allowance > 0
                          ? colors.error
                          : colors.primary,
                    ),
                  ),
                  if (allowance > 0) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                      minHeight: 9,
                      borderRadius: BorderRadius.circular(8),
                      color: free < 0 ? colors.error : colors.primary,
                      value: pct.clamp(0, 100) / 100,
                      // Bar semantics must stay 0..100%; the real % is in the text below.
                      semanticsLabel: 'Spent of allowance',
                    ),
                    const SizedBox(height: 8),
                    Text('$pct% of ${formatRs(allowance)} allowance'),
                    const SizedBox(height: 8),
                    Text(
                      free < 0
                          ? 'Budget se ${formatRs(-free)} upar 💀'
                          : 'Free: ${formatRs(free)} · ${formatRs(dailyLimit(free, now))}/day till month-end',
                    ),
                  ] else
                    const Text(
                      'Allowance set nahi hai. Kharcha tab mein set karo.',
                    ),
                ],
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Next deadlines', style: text.titleMedium),
                  const SizedBox(height: 8),
                  if (next.isEmpty)
                    const Text('Koi deadline nahi abhi. Chill 😌')
                  else
                    for (final r in next)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(r.title),
                        subtitle: Text(
                          '${Reminder.kindLabels[r.kind] ?? r.kind} · ${formatDue(r.dueAt)}'
                          '${statusOf(r, now) == ReminderStatus.overdue ? ' · Overdue' : ''}',
                        ),
                      ),
                ],
              ),
            ),
          ),
          const BackupCard(),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => ref.read(tabProvider.notifier).select(botTab),
            icon: const Text('🤖'),
            label: const Text('Ask the bot'),
          ),
        ],
      ),
    );
  }
}
