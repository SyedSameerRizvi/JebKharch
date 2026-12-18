import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/category.dart';
import '../../models/presets.dart';
import '../../providers/account_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/bot_provider.dart' show snapshotProvider;
import '../../providers/reminders_provider.dart' show databaseProvider;
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';

/// First launch (AGENTS.md 7.1): allowance + optional nickname, then tap
/// preset chips. About 30 seconds.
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
      await ref
          .read(allowanceProvider.notifier)
          .set(int.parse(_allowance.text.trim()));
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
    // First backup of a new account. Don't make the user wait for it.
    unawaited(ref.read(accountProvider.notifier).tryBackUp());
    ref.invalidate(onboardedProvider);
  });

  Future<void> _pick(Preset p) async {
    final cost = await _askCost(context, p);
    if (!mounted || cost == null) return;
    await _run(
      () => ref
          .read(categoriesProvider.notifier)
          .save(
            Category(
              name: p.name,
              monthlyCost: cost,
              emoji: p.emoji,
              createdAt: DateTime.now(),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final budget = ref.watch(snapshotProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jugaar'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: _step2 ? 1 : .5),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              semanticsLabel: 'Setup progress',
            ),
          ),
        ),
      ),
      body: SafeArea(
        // Its own key, so each step plays its entrance.
        child: TabReveal(
          key: ValueKey(_step2),
          tab: 0,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              for (final (i, part) in [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 120,
                    // Reacts to every cost that is added.
                    child: Pocket(
                      alive: true,
                      mood: _step2 && budget != null
                          ? pocketMood(budget)
                          : PocketMood.happy,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                ..._step2
                    ? _chips(text)
                    : _allowanceStep(
                        text,
                        nameFromEmail(ref.watch(accountProvider).value),
                      ),
              ].indexed)
                part is SizedBox ? part : Rise(i ~/ 2, child: part),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _allowanceStep(TextTheme text, String? emailName) => [
    Text('Assalam o alaikum 👋', style: text.headlineMedium),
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
            decoration: InputDecoration(
              labelText: 'Nickname (optional)',
              helperText: emailName == null
                  ? null
                  : 'Leave empty and we\'ll call you $emailName.',
              helperMaxLines: 3,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 16),
    FilledButton(onPressed: _busy ? null : _next, child: const Text('Next')),
    if (ref.watch(cloudProvider) != null &&
        ref.watch(accountProvider).value == null)
      TextButton(
        onPressed: _busy
            ? null
            : () => ref.read(skipLoginProvider.notifier).set(false),
        child: const Text('Already have an account? Log in'),
      ),
  ];

  List<Widget> _chips(TextTheme text) {
    final added = {
      for (final c in ref.watch(categoriesProvider).value ?? <Category>[])
        c.name: c.monthlyCost,
    };
    return [
      Text('Monthly kharcha kya hai?', style: text.headlineMedium),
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
              label: Text('${p.name} · ${formatRs(added[p.name] ?? p.cost)}'),
              tooltip: added.containsKey(p.name)
                  ? '${p.name} added'
                  : 'Add ${p.name}',
              selected: added.containsKey(p.name),
              // Already added: edit or delete it later in the Kharcha tab.
              onSelected: _busy || added.containsKey(p.name)
                  ? null
                  : (_) => _pick(p),
            ),
        ],
      ),
      const SizedBox(height: 24),
      FilledButton(onPressed: _busy ? null : _done, child: const Text('Done')),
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
  late int amount;
  final value = await showDialog<int>(
    context: context,
    builder: (c) => AlertDialog(
      scrollable: true,
      title: Text('${p.emoji} ${p.name}: monthly cost'),
      content: Form(
        key: form,
        child: TextFormField(
          initialValue: '${p.cost}',
          onSaved: (v) => amount = int.parse(v!.trim()),
          autofocus: true,
          keyboardType: TextInputType.number,

          decoration: const InputDecoration(prefixText: 'Rs '),
          validator: validateCost,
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
              Navigator.pop(c, amount);
            }
          },
          child: const Text('Add'),
        ),
      ],
    ),
  );
  return value;
}
