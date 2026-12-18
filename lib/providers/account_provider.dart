import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../db/database.dart';
import '../models/reminder.dart';
import '../services/cloud.dart';
import '../services/notifications.dart';
import '../services/vault.dart';
import 'bot_provider.dart';
import 'categories_provider.dart';
import 'palette_provider.dart';
import 'reminders_provider.dart';

/// Set in main(). Null = no Supabase config, so account UI stays hidden.
final cloudProvider = Provider<Cloud?>((ref) => null);

/// The cloud holds a backup this phone has not seen; replacing it needs a yes.
class UnseenBackup implements Exception {
  UnseenBackup(this.time);
  final DateTime time;
}

class NoBackup implements Exception {}

/// Email of the logged-in user, or null.
final accountProvider = AsyncNotifierProvider<AccountNotifier, String?>(
  AccountNotifier.new,
);

/// Login comes first on a fresh phone; true once the user skips it.
final skipLoginProvider = NotifierProvider<SkipLogin, bool>(SkipLogin.new);

class SkipLogin extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool skip) => state = skip;
}

/// A code just made and not yet saved by the user. In memory only.
final newRecoveryCodeProvider = NotifierProvider<NewRecoveryCode, String?>(
  NewRecoveryCode.new,
);

class NewRecoveryCode extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? code) => state = code;
}

/// `ali.raza99@example.com` -> `Ali`; null if nothing readable is left.
String? nameFromEmail(String? email) {
  final parts = (email ?? '').split('@').first.split(RegExp(r'[^A-Za-z]+'));
  final name = parts.firstWhere(
    (part) => part.length > 2, // skip initials: a.khan is Khan
    orElse: () => parts.first,
  );
  if (name.isEmpty) return null;
  final short = name.length > 20 ? name.substring(0, 20) : name;
  return short[0].toUpperCase() + short.substring(1).toLowerCase();
}

/// What greetings call the user: nickname, else the name in their email.
/// Used on the phone only, never sent to the AI.
final displayNameProvider = Provider<String?>((ref) {
  final nick = ref.watch(nicknameProvider).value ?? '';
  return nick.isNotEmpty
      ? nick
      : nameFromEmail(ref.watch(accountProvider).value);
});

/// Time of the cloud backup, null when there is none.
final backupTimeProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  if (await ref.watch(accountProvider.future) == null) return null;
  return ref.read(cloudProvider)!.backupTime();
}, retry: (_, _) => null);

/// Whether the user dismissed the "save all this" card on Home.
final backupCardHiddenProvider = FutureProvider<bool>(
  (ref) async =>
      await ref.read(databaseProvider).getSetting('backup_card_hidden') == '1',
);

class AccountNotifier extends AsyncNotifier<String?> {
  AppDatabase get _db => ref.read(databaseProvider);
  Cloud get _cloud => ref.read(cloudProvider)!;

  // A code works once. If the step after it fails, a retry must skip it.
  String? _verified;

  @override
  Future<String?> build() async {
    final email = ref.watch(cloudProvider)?.email;
    // Without the key we cannot read or write the backup: log in again.
    if (email == null || await _db.getSetting('backup_key') == null) {
      return null;
    }
    return email;
  }

  Future<void> signUp(String email, String password) async {
    final keys = await deriveKeys(email, password);
    await _cloud.signUp(normalizeEmail(email), keys.login);
  }

