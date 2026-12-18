import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../providers/account_provider.dart';
import '../../providers/bot_provider.dart';
import '../shell.dart' show tabProvider;

/// Exactly what an online bot message carries. Change it together with
/// BotSnapshot: the consent dialog and the policy both show it.
const botReceives =
    'your allowance, kharcha names and costs, the totals made from them, and '
    'your recent chat messages (never your reminders)';

const _policy = [
  (
    'The short version',
    'Your data lives on your phone. We don\'t sell it, show ads or track you. '
        'The app never reads your SMS, contacts or bank apps.',
  ),
  (
    'On your phone',
    'Your allowance, nickname, kharcha and reminders are saved in the app\'s '
        'private storage. Reminder notifications are made on the phone.',
  ),
  (
    'If you make an account',
    'An account is optional. We store your email, when you sign up and log '
        'in, and one backup of your data with the time it was made. The backup '
        'is locked with your password on your phone before it is uploaded, so '
        'we can\'t read it. If you forget the password, only your recovery '
        'code can open it, and we never see that code. Supabase stores this '
        'for us in Mumbai, India, and our emails go through Gmail.',
  ),
  (
    'When you ask the bot',
    'If you allow AI replies, each message sends $botReceives. It goes '
        'through our server on Cloudflare to OpenAI, the AI company that '
        'writes the reply. Our server does not save it. OpenAI says it keeps '
        'messages for up to 30 days to stop abuse, or longer if the law '
        'requires it. Your nickname, email and reminder titles are not '
        'added. Don\'t type anything in the chat that you want to keep secret.',
  ),
  (
    'Technical logs',
    'Supabase, Cloudflare and OpenAI may keep standard connection logs, such as '
        'your IP address.',
  ),
  (
    'Your choices',
    'Turn AI replies off below at any time and the bot answers on your phone. '
        'Logging out backs up your data and clears it from this phone. Delete '
        'your account and backup from the Account page. Clear everything on '
        'this phone with the button below.',
  ),
];

/// Privacy policy plus the controls it promises.
class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyState();
}

class _PrivacyState extends ConsumerState<PrivacyScreen> {
  bool _busy = false;

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: const Text('Clear this phone?'),
        content: const Text(
          'This permanently deletes your allowance, kharcha, reminders and '
          'chat from this phone, and logs you out. A cloud backup stays in '
          'your account until you delete the account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    ref.invalidate(tabProvider);
    setState(() => _busy = true);
    try {
      await ref.read(accountProvider.notifier).clearPhone();
      navigator.popUntil((r) => r.isFirst);
    } catch (e) {
      debugPrint('Clear failed: ${e.runtimeType}');
      messenger.showSnackBar(
        const SnackBar(content: Text('Clear nahi hua. Try again.')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            for (final (title, body) in _policy) ...[
              Semantics(
                header: true,
                child: Text(title, style: text.titleMedium),
              ),
              const SizedBox(height: 4),
              Text(body),
              const SizedBox(height: 20),
            ],
            if (ref.watch(botServiceProvider).url.isNotEmpty)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('AI replies'),
                subtitle: const Text('Off: the bot answers on your phone'),
                value: ref.watch(botConsentProvider).value ?? false,
                onChanged: (on) =>
                    ref.read(botConsentProvider.notifier).set(on),
              ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _busy ? null : _clear,
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              child: Text(_busy ? 'Ek second…' : 'Clear this phone'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asked before the first online message. Null when dismissed: ask again.
Future<bool?> askBotConsent(BuildContext context) => showDialog<bool>(
  context: context,
  builder: (c) => AlertDialog(
    scrollable: true,
    title: const Text('Use AI replies?'),
    content: const Text(
      'To answer you, the bot sends $botReceives to our server and to OpenAI, '
      'the company that makes ChatGPT. We don\'t save it, but OpenAI keeps '
      'it for up to 30 days to stop abuse.\n\nYou can say no and still get '
      'simple replies made on your phone. Change this any time in '
      'Account > Privacy.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(c, false),
        child: const Text('No, stay offline'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(c, true),
        child: const Text('Use AI'),
      ),
    ],
  ),
);
