import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../bot/greetings.dart';
import '../../bot/snapshot.dart';
import '../../providers/account_provider.dart';
import '../../providers/bot_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/reminders_provider.dart';
import '../home/check_screen.dart';
import '../account/account_screen.dart';
import '../categories/categories_screen.dart';
import '../privacy/privacy_screen.dart';
import '../shell.dart' show askProvider, botTab, tabProvider;
import '../../theme.dart';
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';
import '../../bot/fallback.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  ({int keep, int drop, String budget})? _comparison;

  @override
  void dispose() {
    _scroll.dispose();
    _input.dispose();
    super.dispose();
  }

  Future<void> _send([String? suggestion]) async {
    final chat = ref.read(chatProvider.notifier);
    final text = (suggestion ?? _input.text).trim();
    if (chat.waiting || text.isEmpty) return;
    if (ref.read(botServiceProvider).url.isNotEmpty &&
        await ref.read(botConsentProvider.future) == null) {
      if (!mounted) return;
      final yes = await askBotConsent(context);
      if (yes == null || !mounted) return;
      await ref.read(botConsentProvider.notifier).set(yes);
      if (!mounted || chat.waiting) return;
    }
    final snapshot = ref.read(snapshotProvider).value;
    final cost = snapshot == null ? null : comparisonCost(snapshot, text);
    setState(
      () => _comparison = cost == null || snapshot!.allowance == 0
          ? null
          : (
              keep: snapshot.dailyLimit,
              drop: snapshot.dailyIfDropped(cost),
              budget: jsonEncode(snapshot.toJson()),
            ),
    );
    ref.invalidate(snapshotProvider);
    chat.send(text);
    if (suggestion == null) _input.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        icon: Icon(
          Icons.delete_outline_rounded,
          color: Theme.of(context).colorScheme.error,
        ),
        title: const Text('Clear chat?'),
        content: const Text(
          'This permanently deletes the messages saved on this phone. Your Kharcha and reminders will stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(88, 48),
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await ref.read(chatProvider.notifier).clear();
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatProvider);
    ref.listen(askProvider, (_, question) {
      if (question == null) return;
      ref.read(askProvider.notifier).ask(null);
      _send(question);
    });
    final waiting = ref.read(chatProvider.notifier).waiting;
    final snapshot = ref.watch(snapshotProvider);
    if (_comparison != null &&
        snapshot.value != null &&
        _comparison!.budget != jsonEncode(snapshot.value!.toJson())) {
      _comparison = null;
    }
    final name = ref.watch(displayNameProvider);
    final local =
        ref.watch(botServiceProvider).url.isEmpty ||
        ref.watch(botConsentProvider).value != true;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pending = ref.watch(pendingActionProvider);
    final extra = pending == null ? 0 : 1;
    final count = messages.length + (waiting ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.colors.panel,
        titleSpacing: 16,
        toolbarHeight: 76,
        title: Row(
          children: [
            SizedBox(
              width: 64,
              child: Pocket(
                mood: snapshot.value == null
                    ? PocketMood.waiting
                    : pocketMood(snapshot.value!),
                waiting: waiting,
                alive: ref.watch(tabProvider) == botTab,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Jebby', style: theme.textTheme.titleLarge),
                    Text(
                      local ? 'Offline mode' : 'AI · Up to 10 recent messages',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Clear chat',
            onPressed: messages.isEmpty || waiting ? null : _confirmClear,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              foregroundColor: colors.onSurfaceVariant,
            ),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const AccountButton(),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Row(
              children: [
                Flexible(
                  // One line at any text size: the bar has a fixed height.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      (snapshot.value?.overBy ?? 0) > 0
                          ? 'Budget se upar'
                          : 'Aaj ka limit',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                if (snapshot.value case final s?)
                  Flexible(
                    child: CountingRupees(
                      s.overBy > 0 ? s.overBy : s.dailyLimit,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        color: s.overBy > 0 ? colors.error : colors.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: TabReveal(
        tab: botTab,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scroll,
                  reverse: messages.isNotEmpty,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  itemCount: count + 1 + extra,
                  itemBuilder: (context, index) {
                    // Reversed list: index 0 is the newest end.
                    if (pending != null && index == 0) {
                      final chat = ref.read(chatProvider.notifier);
                      return _Arrive(
                        child: _ConfirmCard(
                          summary: pending.summary,
                          onConfirm: waiting
                              ? null
                              : () {
                                  HapticFeedback.lightImpact();
                                  chat.confirm();
                                },
                          onCancel: waiting ? null : chat.cancel,
                        ),
                      );
                    }
                    final i = count - (index - extra) - 1;
                    if (i < 0) {
                      return snapshot.when(
                        loading: () => Semantics(
                          label: 'Loading your budget',
                          child: const WaitingDots(),
                        ),
                        error: (_, _) => TextButton.icon(
                          onPressed: () {
                            ref.invalidate(allowanceProvider);
                            ref.invalidate(categoriesProvider);
                            ref.invalidate(remindersProvider);
                          },
                          icon: const Icon(Icons.refresh),
                          label: const Text('Couldn’t load budget. Retry'),
                        ),
                        data: (s) => _Intro(
                          s: s,
                          name: name,
                          showPrompts: messages.isEmpty,
                          local: local,
                          onPrompt: _send,
                        ),
                      );
                    }
                    if (i == messages.length) {
                      return const _Bubble(text: 'Thinking…', busy: true);
                    }
                    final message = messages[i];
                    final startsDay =
                        i == 0 ||
                        !DateUtils.isSameDay(
                          messages[i - 1].createdAt,
                          message.createdAt,
                        );
                    return Column(
                      key: ValueKey(i),
                      children: [
                        if (startsDay) _DayDivider(date: message.createdAt),
                        _Bubble(
                          text: message.content,
                          mine: message.role == 'user',
                          arrive: i == messages.length - 1,
                          fresh:
                              DateTime.now().difference(message.createdAt) <
                              const Duration(seconds: 3),
                        ),
                        if (_comparison != null &&
                            !waiting &&
                            i == messages.length - 1 &&
                            message.role == 'assistant' &&
                            !message.local)
                          _Arrive(
                            child: _Comparison(
                              keep: _comparison!.keep,
                              drop: _comparison!.drop,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              if (messages.isNotEmpty && pending == null)
                _QuickAsks(
                  input: _input,
                  waiting: waiting,
                  s: snapshot.value,
                  last: messages
                      .where((m) => m.role == 'user')
                      .lastOrNull
                      ?.content,
                  onAsk: _send,
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _input,
                        maxLength: 500,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'Ask Jebby',
                          counterText: '',
                          filled: true,
                          fillColor: colors.surfaceContainerLow,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(26),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder(
                      valueListenable: _input,
                      builder: (context, value, _) => AnimatedScale(
                        scale: waiting || value.text.trim().isEmpty ? .86 : 1,
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        child: IconButton.filled(
                          tooltip: 'Send',
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                          onPressed: waiting || value.text.trim().isEmpty
                              ? null
                              : () => _send(),
                          icon: const Icon(Icons.arrow_upward_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final label = DateUtils.isSameDay(date, now)
        ? 'Aaj'
        : DateUtils.isSameDay(date, yesterday)
        ? 'Kal'
        : '${date.day} ${months[date.month - 1]}${date.year == now.year ? "" : " ${date.year}"}';
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Flexible(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    this.mine = false,
    this.busy = false,
    this.arrive = true,
    this.fresh = false,
  });
  final String text;
  final bool mine;
  final bool busy;

  /// The newest message fades and rises in. Old ones just scroll by.
  final bool arrive;

  /// Just came in: the words appear one after another.
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const round = Radius.circular(20);
    const tip = Radius.circular(5);
    return Semantics(
      liveRegion: !mine,
      label: mine ? 'You' : 'Jebby',
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: _Arrive(
          on: arrive,
          side: mine ? 1 : -1,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * (mine ? .80 : .87),
            ),
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: mine ? colors.primary : context.colors.panel,
              borderRadius: BorderRadius.only(
                topLeft: round,
                topRight: round,
                bottomLeft: mine ? round : tip,
                bottomRight: mine ? tip : round,
              ),
            ),
            child: Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (busy)
                  Semantics(label: text, child: const WaitingDots())
                else
                  _Words(
                    text,
                    play: fresh && arrive && !mine,
                    style: Theme.of(context).textTheme.bodyLarge!.copyWith(
                      color: mine ? colors.onPrimary : colors.onSurface,
                      fontSize: 17,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// New things in the chat pop up from their own side: 1 right, -1 left.
class _Arrive extends StatelessWidget {
  const _Arrive({required this.child, this.on = true, this.side = 0});
  final Widget child;
  final bool on;
  final int side;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: on ? 0 : 1, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 380),
    builder: (_, t, child) {
      final pop = Curves.easeOutBack.transform(t);
      return Opacity(
        opacity: Curves.easeOut.transform(t),
        child: Transform.translate(
          offset: Offset(0, 22 * (1 - pop)),
          child: Transform.scale(
            scale: .82 + .18 * pop,
            alignment: Alignment(side.toDouble(), 1),
            child: child,
          ),
        ),
      );
    },
    child: child,
  );
}

/// Text that appears word by word. It takes its full size at once, so nothing
/// jumps, and screen readers get the whole text.
class _Words extends StatelessWidget {
  const _Words(this.text, {required this.play, required this.style});
  final String text;
  final bool play;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final words = RegExp(r'\S+\s*').allMatches(text).toList();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: play ? 0 : 1, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: (words.length * 38).clamp(200, 1600)),
      builder: (_, t, _) {
        if (t == 1) return Text(text, style: style);
        final shown = t * words.length;
        return Text.rich(
          TextSpan(
            style: style,
            children: [
              for (final (i, w) in words.indexed)
                TextSpan(
                  text: w[0],
                  style: TextStyle(
                    color: style.color!.withValues(
                      alpha: (shown - i).clamp(0, 1),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Proposal from an add-expense request: nothing is saved until Confirm.
class _ConfirmCard extends StatelessWidget {
  const _ConfirmCard({
    required this.summary,
    required this.onConfirm,
    required this.onCancel,
  });
  final String summary;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = Size(104, 48);
    return Card(
      color: context.colors.note,
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Monthly kharcha',
              style: theme.textTheme.labelLarge?.copyWith(
                color: context.colors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              summary,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: context.colors.ink,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: size,
                    foregroundColor: context.colors.ink,
                  ),
                  onPressed: onCancel,
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: size,
                    backgroundColor: context.colors.pocket,
                    foregroundColor: context.colors.onPocket,
                  ),
                  onPressed: onConfirm,
                  child: const Text('Confirm'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Questions to tap, above the text field. Away while typing or waiting.
class _QuickAsks extends StatelessWidget {
  const _QuickAsks({
    required this.input,
    required this.waiting,
    required this.s,
    required this.last,
    required this.onAsk,
  });
  final TextEditingController input;
  final bool waiting;
  final BotSnapshot? s;

  /// Just asked, so not offered again.
  final String? last;
  final ValueChanged<String> onAsk;
  @override
  Widget build(BuildContext context) {
    final money = (s?.allowance ?? 0) > 0;
    return ValueListenableBuilder(
      valueListenable: input,
      builder: (context, value, _) => AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: waiting || value.text.isNotEmpty
            ? const SizedBox(width: double.infinity)
            : SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    if (money)
                      _Arrive(
                        child: ActionChip(
                          avatar: const Icon(Icons.shopping_bag_outlined),
                          label: const Text('Le lun?'),
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const CheckScreen(),
                            ),
                          ),
                        ),
                      ),
                    for (final q in [
                      if (money && s!.categories.isNotEmpty) 'Kya cut karun?',
                      if (money) 'Aaj ka kitna bachta hai?',
                      if (money) 'Mera budget theek hai?',
                      'Kuch mazay ka sunao',
                    ])
                      if (q != last)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: _Arrive(
                            child: ActionChip(
                              label: Text(q),
                              onPressed: () => onAsk(q),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({
    required this.s,
    required this.name,
    required this.showPrompts,
    required this.local,
    required this.onPrompt,
  });
  final BotSnapshot s;
  final String? name;
  final bool showPrompts;
  final bool local;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Rise(
          0,
          child: _Bubble(text: greeting(s, nickname: name), arrive: false),
        ),
        if (showPrompts) ...[
          const SizedBox(height: 24),
          if (s.allowance == 0 || s.categories.isEmpty)
            TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CategoriesScreen()),
              ),
              icon: const Icon(Icons.account_balance_wallet_outlined),
              label: Text(
                s.allowance == 0
                    ? 'Set allowance in Kharcha'
                    : 'Add costs in Kharcha',
              ),
            ),
          for (final prompt in [
            if (s.allowance > 0) 'Daily limit kya hai?',
            if (s.categories.isNotEmpty)
              '${s.categories.first.name} rakhun ya chor dun?',
          ])
            Rise(
              2,
              child: Pressable(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: TextButton(
                    onPressed: () => onPrompt(prompt),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: const RoundedRectangleBorder(),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(prompt)),
                        const SizedBox(width: 12),
                        const Icon(Icons.north_east, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Text(
            local ? 'This chat stays on your phone.' : 'Chat is saved on this phone. The AI gets up to 10 recent messages and your budget. Reminders stay private.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class _Comparison extends StatelessWidget {
  const _Comparison({required this.keep, required this.drop});
  final int keep, drop;
  @override
  Widget build(BuildContext context) {
    Widget tile(String label, int amount, bool note) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: note ? context.colors.note : context.colors.panel,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: note ? context.colors.ink : context.colors.muted,
            ),
          ),
          CountingRupees(
            amount,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: note ? context.colors.ink : context.colors.text,
            ),
          ),
          Text(
            'per day',
            style: TextStyle(
              color: note ? context.colors.ink : context.colors.muted,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: LayoutBuilder(
        builder: (context, c) => MediaQuery.textScalerOf(context).scale(16) > 24
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  tile('Rakho', keep, false),
                  const SizedBox(height: 10),
                  tile('Chor do', drop, true),
                ],
              )
            : Row(
                children: [
                  Expanded(child: tile('Rakho', keep, false)),
                  const SizedBox(width: 10),
                  Expanded(child: tile('Chor do', drop, true)),
                ],
              ),
      ),
    );
  }
}
