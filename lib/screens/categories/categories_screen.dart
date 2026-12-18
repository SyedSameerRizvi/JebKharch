import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../providers/categories_provider.dart';
import '../account/account_screen.dart';
import 'category_form_screen.dart';

/// Kharcha tab (AGENTS.md 7.1): monthly costs, total and % of allowance.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kharcha'),
        actions: const [AccountButton()],
      ),
      body: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => const Center(
          child: Text('Kharcha load nahi hua. App restart karo.'),
        ),
        data: (list) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            _Header(total: monthlyTotal(list)),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Abhi koi kharcha nahi. Add Netflix, Bykea, etc. with + 👇',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final c in list) _CategoryTile(category: c),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // both tabs stay mounted; default tags clash
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text('Add kharcha'),
      ),
    );
  }
}

void _openForm(BuildContext context, [Category? c]) => Navigator.of(context)
    .push(MaterialPageRoute(builder: (_) => CategoryFormScreen(category: c)));

class _Header extends ConsumerWidget {
  const _Header({required this.total});
  final int total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allowance = ref.watch(allowanceProvider).value ?? 0;
    final text = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monthly total', style: text.labelLarge),
            Text(
              formatRs(total),
              style: text.headlineMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            if (allowance > 0) ...[
              Text(
                '${percentOfAllowance(total, allowance)}% of ${formatRs(allowance)} allowance',
              ),
              if (total > allowance)
                Text(
                  '${formatRs(total - allowance)} over budget',
                  style: text.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                )
              else
                Text(
                  'Free: ${formatRs(allowance - total)} · '
                  '${formatRs(dailyLimit(allowance - total, DateTime.now()))}/day till month-end',
                ),
            ] else
              const Text('Allowance set nahi hai abhi.'),
            TextButton.icon(
              onPressed: () => _editAllowance(context, ref, allowance),
              icon: const Icon(Icons.edit),
              label: Text(allowance > 0 ? 'Edit allowance' : 'Set allowance'),
            ),
          ],
        ),
      ),
    );
  }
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

class _CategoryTile extends ConsumerWidget {
  const _CategoryTile({required this.category});
  final Category category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = category;
    return ListTile(
      leading: Text(c.emoji ?? '💸', style: const TextStyle(fontSize: 28)),
      title: Text(c.name),
      subtitle: Text('${formatRs(c.monthlyCost)} / month'),
      onTap: () => _openForm(context, c),
      trailing: IconButton(
        icon: const Icon(Icons.delete_outline),
        tooltip: 'Delete ${c.name}',
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (d) => AlertDialog(
              title: const Text('Delete kharcha?'),
              content: Text('${c.name} · ${formatRs(c.monthlyCost)}'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(d, true),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          if (ok != true || !context.mounted) return;
          try {
            await ref.read(categoriesProvider.notifier).delete(c);
          } catch (_) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Delete nahi hua. Try again.')),
            );
          }
        },
      ),
    );
  }
}
