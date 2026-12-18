import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../models/presets.dart';
import '../../providers/categories_provider.dart';

/// Add or edit one monthly cost. On add, preset chips prefill the fields.
class CategoryFormScreen extends ConsumerStatefulWidget {
  const CategoryFormScreen({super.key, this.category});
  final Category? category;

  @override
  ConsumerState<CategoryFormScreen> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<CategoryFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.category?.name);
  late final _cost = TextEditingController(
    text: widget.category == null ? '' : '${widget.category!.monthlyCost}',
  );
  late final _emoji = TextEditingController(text: widget.category?.emoji);
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _cost.dispose();
    _emoji.dispose();
    super.dispose();
  }

  void _pick(Preset p) => setState(() {
    _name.text = p.name;
    _emoji.text = p.emoji;
    _cost.text = '${p.cost}';
  });

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final emoji = _emoji.text.trim();
    final c = Category(
      id: widget.category?.id,
      name: _name.text.trim(),
      monthlyCost: int.parse(_cost.text.trim()),
      emoji: emoji.isEmpty ? null : emoji,
      createdAt: widget.category?.createdAt ?? DateTime.now(),
    );
    try {
      await ref.read(categoriesProvider.notifier).save(c);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save nahi hua. Try again.')),
      );
    }
  }

  Future<void> _delete() async {
    final c = widget.category!;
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
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await ref.read(categoriesProvider.notifier).delete(c);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delete nahi hua. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.category == null;
    return Scaffold(
      appBar: AppBar(title: Text(adding ? 'New kharcha' : 'Edit kharcha')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (adding) ...[
              const Text('Quick pick'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text('${p.emoji} ${p.name}'),
                      tooltip: 'Fill in ${p.name}, ${formatRs(p.cost)}',
                      onPressed: () => _pick(p),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'Netflix',
              ),
              maxLength: Category.maxName,
              textCapitalization: TextCapitalization.words,
              validator: validateCategoryName,
            ),
            TextFormField(
              controller: _cost,
              decoration: const InputDecoration(
                labelText: 'Monthly cost',
                prefixText: 'Rs ',
                hintText: '1100',
              ),
              keyboardType: TextInputType.number,
              validator: validateCost,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emoji,
              decoration: const InputDecoration(
                labelText: 'Emoji (optional)',
                hintText: '🎬',
              ),
              maxLength: 8,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            if (widget.category != null)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Delete kharcha'),
              ),
          ],
        ),
      ),
    );
  }
}
