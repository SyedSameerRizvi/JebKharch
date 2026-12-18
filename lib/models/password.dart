/// Rules for a new password. It also locks the backup, so it must resist
/// guessing. Checked in the app only: the server never sees the password.
const minPassword = 10;

final _needs = {
  'a capital letter': RegExp(r'[A-Z]'),
  'a small letter': RegExp(r'[a-z]'),
  'a number': RegExp(r'[0-9]'),
  'a special character like ! @ #': RegExp(r'[^A-Za-z0-9\s]'),
};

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
  '|jebkharch|jugaar|pakistan|karachi|lahore|islamabad',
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

/// Null when strong, else everything that is still missing, in one message.
String? validateNewPassword(String? value, {String email = ''}) {
  final p = value ?? '';
  final short = minPassword - p.length;
  final missing = [
    if (p.isEmpty)
      'at least $minPassword characters'
    else if (short > 0)
      '$short more character${short == 1 ? '' : 's'}',
    for (final MapEntry(:key, :value) in _needs.entries)
      if (!value.hasMatch(p)) key,
  ];
  if (missing.isNotEmpty) {
    final last = missing.removeLast();
    return 'Add ${missing.isEmpty ? last : '${missing.join(', ')} and $last'}.';
  }
  if (isGuessable(p, email)) {
    return 'Too easy to guess. No common words, 1234 or your email name.';
  }
  return null;
}
