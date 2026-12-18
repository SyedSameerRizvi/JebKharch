import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../../models/password.dart';
import '../../providers/account_provider.dart';
import '../../services/vault.dart' show looksLikeRecoveryCode;
import '../../widgets/motion.dart';
import '../../widgets/pocket.dart';

enum _Step { signUp, logIn, verify, forgot, reset }

String? validateEmail(String? v) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '')
    ? null
    : 'Sahi email likho';

String? validateCode(String? v) =>
    RegExp(r'^\d{6,10}$').hasMatch(v?.trim() ?? '')
    ? null
    : 'Email mein aya hua code likho';

/// Sign up, log in, verify email and reset password, as steps of one form.
class AuthForm extends ConsumerStatefulWidget {
  const AuthForm({super.key, this.logIn = false, this.pocketFrame});
  final bool logIn;

  /// Put around the pocket, for an entrance of its own.
  final Widget Function(Widget pocket)? pocketFrame;

  @override
  ConsumerState<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends ConsumerState<AuthForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final _passwordFocus = FocusNode()..addListener(() => setState(() {}));
  final _code = TextEditingController();
  final _recovery = TextEditingController();
  late _Step _step = widget.logIn ? _Step.logIn : _Step.signUp;
  bool _busy = false;
  bool _show = false;

  @override
  void dispose() {
    _passwordFocus.dispose();
    _email.dispose();
    _password.dispose();
    _code.dispose();
    _recovery.dispose();
    super.dispose();
  }

  void _go(_Step step) {
    _code.clear();
    _recovery.clear();
    // A new password is typed for a reset, not the forgotten one.
    if (step == _Step.forgot || step == _Step.reset) _password.clear();
    setState(() => _step = step);
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) _say(accountError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final account = ref.read(accountProvider.notifier);
    final email = _email.text;
    final password = _password.text;
    await _run(() async {
      switch (_step) {
        case _Step.signUp:
          await account.signUp(email, password);
          if (mounted) _go(_Step.verify);
        case _Step.logIn:
          try {
            await account.logIn(email, password);
          } on AuthException catch (e) {
            if (e.code != 'email_not_confirmed') rethrow;
            if (mounted) _go(_Step.verify);
            await account.resendSignUpCode(email);
          }
        case _Step.forgot:
          await account.sendResetCode(email);
          if (mounted) _go(_Step.reset);
        case _Step.verify || _Step.reset:
          await account.confirmCode(
            email,
            password,
            _code.text,
            reset: _step == _Step.reset,
            recovery: _recovery.text,
          );
      }
    });
  }

  Future<void> _resend() => _run(() async {
    final account = ref.read(accountProvider.notifier);
    _step == _Step.reset
        ? await account.sendResetCode(_email.text)
        : await account.resendSignUpCode(_email.text);
    if (mounted) _say('Naya code bhej diya 📩');
  });

  /// Typing a hidden password: the pocket doesn't look.
  bool get _hiding => _passwordFocus.hasFocus && !_show;

  @override
  Widget build(BuildContext context) {
    final (title, info, action) = switch (_step) {
      _Step.signUp => (
        'Save your data',
        'Your data is locked with this password before it leaves your phone, '
            'so even we can\'t read it. You\'ll get a recovery code in case '
            'you forget the password.',
        'Sign up',
      ),
      _Step.logIn => (
        'Welcome back 👋',
        'Log in to back up or restore your data.',
        'Log in',
      ),
      _Step.verify => (
        'Check your email 📩',
        'Enter the code we sent to ${_email.text.trim()}. Spam folder bhi '
            'dekh lo.',
        'Verify',
      ),
      _Step.forgot => (
        'Reset password',
        'We\'ll email you a code. Have your recovery code ready: without it, '
            'your old backup can\'t be opened.',
        'Send code',
      ),
      _Step.reset => (
        'Choose a new password',
        'If ${_email.text.trim()} has an account, a code is on its way. '
            'Enter it here with your new password.',
        'Save password',
      ),
    };
    final asksEmail = _step.index < _Step.verify.index || _step == _Step.forgot;
    final asksCode = _step == _Step.verify || _step == _Step.reset;
    final asksPassword =
        _step == _Step.signUp || _step == _Step.logIn || _step == _Step.reset;

    Widget link(String text, VoidCallback onTap) => Rise(
      5,
      child: TextButton(onPressed: _busy ? null : onTap, child: Text(text)),
    );

    final pocket = Pocket(alive: true, shy: _hiding);
    final still = MediaQuery.disableAnimationsOf(context);
    return Form(
      key: _form,
      child: AutofillGroup(
        // Not a ListView: it drops off-screen fields, and validate() skips them.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: SizedBox(
                  width: 128,
                  child: widget.pocketFrame?.call(pocket) ?? pocket,
                ),
              ),
              const SizedBox(height: 18),
              // The steps grow into each other instead of jumping.
              AnimatedSize(
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                clipBehavior: Clip.none,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Rise(
                      1,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_step),
                        tween: Tween(begin: still ? 1 : 0, end: 1),
                        duration: const Duration(milliseconds: 350),
                        builder: (_, v, child) =>
                            Opacity(opacity: v, child: child),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(info),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (asksEmail) ...[
                      Rise(
                        2,
                        key: const ValueKey('email'),
                        child: TextFormField(
                          controller: _email,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: validateEmail,
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (asksCode) ...[
                      TextFormField(
                        key: const ValueKey('code'),
                        controller: _code,
                        enabled: !_busy,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: const InputDecoration(labelText: 'Code'),
                        validator: validateCode,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_step == _Step.reset) ...[
                      TextFormField(
                        key: const ValueKey('recovery'),
                        controller: _recovery,
                        enabled: !_busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Recovery code (optional)',
                          hintText: 'XXXX-XXXX-XXXX-XXXX-XXXX',
                          helperText:
                              'Without it, your old backup can\'t be opened.',
                          helperMaxLines: 3,
                          errorMaxLines: 3,
                        ),
                        validator: (v) =>
                            (v ?? '').trim().isEmpty ||
                                looksLikeRecoveryCode(v!)
                            ? null
                            : 'The recovery code has 20 letters and numbers.',
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (asksPassword) ...[
                      Rise(
                        3,
                        key: const ValueKey('password'),
                        child: TextFormField(
                          focusNode: _passwordFocus,
                          controller: _password,
                          enabled: !_busy,
                          obscureText: !_show,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: [
                            _step == _Step.logIn
                                ? AutofillHints.password
                                : AutofillHints.newPassword,
                          ],
                          decoration: InputDecoration(
                            errorMaxLines: 5,
                            labelText: _step == _Step.reset
                                ? 'New password'
                                : 'Password',
                            suffixIcon: IconButton(
                              tooltip: _show
                                  ? 'Hide password'
                                  : 'Show password',
                              icon: Icon(
                                _show ? Icons.visibility_off : Icons.visibility,
                              ),
                              onPressed: () => setState(() => _show = !_show),
                            ),
                          ),
                          validator: _step == _Step.logIn
                              ? (v) =>
                                    (v ?? '').isEmpty ? 'Password likho' : null
                              : (v) =>
                                    validateNewPassword(v, email: _email.text),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Rise(
                      4,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(_busy ? 'Ek second…' : action),
                      ),
                    ),
                    if (asksCode) link('Send a new code', _resend),
                    if (_step == _Step.logIn)
                      link('Forgot password?', () => _go(_Step.forgot)),
                    if (_step == _Step.logIn)
                      link('New here? Sign up', () => _go(_Step.signUp))
                    else
                      link(
                        'Already have an account? Log in',
                        () => _go(_Step.logIn),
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
