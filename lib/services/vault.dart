import 'dart:convert';
import 'dart:isolate';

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
