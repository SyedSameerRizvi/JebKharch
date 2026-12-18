import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../models/presets.dart';
import '../../providers/bot_provider.dart';
import '../../providers/categories_provider.dart';
import '../../widgets/cost_slip.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/motion.dart';

/// Add or edit one cost, monthly or one-time. On add, preset chips prefill the fields.
class CategoryFormScreen extends ConsumerStatefulWidget {
  const CategoryFormScreen({
    super.key,
    this.category,
    this.index,
    this.once = false,
  });
  final Category? category;

  /// Place in the Kharcha list, for the same paper colour.
  final int? index;

  /// Start a new cost as one-time.
  final bool once;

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
  late bool _once = widget.category?.once ?? widget.once;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _cost.dispose();
    _emoji.dispose();
    super.dispose();
  }

  void _pick(Preset p) => setState(() {
    HapticFeedback.selectionClick();
    _name.text = p.name;
    _emoji.text = p.emoji;
    _cost.text = '${p.cost}';
  });

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final emoji = _emoji.text.trim();
    final old = widget.category;
    final c = Category(
      id: old?.id,
      name: _name.text.trim(),
      monthlyCost: int.parse(_cost.text.trim()),
      emoji: emoji.isEmpty ? null : emoji,
      once: _once,
      // A one-time cost counts in its own month, so an old monthly cost that
      // becomes one-time is spent now.
      createdAt: old == null || (_once && !old.once)
          ? DateTime.now()
          : old.createdAt,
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
      body: PageReveal(
        child: Form(
          key: _form,
          // Not a ListView: it drops off-screen fields, and validate() skips them.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListenableBuilder(
                  listenable: Listenable.merge([_name, _cost, _emoji]),
                  builder: (_, _) => _preview(),
                ),
                const SizedBox(height: 20),
                Rise(
                  0,
                  child: LabeledField(
                    'Kab lagta hai?',
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final (once, label) in const [
                          (false, 'Har mahine'),
                          (true, 'Sirf ek dafa'),
                        ])
                          ChoiceChip(
                            label: Text(label),
                            selected: _once == once,
                            onSelected: (_) {
                              HapticFeedback.selectionClick();
                              setState(() => _once = once);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                if (adding)
                  Rise(
                    0,
                    child: LabeledField(
                      'Quick pick',
                      child: Wrap(
                        spacing: 8,
                        children: [
                          for (final (i, p)
                              in (_once ? oncePresets : presets).indexed)
                            Rise(
                              i ~/ 2,
                              child: ActionChip(
                                label: Text('${p.emoji} ${p.name}'),
                                tooltip:
                                    'Fill in ${p.name}, ${formatRs(p.cost)}',
                                onPressed: () => _pick(p),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                Rise(
                  2,
                  child: LabeledField(
                    'Name',
                    child: TextFormField(
                      controller: _name,
                      decoration: InputDecoration(
                        hintText: _once ? 'Movie ticket' : 'Netflix',
                      ),
                      maxLength: Category.maxName,
                      buildCounter: nearLimitCounter,
                      textCapitalization: TextCapitalization.words,
                      validator: validateCategoryName,
                    ),
                  ),
                ),
                Rise(
                  3,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 5,
                        child: LabeledField(
                          _once ? 'Kitne lage?' : 'Monthly cost',
                          child: TextFormField(
                            controller: _cost,
                            decoration: const InputDecoration(
                              prefixText: 'Rs ',
                              hintText: '1100',
                              errorMaxLines: 3,
                            ),
                            keyboardType: TextInputType.number,
                            validator: validateCost,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: LabeledField(
                          'Emoji',
                          child: TextFormField(
                            controller: _emoji,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                              hintText: '🎬',
                              counterText: '',
                            ),
                            maxLength: 8,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Rise(
                  4,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save'),
                  ),
                ),
                if (widget.category != null)
                  Rise(
                    4,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _saving ? null : _delete,
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete kharcha'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The slip as it will look in Kharcha, with what it does to the limit.
  Widget _preview() {
    final old = widget.category;
    final now = ref.watch(snapshotProvider).value;
    final typed = int.tryParse(_cost.text.trim()) ?? 0;
    final cost = typed.clamp(0, Category.maxCost);
    final after = now == null || now.allowance == 0
        ? null
        : now.tryOut(price: cost, dropped: {if (old != null) old.id});
    final name = _name.text.trim();
    final emoji = _emoji.text.trim();
    return CostSlip(
      heroTag: old?.id,
      name: name.isEmpty ? 'Naya kharcha' : name,
      cost: cost,
      emoji: emoji.isEmpty ? null : emoji,
      index: widget.index ?? now?.categories.length ?? 0,
      line: after == null
          ? null
          : after.overBy > 0
          ? 'Budget ${formatRs(after.overBy)} se over'
          : after.dailyLimit == now!.dailyLimit
          ? 'Roz ka limit ${formatRs(now.dailyLimit)}'
          : 'Roz ${formatRs(now.dailyLimit)} → ${formatRs(after.dailyLimit)}',
      lineAlert: (after?.overBy ?? 0) > 0,
    );
  }
}