  /// Finishes sign-up ([reset] false) or a password reset ([reset] true). With
  /// [recovery] a reset also moves the old backup to the new password.
  Future<void> confirmCode(
    String email,
    String password,
    String code, {
    required bool reset,
    String recovery = '',
  }) async {
    final mail = normalizeEmail(email);
    final keys = await deriveKeys(mail, password);
    final step = '$mail:$reset:${code.trim()}';
    if (_verified != step) {
      await _cloud.verifyCode(mail, code.trim(), reset: reset);
      _verified = step;
    }
    // Open the old backup before changing anything, so a wrong recovery code
    // can be corrected and tried again.
    Map<String, Object?>? old;
    DateTime? oldTime;
    if (recovery.trim().isNotEmpty) {
      final backup = await _cloud.download();
      final locked = backup?.recovery;
      if (backup == null || locked == null) throw WrongRecoveryCode();
      old = await openBackup(backup.payload, await unlockKey(locked, recovery));
      oldTime = backup.time;
    }
    // Also on sign-up: Supabase keeps the first password if someone signs up
    // twice before verifying, and login must match the backup key.
    await _cloud.setSecret(keys.login);
    if (reset) await _quietly(_cloud.logOutOtherPhones);
    if (old != null) {
      await _cloud.upload(
        await sealBackup(old, keys.backup),
        expected: oldTime,
        recovery: await lockKey(keys.backup, recovery), // same code still works
      );
      await _db.deleteSetting('backup_recovery');
    }
    _verified = null;
    if (old == null) {
      final code = newRecoveryCode();
      await _db.setSetting('backup_recovery', await lockKey(keys.backup, code));
      ref.read(newRecoveryCodeProvider.notifier).set(code);
    }
    await _enter(keys);
    if (!reset && await _db.isOnboarded()) await _quietly(backUp);
  }

  Future<void> logIn(String email, String password) async {
    final keys = await deriveKeys(email, password);
    await _cloud.logIn(normalizeEmail(email), keys.login);
    // An unsent code from a session with another password locks the wrong key.
    if (await _db.getSetting('backup_key') != keys.backup) {
      await _db.deleteSetting('backup_recovery');
    }
    await _enter(keys);
  }

  Future<void> resendSignUpCode(String email) =>
      _cloud.resendSignUpCode(normalizeEmail(email));

  Future<void> sendResetCode(String email) =>
      _cloud.sendResetCode(normalizeEmail(email));

  /// Saves the nickname (empty = use the email name) and backs it up. False if
  /// it is only on this phone for now.
  Future<bool> setNickname(String name) async {
    name.trim().isEmpty
        ? await _db.deleteSetting('nickname')
        : await _db.setNickname(name.trim());
    ref.invalidate(nicknameProvider);
    return tryBackUp();
  }

  /// Backs up if someone is logged in. Never throws or replaces another backup.
  Future<bool> tryBackUp() async {
    if (await future == null) return false;
    try {
      await backUp();
      return true;
    } catch (e) {
      debugPrint('Backup skipped: ${e.runtimeType}');
      return false;
    }
  }

  /// Throws [UnseenBackup] if it would replace a backup made elsewhere.
  Future<void> backUp({bool replace = false}) async {
    final existing = await _cloud.backupTime();
    if (!replace &&
        existing != null &&
        existing.toIso8601String() != await _db.getSetting('backup_seen')) {
      throw UnseenBackup(existing);
    }
    final key = (await _db.getSetting('backup_key'))!;
    final time = await _cloud.upload(
      await sealBackup(await _db.exportData(), key),
      expected: existing,
      recovery: await _db.getSetting('backup_recovery'),
    );
    // Sent once. Sending it again could undo a newer code from another phone.
    await _db.deleteSetting('backup_recovery');
    await _seen(time);
  }

  /// Replaces the recovery code and backs up, so both always match.
  Future<void> replaceRecoveryCode() async {
    final key = (await _db.getSetting('backup_key'))!;
    final code = newRecoveryCode();
    final before = await _db.getSetting('backup_recovery');
    await _db.setSetting('backup_recovery', await lockKey(key, code));
    try {
      await backUp();
    } catch (_) {
      before == null
          ? await _db.deleteSetting('backup_recovery')
          : await _db.setSetting('backup_recovery', before);
      rethrow;
    }
    ref.read(newRecoveryCodeProvider.notifier).set(code);
  }

  /// Replaces everything on this phone with the cloud backup.
  Future<void> restore() async {
    final backup = await _cloud.download();
    if (backup == null) throw NoBackup();
    final key = (await _db.getSetting('backup_key'))!;
    final data = await openBackup(backup.payload, key);
    final old = await _db.reminders();
    await _db.importData(data);
    _reload();
    await _seen(backup.time);
    for (final r in old) {
      await _quietly(() => cancelNotification(r.id!));
    }
    for (final r in await _db.reminders()) {
      await _quietly(() => syncNotification(r));
    }
  }

