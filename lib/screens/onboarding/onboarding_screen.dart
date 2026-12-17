import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../models/presets.dart';
import '../../providers/categories_provider.dart';
import '../../providers/reminders_provider.dart' show databaseProvider;

/// First launch (AGENTS.md 7.1): allowance + optional nickname, then tap
/// preset chips. About 30 seconds. Plain Material; Codex owns the styling.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingState();
}

class _OnboardingState extends ConsumerState<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _allowance = TextEditingController();
  final _nickname = TextEditingController();
  bool _step2 = false;
  bool _busy = false;

  @override
  void dispose() {
    _allowance.dispose();
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Save nahi hua. Try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (!_form.currentState!.validate()) return;
    await _run(() async {
      await ref.read(allowanceProvider.notifier).set(int.parse(_allowance.text.trim()));
      final nick = _nickname.text.trim();
      if (nick.isNotEmpty) {
        await ref.read(databaseProvider).setNickname(nick);
        ref.invalidate(nicknameProvider);
      }
      if (mounted) setState(() => _step2 = true);
    });
  }

  Future<void> _done() => _run(() async {
    await ref.read(databaseProvider).setOnboarded();
    ref.invalidate(onboardedProvider);
  });

  Future<void> _pick(Preset p) async {
    final cost = await _askCost(context, p);
    if (cost == null) return;
    await _run(() => ref.read(categoriesProvider.notifier).save(
      Category(name: p.name, monthlyCost: cost, emoji: p.emoji, createdAt: DateTime.now()),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('JebKharch')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: _step2 ? _chips(text) : _allowanceStep(text),
        ),
      ),
    );
  }

  List<Widget> _allowanceStep(TextTheme text) => [
    Text('Assalam o alaikum 👋', style: text.headlineSmall),
    const SizedBox(height: 8),
    const Text('Har mahine kitna jeb kharch milta hai?'),
    const SizedBox(height: 16),
    Form(
      key: _form,
      child: Column(
        children: [
          TextFormField(
            controller: _allowance,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Monthly allowance',
              hintText: '25000',
              prefixText: 'Rs ',
            ),
            validator: validateAllowance,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nickname,
            maxLength: 20,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nickname (optional)'),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _busy ? null : _next,
      child: const Text('Next'),
    ),
  ];

  List<Widget> _chips(TextTheme text) {
    final added = {
      for (final c in ref.watch(categoriesProvider).value ?? <Category>[]) c.name,
    };
    return [
      Text('Monthly kharcha kya hai?', style: text.headlineSmall),
      const SizedBox(height: 8),
      const Text('Tap karo jo tum use karte ho. Amount edit kar sakte ho.'),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final p in presets)
            FilterChip(
              avatar: Text(p.emoji),
              label: Text('${p.name} · ${formatRs(p.cost)}'),
              tooltip: added.contains(p.name) ? '${p.name} added' : 'Add ${p.name}',
              selected: added.contains(p.name),
              // Already added: edit or delete it later in the Kharcha tab.
              onSelected: _busy || added.contains(p.name) ? null : (_) => _pick(p),
            ),
        ],
      ),
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _busy ? null : _done,
        child: const Text('Done'),
      ),
      TextButton(
        onPressed: _busy ? null : () => setState(() => _step2 = false),
        child: const Text('Back'),
      ),
    ];
  }
}

/// Small dialog to tweak a preset's cost before saving it.
Future<int?> _askCost(BuildContext context, Preset p) async {
  final form = GlobalKey<FormState>();
  final ctrl = TextEditingController(text: '${p.cost}');
  final value = await showDialog<int>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('${p.emoji} ${p.name}: monthly cost'),
      content: Form(
        key: form,
        child: TextFormField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(prefixText: 'Rs '),
          validator: validateCost,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(c, int.parse(ctrl.text.trim()));
            }
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
  // No ctrl.dispose(): disposing right after pop races the dialog's close animation.
  return value;
}
