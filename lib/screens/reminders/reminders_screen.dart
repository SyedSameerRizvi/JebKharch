import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reminder.dart';
import '../../providers/reminders_provider.dart';
import '../categories/categories_screen.dart'; // temp: remove when the 4-tab shell lands
import '../chat/chat_screen.dart'; // temp: remove when the 4-tab shell lands
import 'reminder_form_screen.dart';

/// Reminders tab (AGENTS.md 7.2): upcoming first, overdue highlighted, done at
/// the bottom. Plain Material; Codex owns the styling.
class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersProvider);
    return Scaffold(
      appBar: AppBar(
        // Long-press = hidden demo switch for the "in 1 minute" lead time.
        title: GestureDetector(
          onLongPress: () {
            ref.read(demoModeProvider.notifier).toggle();
            final on = ref.read(demoModeProvider);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(on ? 'Demo mode on 🎬' : 'Demo mode off')),
            );
          },
          child: const Text('Reminders'),
        ),
        actions: [
          // temp: remove both when the 4-tab shell lands
          IconButton(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            tooltip: 'Open Kharcha',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CategoriesScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Ask the bot',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ChatScreen()),
            ),
            icon: const Text('🤖', style: TextStyle(fontSize: 22)),
          ),
        ],
      ),
      body: reminders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(
          child: Text('Reminders load nahi hue. App restart karo.'),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Koi deadline nahi abhi. Add one with the + button 👇',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final now = DateTime.now();
          final sorted = sortForList(list, now);
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: sorted.length,
            itemBuilder: (context, i) =>
                _ReminderTile(reminder: sorted[i], status: statusOf(sorted[i], now)),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add reminder'),
      ),
    );
  }
}

void _openForm(BuildContext context, [Reminder? r]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => ReminderFormScreen(reminder: r)));

class _ReminderTile extends ConsumerWidget {
  const _ReminderTile({required this.reminder, required this.status});
  final Reminder reminder;
  final ReminderStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = reminder;
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      ReminderStatus.overdue => ('Overdue', scheme.error),
      ReminderStatus.dueSoon => ('Due soon', scheme.tertiary),
      ReminderStatus.done => ('Done', null),
      ReminderStatus.upcoming => (null, null),
    };
    final notes = ref.read(remindersProvider.notifier);
    return ListTile(
      leading: Checkbox(
        value: r.done,
        semanticLabel: r.done ? 'Mark ${r.title} not done' : 'Mark ${r.title} done',
        onChanged: (v) => notes.setDone(r, v ?? false),
      ),
      title: Text(
        r.title,
        style: r.done ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
      ),
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '${Reminder.kindLabels[r.kind] ?? r.kind} · ${formatDue(r.dueAt)}'),
            if (label != null)
              TextSpan(
                text: ' · $label',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
          ],
        ),
      ),
      onTap: () => _openForm(context, r),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        tooltip: 'Delete ${r.title}',
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: const Text('Delete reminder?'),
              content: Text(r.title),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
              ],
            ),
          );
          if (ok == true) await notes.delete(r);
        },
      ),
    );
  }
}
