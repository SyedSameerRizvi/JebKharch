import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../bot/greetings.dart';
import '../../bot/snapshot.dart';
import '../../providers/account_provider.dart';
import '../../providers/bot_provider.dart';
import '../../providers/categories_provider.dart';
import '../../providers/reminders_provider.dart';
import '../account/account_screen.dart';
import '../categories/categories_screen.dart';
import '../privacy/privacy_screen.dart';
import 'budget_summary.dart';
import 'pocket_avatar.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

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
    ref.invalidate(snapshotProvider);
    chat.send(text);
    if (suggestion == null) _input.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(chatProvider);
    final waiting = ref.read(chatProvider.notifier).waiting;
    final snapshot = ref.watch(snapshotProvider);
    final name = ref.watch(displayNameProvider);
    final local =
        ref.watch(botServiceProvider).url.isEmpty ||
        ref.watch(botConsentProvider).value != true;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = messages.length + (waiting ? 1 : 0);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        toolbarHeight: 76,
        actions: const [AccountButton()],
        title: Row(
          children: [
            CustomPaint(
              size: const Size.square(40),
              painter: PocketAvatar(colors.primary, colors.onPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('JebKharch Bot', style: theme.textTheme.titleLarge),
                    Text(
                      local ? 'Offline mode' : 'AI with offline fallback',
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
      ),
      body: SafeArea(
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
                itemCount: count + 1,
                itemBuilder: (context, index) {
                  final i = count - index - 1;
                  if (i < 0) {
                    return snapshot.when(
                      loading: () => const LinearProgressIndicator(
                        semanticsLabel: 'Loading your budget',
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
                  return _Bubble(
                    key: ValueKey(i),
                    text: message.content,
                    mine: message.role == 'user',
                  );
                },
              ),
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
                        hintText: 'Ask JebKharch',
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
                    builder: (context, value, _) => IconButton.filled(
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.text,
    this.mine = false,
    this.busy = false,
  });
  final String text;
  final bool mine;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const round = Radius.circular(20);
    const tip = Radius.circular(5);
    return Semantics(
      liveRegion: !mine,
      label: mine ? 'You' : 'JebKharch',
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 170),
          builder: (_, value, child) => Opacity(opacity: value, child: child),
          child: Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * (mine ? .80 : .87),
            ),
            margin: const EdgeInsets.symmetric(vertical: 5),
            padding: mine
                ? const EdgeInsets.symmetric(horizontal: 16, vertical: 13)
                : const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: mine ? colors.secondaryContainer : Colors.transparent,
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
                  const SizedBox.square(
                    dimension: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                Text(
                  text,
                  style: Theme.of(context).textTheme.bodyLarge
                      ?.copyWith(color: colors.onSurface, height: 1.4),
                ),
              ],
            ),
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
        BudgetSummary(snapshot: s),

        _Bubble(text: greeting(s, nickname: name)),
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
            if (s.upcoming.isNotEmpty) 'Next deadline kab hai?',
          ])
            Padding(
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
          Text(
            local ? 'This chat stays on your phone.' : 'The AI receives your recent messages, budget and deadline types and times. Keep personal details out of chat.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
