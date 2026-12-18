import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Two values made from one password (AGENTS.md 7.4). [login] goes to Supabase
/// as the password; [backup] encrypts and never leaves the phone.
typedef AccountKeys = ({String login, String backup});

/// The backup was locked with a different password, or is damaged.
class WrongBackupKey implements Exception {}

String normalizeEmail(String email) => email.trim().toLowerCase();

/// Slow on purpose, so it runs off the UI thread. Changing any value here
/// locks every user out of their account and backup.
Future<AccountKeys> deriveKeys(String email, String password) {
  final salt = utf8.encode('jebkharch:v1:${normalizeEmail(email)}');
  return Isolate.run(() async {
    final master = await Argon2id(
      parallelism: 1,
      memory: 19456, // KiB
      iterations: 2,
      hashLength: 32,
    ).deriveKeyFromPassword(password: password, nonce: salt);
    Future<String> sub(String purpose) async {
      final key = await Hkdf(
        hmac: Hmac.sha256(),
        outputLength: 32,
      ).deriveKey(secretKey: master, nonce: salt, info: utf8.encode(purpose));
      return base64Encode(await key.extractBytes());
    }

    return (login: await sub('login'), backup: await sub('backup'));
  });
}

/// The recovery code does not open this backup.
class WrongRecoveryCode implements Exception {}

// No I, L, O or U, so a handwritten code is hard to misread.
const _codeAlphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';
const _codeLength = 20; // 100 random bits: too many to guess

/// e.g. `7KQ2-M9XD-...`, five groups of four.
String newRecoveryCode() {
  final random = Random.secure();
  final chars = [
    for (var i = 0; i < _codeLength; i++) _codeAlphabet[random.nextInt(32)],
  ];
  return [
    for (var i = 0; i < _codeLength; i += 4) chars.sublist(i, i + 4).join(),
  ].join('-');
}

/// Forgives case, spaces, dashes and lookalikes (O for 0, I or L for 1).
String _cleanCode(String code) => code
    .toUpperCase()
    .replaceAll(RegExp(r'[^A-Z0-9]'), '')
    .replaceAll('O', '0')
    .replaceAll(RegExp('[IL]'), '1');

bool looksLikeRecoveryCode(String code) =>
    _cleanCode(code).length == _codeLength;

Future<String> _recoveryKey(String code) async {
  final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
    secretKey: SecretKey(utf8.encode(_cleanCode(code))),
    nonce: utf8.encode('jebkharch:recovery:v1'),
  );
  return base64Encode(await key.extractBytes());
}

/// Locks the backup key with the code, so it can be stored online.
Future<String> lockKey(String backupKey, String code) async =>
    sealBackup({'key': backupKey}, await _recoveryKey(code));

Future<String> unlockKey(String locked, String code) async {
  try {
    return (await openBackup(locked, await _recoveryKey(code)))['key']
        as String;
  } on WrongBackupKey {
    throw WrongRecoveryCode();
  }
}

final _aes = AesGcm.with256bits();

Future<String> sealBackup(Map<String, Object?> data, String key) async {
  final box = await _aes.encrypt(
    utf8.encode(jsonEncode(data)),
    secretKey: SecretKey(base64Decode(key)),
  );
  return base64Encode(box.concatenation());
}

Future<Map<String, Object?>> openBackup(String payload, String key) async {
  try {
    final clear = await _aes.decrypt(
      SecretBox.fromConcatenation(
        base64Decode(payload),
        nonceLength: _aes.nonceLength,
        macLength: _aes.macAlgorithm.macLength,
      ),
      secretKey: SecretKey(base64Decode(key)),
    );
    return jsonDecode(utf8.decode(clear)) as Map<String, Object?>;
  } catch (_) {
    throw WrongBackupKey();
  }
}
