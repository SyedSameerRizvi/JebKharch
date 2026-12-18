/// Rules for a new password. It also locks the backup, so it must resist
/// guessing. Checked in the app only: the server never sees the password.
const minPassword = 10;

typedef PasswordRule = ({String label, bool Function(String) ok});

final List<PasswordRule> passwordRules = [
  (label: '$minPassword+ characters', ok: (p) => p.length >= minPassword),
  (label: 'A capital letter (A-Z)', ok: RegExp(r'[A-Z]').hasMatch),
  (label: 'A small letter (a-z)', ok: RegExp(r'[a-z]').hasMatch),
  (label: 'A number (0-9)', ok: RegExp(r'[0-9]').hasMatch),
  (
    label: 'A special character (!@#\$...)',
    ok: RegExp(r'[^A-Za-z0-9\s]').hasMatch,
  ),
];

const _lookalikes = {
  '@': 'a',
  '4': 'a',
  '3': 'e',
  '1': 'i',
  '!': 'i',
  '0': 'o',
  '\$': 's',
  '5': 's',
};

final _common = RegExp(
  'password|qwerty|asdfgh|letmein|iloveyou|welcome|admin|abcd'
  '|jebkharch|pakistan|karachi|lahore|islamabad',
);
final _sequence = RegExp(r'1234|4321|(.)\1{3}');

/// Passes the rules above but is still easy to guess, e.g. `P@ssw0rd123`.
bool isGuessable(String password, String email) {
  final lower = password.toLowerCase();
  final plain = lower.split('').map((c) => _lookalikes[c] ?? c).join();
  final name = email.trim().toLowerCase().split('@').first;
  return _sequence.hasMatch(lower) ||
      _common.hasMatch(plain) ||
      _common.hasMatch(lower) ||
      (name.length >= 4 && lower.contains(name));
}

String? validateNewPassword(String? value, {String email = ''}) {
  final p = value ?? '';
  for (final rule in passwordRules) {
    if (!rule.ok(p)) return 'Missing: ${rule.label}';
  }
  if (isGuessable(p, email)) {
    return 'Too easy to guess. No common words, 1234 or your email name.';
  }
  return null;
}
