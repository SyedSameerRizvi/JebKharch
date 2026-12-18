import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/reminder.dart' show formatDue;
import '../../providers/account_provider.dart';
import '../../providers/categories_provider.dart' show nicknameProvider;
import '../../providers/reminders_provider.dart' show databaseProvider;
import '../privacy/privacy_screen.dart';
import '../shell.dart' show tabProvider;
import '../../widgets/motion.dart';
import 'auth_form.dart';
import 'recovery_code_screen.dart';

void openAccount(BuildContext context, {bool logIn = false}) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => AccountScreen(logIn: logIn)));

/// Optional account (AGENTS.md 7.4): login forms, or backup controls once in.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key, this.logIn = false});

  /// Start on "Log in" instead of "Sign up".
  final bool logIn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = ref.watch(newRecoveryCodeProvider);
    if (code != null) return RecoveryCodeScreen(code: code);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Account'),
        actions: const [_PrivacyButton()],
      ),
      body: SafeArea(
        child: ref
            .watch(accountProvider)
            .when(
              skipLoadingOnReload: true,
              loading: () => const PocketLoader(),
              error: (e, _) => Center(child: Text(accountError(e))),
              data: (email) => email == null
                  ? AuthForm(logIn: logIn)
                  : _Backup(email: email),
            ),
      ),
    );
  }
}

class _PrivacyButton extends StatelessWidget {
  const _PrivacyButton();

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PrivacyScreen())),
    child: const Text('Privacy'),
  );
}

/// First screen on a fresh or cleared phone.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Jugaar'),
      actions: const [_PrivacyButton()],
    ),
    body: const SafeArea(child: AuthForm(logIn: true)),
    bottomNavigationBar: SafeArea(
      child: TextButton(
        onPressed: () => ref.read(skipLoginProvider.notifier).set(true),
        child: const Text('Continue without an account'),
      ),
    ),
  );
}

class _Backup extends ConsumerStatefulWidget {
  const _Backup({required this.email});
  final String email;

  @override
  ConsumerState<_Backup> createState() => _BackupState();
}

class _BackupState extends ConsumerState<_Backup> {
  bool _busy = false;

  AccountNotifier get _account => ref.read(accountProvider.notifier);