  /// Wipes this phone and logs out. A cloud backup stays.
  Future<void> clearPhone() async {
    final old = await _db.reminders();
    await _db.clearAll();
    for (final r in old) {
      await _quietly(() => cancelNotification(r.id!));
    }
    final cloud = ref.read(cloudProvider);
    if (cloud != null) await _quietly(cloud.logOut);
    _reload();
    ref.invalidate(chatProvider);
    ref.invalidate(botConsentProvider);
    ref.invalidate(paletteProvider);
    ref.invalidate(backupCardHiddenProvider);
    ref.invalidate(skipLoginProvider);
    ref.invalidate(newRecoveryCodeProvider);
    ref.invalidateSelf();
    await future;
  }

  void _reload() {
    ref.invalidate(categoriesProvider);
    ref.invalidate(allowanceProvider);
    ref.invalidate(remindersProvider);
    ref.invalidate(nicknameProvider);
    ref.invalidate(onboardedProvider);
    ref.invalidate(chatProvider); // restored or wiped chat history
  }

  /// Backs up, then wipes this phone so the next user sees nothing. Throws and
  /// stays logged in if the backup fails, unless [discard] is true.
  Future<void> logOut({bool discard = false}) async {
    if (!discard && await _db.isOnboarded()) await backUp();
    await clearPhone();
  }

  /// Deletes the login and the backup. Keeps the data on the phone.
  Future<void> deleteAccount() async {
    await _cloud.deleteAccount();
    await _quietly(_cloud.logOut);
    await _leave();
  }

  @visibleForTesting
  Future<void> syncNotification(Reminder r) =>
      NotificationService.instance.sync(r);

  @visibleForTesting
  Future<void> cancelNotification(int id) =>
      NotificationService.instance.cancel(id);

  Future<void> _enter(AccountKeys keys) async {
    await _db.deleteSetting('backup_seen');
    await _db.setSetting('backup_key', keys.backup);
    // An empty phone has nothing to lose, so bring the data straight back.
    // Before the refresh below, or setup would flash up first.
    if (!await _db.isOnboarded()) await _quietly(restore);
    ref.invalidateSelf();
    await future;
  }

  Future<void> _leave() async {
    await _db.deleteSetting('backup_key');
    await _db.deleteSetting('backup_recovery');
    await _db.deleteSetting('backup_seen');
    ref.invalidateSelf();
    await future;
  }

  Future<void> _seen(DateTime time) async {
    await _db.setSetting('backup_seen', time.toIso8601String());
    // Also refreshes backupTimeProvider, which watches this one. Invalidating
    // it directly from here throws CircularDependencyError.
    ref.invalidateSelf();
  }

  /// For steps whose failure must not undo the work already done.
  Future<void> _quietly(Future<void> Function() job) async {
    try {
      await job();
    } catch (e) {
      debugPrint('Account step failed: ${e.runtimeType}');
    }
  }
}

/// Short, safe message for any failure above.
String accountError(Object e) {
  // Type only: messages can hold an email.
  debugPrint('Account error: ${e.runtimeType}');
  return switch (e) {
    AccountExists() => 'Is email ka account pehle se hai. Log in karo.',
    WrongRecoveryCode() =>
      'Recovery code ghalat hai. Check karo, ya khali chor do.',
    BackupChanged() =>
      'Another phone just backed up. Check Account and try again.',
    UnseenBackup() =>
      'Your account has a different backup. Restore it or back up first.',
    NoBackup() => 'Abhi koi backup nahi hai.',
    WrongBackupKey() =>
      'This backup was locked with an older password, so it can\'t be opened. '
          'Back up again to replace it.',
    AuthException(code: 'invalid_credentials') =>
      'Email ya password ghalat hai.',
    AuthException(code: 'otp_expired') => 'Code ghalat ya expire ho gaya.',
    AuthException(
      code: 'over_email_send_rate_limit' || 'over_request_rate_limit',
    ) =>
      'Too many tries. Thori der baad try karo.',
    AuthException(code: 'email_address_invalid' || 'validation_failed') =>
      'Yeh email sahi nahi lag rahi.',
    AuthException(code: 'email_address_not_authorized') =>
      'Email sending is not set up yet.',
    _ => 'Kaam nahi hua. Internet check karke try again.',
  };
}