  Future<void> _run(Future<void> Function() job, String? done) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    String? message;
    try {
      await job();
      message = done;
    } on UnseenBackup {
      rethrow;
    } catch (e) {
      message = accountError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (message == null) return;
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _backUp() async {
    const done = 'Backup ho gaya ✅';
    try {
      await _run(_account.backUp, done);
    } on UnseenBackup catch (e) {
      if (!mounted) return;
      final yes = await _confirm(
        'Replace the saved backup?',
        'Your account already has a backup from '
            '${formatDue(e.time.toLocal())}. Backing up now replaces it with '
            'what is on this phone.',
        'Replace',
      );
      if (yes) await _run(() => _account.backUp(replace: true), done);
    }
  }

  Future<void> _editNickname() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NicknameDialog(ref.read(nicknameProvider).value ?? ''),
    );
    if (name == null || !mounted) return;
    var saved = false;
    await _run(() async => saved = await _account.setNickname(name), null);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? 'Nickname saved ✅'
              : 'Saved on this phone. Tap "Back up now" to save it to your '
                    'account.',
        ),
      ),
    );
  }

  Future<void> _newCode() async {
    final yes = await _confirm(
      'Make a new recovery code?',
      'It opens your backup if you forget your password. An older code stops '
          'working. This also backs up your data now.',
      'Make code',
    );
    if (!yes || !mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    try {
      await _run(_account.replaceRecoveryCode, null);
    } on UnseenBackup catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(accountError(e))));
    }
  }

  Future<void> _restore() async {
    final yes = await _confirm(
      'Restore backup?',
      'This replaces the allowance, kharcha and reminders on this phone with '
          'your backup.',
      'Restore',
    );
    if (yes) await _run(_account.restore, 'Sab wapas aa gaya ✅');
  }

  Future<void> _logOut() async {
    final yes = await _confirm(
      'Log out?',
      'We back up your data, then clear it from this phone. Log in again to '
          'get it back.\n\nMake sure you know your password. Without it '
          'or your recovery code, nobody can open your backup, not even us.',
      'Log out',
    );
    if (!yes || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    ref.invalidate(tabProvider); // the next user starts on Home
    setState(() => _busy = true);
    try {
      try {
        await _account.logOut();
      } catch (e) {
        debugPrint('Log out backup failed: ${e.runtimeType}');
        if (!mounted) return;
        final discard = await _confirm(
          'Latest changes are not backed up',
          e is UnseenBackup
              ? 'Your account has a different backup from '
                    '${formatDue(e.time.toLocal())}. To keep what is on this '
                    'phone, cancel and tap "Back up now" first.'
              : 'We couldn\'t back up, maybe because of the internet. If you '
                    'log out now, changes since your last backup are lost.',
          'Log out anyway',
        );
        if (!discard || !mounted) return;
        await _account.logOut(discard: true);
      }
      navigator.popUntil((r) => r.isFirst);
      messenger.showSnackBar(const SnackBar(content: Text('Logged out')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(accountError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final yes = await _confirm(
      'Delete account?',
      'This permanently deletes your login and your cloud backup. Data on this '
          'phone stays.',
      'Delete',
    );
    if (yes) await _run(_account.deleteAccount, 'Account deleted');
  }

  @override
  Widget build(BuildContext context) {
    final backup = ref.watch(backupTimeProvider);
    final time = backup.value;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(widget.email, style: Theme.of(context).textTheme.titleMedium),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Nickname'),
          subtitle: Text(ref.watch(displayNameProvider) ?? 'Not set'),
          trailing: const Icon(Icons.edit_outlined),
          enabled: !_busy,
          onTap: _editNickname,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Recovery code'),
          subtitle: const Text('Opens your backup if you forget your password'),
          trailing: const Icon(Icons.key_outlined),
          enabled: !_busy,
          onTap: _newCode,
        ),
        const SizedBox(height: 8),
        Text(
          backup.when(
            loading: () => 'Checking backup…',
            error: (_, _) => 'Backup check nahi hua. Internet check karo.',
            data: (t) => t == null
                ? 'Not backed up yet'
                : 'Last backup: ${formatDue(t.toLocal())}',
          ),
        ),
        const SizedBox(height: 4),
        const Text('Locked with your password. Even we can\'t read it. 🔒'),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _busy ? null : _backUp,
          child: Text(_busy ? 'Ek second…' : 'Back up now'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy || time == null ? null : _restore,
          child: const Text('Restore backup'),
        ),
        const SizedBox(height: 24),
        TextButton(
          onPressed: _busy ? null : _logOut,
          child: const Text('Log out'),
        ),
        TextButton(
          onPressed: _busy ? null : _delete,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}

class _NicknameDialog extends StatefulWidget {
  const _NicknameDialog(this.current);
  final String current;

  @override
  State<_NicknameDialog> createState() => _NicknameDialogState();
}

class _NicknameDialogState extends State<_NicknameDialog> {
  late final _name = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Nickname'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 20,
      textCapitalization: TextCapitalization.words,
      decoration: const InputDecoration(
        helperText: 'Leave empty to use the name in your email.',
        helperMaxLines: 3,
      ),
      onSubmitted: (v) => Navigator.pop(context, v),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('Save'),
      ),
    ],
  );
}

/// App bar button on every tab. Hidden when accounts are not set up.
class AccountButton extends ConsumerWidget {
  const AccountButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(cloudProvider) == null
      ? const SizedBox.shrink()
      : IconButton(
          tooltip: 'Account',
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: () => openAccount(context),
        );
}

/// Home invite to sign up. Gone once logged in or dismissed.
class BackupCard extends ConsumerWidget {
  const BackupCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(cloudProvider) == null) return const SizedBox.shrink();
    final account = ref.watch(accountProvider);
    final hidden = ref.watch(backupCardHiddenProvider).value ?? true;
    if (hidden || !account.hasValue || account.value != null) {
      return const SizedBox.shrink();
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Wanna save all this?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Sign up and back up your data. It\'s locked with your password, '
              'so even we can\'t read it.',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton(
                  onPressed: () => openAccount(context),
                  child: const Text('Sign up'),
                ),
                TextButton(
                  onPressed: () async {
                    await ref
                        .read(databaseProvider)
                        .setSetting('backup_card_hidden', '1');
                    ref.invalidate(backupCardHiddenProvider);
                  },
                  child: const Text('Not now'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
