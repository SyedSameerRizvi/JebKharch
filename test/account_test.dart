import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/db/database.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/password.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/providers/account_provider.dart';
import 'package:jebkharch/providers/bot_provider.dart';
import 'package:jebkharch/providers/categories_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/screens/account/account_screen.dart';
import 'package:jebkharch/screens/account/recovery_code_screen.dart';
import 'package:jebkharch/services/cloud.dart';
import 'package:jebkharch/services/vault.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

/// In-memory Supabase that behaves like the real one where it matters.
class FakeCloud implements Cloud {
  final secrets = <String, String>{};
  final verified = <String>{};
  String? payload;
  String? recovery;
  DateTime? time;
  bool failSetSecret = false;
  bool offline = false;
  void Function()? beforeUpload;
  int codesUsed = 0;

  @override
  String? email;

  @override
  Future<void> signUp(String email, String secret) async {
    if (verified.contains(email)) throw AccountExists();
    secrets.putIfAbsent(email, () => secret); // the first password wins
  }

  @override
  Future<void> verifyCode(
    String mail,
    String code, {
    required bool reset,
  }) async {
    if (code != '123456' || codesUsed > 0) {
      throw const AuthException('bad', code: 'otp_expired');
    }
    codesUsed++;
    verified.add(mail);
    email = mail;
  }

  @override
  Future<void> setSecret(String secret) async {
    if (failSetSecret) throw Exception('offline');
    secrets[email!] = secret;
  }

  @override
  Future<void> logIn(String mail, String secret) async {
    if (secrets[mail] != secret) {
      throw const AuthException('no', code: 'invalid_credentials');
    }
    if (!verified.contains(mail)) {
      throw const AuthException('no', code: 'email_not_confirmed');
    }
    email = mail;
  }

  @override
  Future<DateTime> upload(
    String p, {
    required DateTime? expected,
    String? recovery,
  }) async {
    if (offline) throw Exception('offline');
    beforeUpload?.call();
    if (expected != time) throw BackupChanged();
    this.recovery = recovery ?? this.recovery;
    payload = p;
    return time = (time ?? DateTime.utc(2026, 12, 19)).add(
      const Duration(minutes: 1),
    );
  }

  @override
  Future<DateTime?> backupTime() async => time;
  @override
  Future<({String payload, String? recovery, DateTime time})?>
  download() async => payload == null
      ? null
      : (payload: payload!, recovery: recovery, time: time!);
  @override
  Future<void> logOut() async => email = null;
  @override
  Future<void> logOutOtherPhones() async {}
  @override
  Future<void> resendSignUpCode(String email) async {}
  @override
  Future<void> sendResetCode(String email) async => codesUsed = 0;
  @override
  Future<void> deleteAccount() async {
    secrets.remove(email);
    verified.remove(email);
    payload = time = null;
  }
}

final synced = <int>[], cancelled = <int>[];

class _Account extends AccountNotifier {
  @override
  Future<void> syncNotification(Reminder r) async => synced.add(r.id!);
  @override
  Future<void> cancelNotification(int id) async => cancelled.add(id);
}

/// Logged in; backing up always fails.
class _StubAccount extends AccountNotifier {
  bool out = false;
  @override
  Future<String?> build() async => out ? null : mail;
  @override
  Future<void> logOut({bool discard = false}) async {
    if (!discard) throw Exception('offline');
    out = true;
    ref.invalidateSelf();
    await future;
  }
}

const mail = 'ali@example.com';
const pass = 'correct horse';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late FakeCloud cloud;
  late AppDatabase db;
  late ProviderContainer phone;

  Future<void> newPhone() async {
    await (await db.db).close();
    await deleteDatabase('${await getDatabasesPath()}/jebkharch.db');
    db = AppDatabase();
    phone = ProviderContainer(
      overrides: [
        cloudProvider.overrideWithValue(cloud),
        databaseProvider.overrideWithValue(db),
        accountProvider.overrideWith(_Account.new),
      ],
    );
    addTearDown(phone.dispose);
    // The account screen always watches this; without it tests missed a crash.
    phone.listen(backupTimeProvider, (_, _) {});
  }

  AccountNotifier account() => phone.read(accountProvider.notifier);

  Future<void> addData() async {
    await db.setAllowance(25000);
    await db.setOnboarded();
    await db.insertCategory(
      Category(name: 'Netflix', monthlyCost: 1100, createdAt: DateTime(2026)),
    );
    await db.insertReminder(
      Reminder(
        title: 'Ammi hospital bill',
        dueAt: DateTime(2030),
        remindBeforeMin: -1,
      ),
    );
  }

  Future<void> signUp() async {
    await account().signUp(' Ali@Example.com ', pass);
    await account().confirmCode(mail, pass, '123456', reset: false);
  }

  setUp(() async {
    cloud = FakeCloud();
    db = AppDatabase();
    synced.clear();
    cancelled.clear();
    await newPhone();
  });
  tearDown(() async => (await db.db).close());

  test(
    'a version 3 database keeps its costs; one-time survives a backup',
    () async {
      final path = '${await getDatabasesPath()}/jebkharch.db';
      await (await db.db).close();
      await deleteDatabase(path);
      final old = await openDatabase(
        path,
        version: 3,
        onCreate: (d, _) async {
          await d.execute(
            'CREATE TABLE categories (id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'name TEXT NOT NULL, monthly_cost INTEGER NOT NULL, emoji TEXT, '
            'created_at INTEGER NOT NULL)',
          );
          await d.insert('categories', {
            'name': 'Netflix',
            'monthly_cost': 1100,
            'created_at': 0,
          });
          await d.execute(
            'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
          );
          await d.execute(
            'CREATE TABLE reminders (id INTEGER PRIMARY KEY, due_at INTEGER)',
          );
          await d.execute('CREATE TABLE messages (id INTEGER PRIMARY KEY)');
        },
      );
      await old.close();
      db = AppDatabase();
      expect((await db.categories()).single.once, false);
      await db.insertCategory(
        Category(
          name: 'Movie ticket',
          monthlyCost: 800,
          once: true,
          createdAt: DateTime(2026, 12, 18),
        ),
      );
      await db.importData(await db.exportData());
      expect((await db.categories()).map((c) => c.once), [false, true]);
      // Leave a normal database for the next test.
      await (await db.db).close();
      await deleteDatabase(path);
      db = AppDatabase();
    },
  );

  group('keys', () {
    test(
      'same input gives the same keys; email case does not matter',
      () async {
        final a = await deriveKeys(mail, pass);
        expect(await deriveKeys(' ALI@example.com', pass), a);
        expect(a.login, isNot(a.backup));
        expect(a.login, isNot(contains(pass)));
        expect((await deriveKeys(mail, 'other')).backup, isNot(a.backup));
        expect((await deriveKeys('b@x.com', pass)).backup, isNot(a.backup));
        // Pinned: a change here locks every existing user out.
        expect(a, (
          login: 'JfZ6pSBjmIXIo1c2K5JsYwO6E/eh80wzb7SnSp0qSFA=',
          backup: 'DrCtzLlBsDB9lM4a8VPcKCeS3y7m127E5+maNoV6JRM=',
        ));
      },
    );

    test('a wrong key or a changed byte is refused', () async {
      final k = await deriveKeys(mail, pass);
      final sealed = await sealBackup({'v': 1}, k.backup);
      expect(await openBackup(sealed, k.backup), {'v': 1});
      expect(() => openBackup(sealed, k.login), throwsA(isA<WrongBackupKey>()));
      final bytes = base64Decode(sealed)..[14] ^= 1;
      expect(
        () => openBackup(base64Encode(bytes), k.backup),
        throwsA(isA<WrongBackupKey>()),
      );
    });
  });

  test('new passwords must be strong and not guessable', () {
    String? check(String p) => validateNewPassword(p, email: 'bilal99@x.com');
    for (final weak in [
      '', 'Ab1!', 'chai#garam7cup', 'CHAI#GARAM7CUP', 'Chai#GaramCup',
      'ChaiGaram7Cup', 'Chai Garam7Cup', // a space is not a special character
      'Password@123', 'P@ssw0rd#92x', 'Qwerty!9876', 'Chai#1234garam',
      'Pakistan#7786', 'Bilal99!chaiX', 'Aaaaaaaa1!',
    ]) {
      expect(check(weak), isNotNull, reason: weak);
    }
    expect(check('Chai#Garam7'), isNull);
    expect(check('ChaiGaram77'), 'Add a special character like ! @ #.');
    expect(
      check('chai'),
      'Add 6 more characters, a capital letter, a number and a special '
      'character like ! @ #.',
    );
    expect(check('Chai#Garam7Cup'), isNull);
    expect(check('Billi&Chhat_82'), isNull);
  });

  test('sign-up backs up, and a new phone restores everything', () async {
    await addData();
    await signUp();
    expect(await phone.read(accountProvider.future), mail);
    expect(await phone.read(backupTimeProvider.future), cloud.time);
    await account().backUp();
    expect(await phone.read(backupTimeProvider.future), cloud.time);
    final raw = latin1.decode(base64Decode(cloud.payload!));
    expect(raw, isNot(contains('Netflix')));
    final data = await db.exportData();
    expect(jsonEncode(data), isNot(contains('backup_key')));

    await newPhone();
    await db.setOnboarded(); // in use, so no automatic restore
    await account().logIn(mail, pass);
    await db.insertReminder(Reminder(title: 'x', dueAt: DateTime(2030)));
    await account().restore();
    expect(await db.getAllowance(), 25000);
    expect(await db.isOnboarded(), isTrue);
    expect((await db.categories()).single.name, 'Netflix');
    final r = (await db.reminders()).single;
    expect(r.title, 'Ammi hospital bill');
    expect(r.remindBeforeMin, 0); // the demo lead must not fire on restore
    expect(cancelled, [1]);
    expect(synced, [1]);
  });

  test('another phone cannot silently replace a backup', () async {
    await addData();
    await signUp();
    await account().backUp(); // same phone: no question
    await newPhone();
    await db.setOnboarded(); // in use, so no automatic restore
    await account().logIn(mail, pass);
    final before = cloud.payload;
    await expectLater(account().backUp(), throwsA(isA<UnseenBackup>()));
    expect(cloud.payload, before);
    await account().backUp(replace: true);
    expect(cloud.payload, isNot(before));
  });

  test('a backup made by another phone mid-upload is not replaced', () async {
    await addData();
    await signUp();
    final before = cloud.payload;
    cloud.beforeUpload = () =>
        cloud.time = cloud.time!.add(const Duration(seconds: 1));
    await expectLater(
      account().backUp(replace: true),
      throwsA(isA<BackupChanged>()),
    );
    expect(cloud.payload, before);
  });

  test('signing up twice before verifying uses the second password', () async {
    await account().signUp(mail, 'first password');
    await signUp();
    await account().logOut();
    await account().logIn(mail, pass);
    expect(await phone.read(accountProvider.future), mail);
  });

  test('a retry after a failed step does not spend the code again', () async {
    await account().signUp(mail, pass);
    cloud.failSetSecret = true;
    await expectLater(
      account().confirmCode(mail, pass, '123456', reset: false),
      throwsException,
    );
    expect(await phone.read(accountProvider.future), isNull);
    cloud.failSetSecret = false;
    await account().confirmCode(mail, pass, '123456', reset: false);
    expect(await phone.read(accountProvider.future), mail);
  });

  test('reset: new password works, old backup stays locked', () async {
    await addData();
    await signUp();
    await account().logOut();
    await account().sendResetCode(mail);
    await account().confirmCode(mail, 'brand new pass', '123456', reset: true);
    await expectLater(account().restore(), throwsA(isA<WrongBackupKey>()));
    expect(await db.getAllowance(), 0); // log out wiped it: the app warns
    await addData();
    await account().backUp(replace: true);
    await account().restore();
    await account().logOut();
    await expectLater(
      account().logIn(mail, pass),
      throwsA(isA<AuthException>()),
    );
  });

  group('recovery code', () {
    String shownCode() => phone.read(newRecoveryCodeProvider)!;

    Future<String> signUpAndLogOut() async {
      await addData();
      await signUp();
      final code = shownCode();
      await account().logOut();
      await account().sendResetCode(mail);
      return code;
    }

    Future<void> reset(String password, String code) => account().confirmCode(
      mail,
      password,
      '123456',
      reset: true,
      recovery: code,
    );

    test('codes are random and forgive how they are typed', () async {
      final code = newRecoveryCode();
      expect(
        code,
        matches(r'^([0-9A-HJKMNP-TV-Z]{4}-){4}[0-9A-HJKMNP-TV-Z]{4}$'),
      );
      expect(newRecoveryCode(), isNot(code));
      expect(looksLikeRecoveryCode('abcd'), isFalse);
      final key = (await deriveKeys(mail, pass)).backup;
      final locked = await lockKey(key, '0011-ABCD-ABCD-ABCD-ABCD');
      expect(await unlockKey(locked, ' oOiL abcdabcdabcdabcd'), key);
      expect(
        () => unlockKey(locked, '0011-ABCD-ABCD-ABCD-ABCE'),
        throwsA(isA<WrongRecoveryCode>()),
      );
    });

    test('forgotten password: the code brings the data back, twice', () async {
      final code = await signUpAndLogOut();
      expect(cloud.recovery, isNot(contains(code)));
      await reset('brand new pass', code.toLowerCase());
      expect(await db.getAllowance(), 25000);
      expect((await db.categories()).single.name, 'Netflix');
      expect(phone.read(newRecoveryCodeProvider), isNull); // same code stays

      await account().logOut();
      await account().sendResetCode(mail);
      await reset('another new pass', code);
      expect(await db.getAllowance(), 25000);
    });

    test('a wrong code changes nothing and can be retried', () async {
      final code = await signUpAndLogOut();
      final payload = cloud.payload, secret = cloud.secrets[mail];
      await expectLater(
        reset('brand new pass', newRecoveryCode()),
        throwsA(isA<WrongRecoveryCode>()),
      );
      expect(cloud.payload, payload);
      expect(cloud.secrets[mail], secret);
      await reset('brand new pass', code); // emailed code is not spent again
      expect(await db.getAllowance(), 25000);
    });

    test(
      'a lost connection after the password change can be retried',
      () async {
        final code = await signUpAndLogOut();
        cloud.offline = true;
        await expectLater(reset('brand new pass', code), throwsException);
        cloud.offline = false;
        await reset('brand new pass', code);
        expect(await db.getAllowance(), 25000);
      },
    );

    test('reset to the same password: the new code shown works', () async {
      await signUpAndLogOut();
      await reset(pass, '');
      final code = shownCode();
      expect(await db.getAllowance(), 25000); // same key, so it restored
      await account().backUp();
      final key = (await db.getSetting('backup_key'))!;
      expect(await unlockKey(cloud.recovery!, code), key);
    });

    test('an unsent code from an old password is never uploaded', () async {
      await addData();
      await signUp();
      final code = shownCode();
      cloud.offline = true;
      await expectLater(account().backUp(), throwsException);
      cloud.offline = false;
      // Password changed on another phone; this session ended without a wipe.
      final stale = await lockKey((await db.getSetting('backup_key'))!, code);
      await db.setSetting('backup_recovery', stale);
      final now = await deriveKeys(mail, 'changed elsewhere');
      cloud.secrets[mail] = now.login;
      cloud.recovery = await lockKey(now.backup, code);
      await account().logIn(mail, 'changed elsewhere');
      await account().backUp(replace: true);
      expect(await unlockKey(cloud.recovery!, code), now.backup);
    });

    test('a new code replaces the old one; a failed one does not', () async {
      await addData();
      await signUp();
      final first = shownCode();
      cloud.offline = true;
      await expectLater(account().replaceRecoveryCode(), throwsException);
      expect(await db.getSetting('backup_recovery'), isNull);
      cloud.offline = false;
      final key = (await db.getSetting('backup_key'))!;
      expect(await unlockKey(cloud.recovery!, first), key);

      await account().replaceRecoveryCode();
      final second = shownCode();
      await account().backUp(); // later backups keep the code
      expect(await unlockKey(cloud.recovery!, second), key);
      expect(
        () => unlockKey(cloud.recovery!, first),
        throwsA(isA<WrongRecoveryCode>()),
      );
    });

    testWidgets('the code screen waits until it is saved', (t) async {
      await t.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: RecoveryCodeScreen(code: 'ABCD-EFGH')),
        ),
      );
      expect(find.text('ABCD-EFGH'), findsOneWidget);
      FilledButton button() => t.widget(find.byType(FilledButton));
      expect(button().onPressed, isNull);
      await t.tap(find.byType(Checkbox));
      await t.pump();
      expect(button().onPressed, isNotNull);
    });
  });

  test('log out and delete keep the phone data and drop the key', () async {
    await addData();
    await signUp();
    await account().deleteAccount();
    expect(await phone.read(accountProvider.future), isNull);
    expect(await db.getSetting('backup_key'), isNull);
    expect(cloud.payload, isNull);
    expect((await db.categories()).length, 1);
  });

  test('log out backs up and wipes; the next user sees nothing', () async {
    await addData();
    await signUp();
    await db.setAllowance(30000); // changed since the last backup
    await account().logOut();
    expect(await db.exportData(), {
      'v': 1,
      'settings': <String, Object?>{},
      'categories': <Object?>[],
      'reminders': <Object?>[],
      'messages': <Object?>[],
    });
    expect(await db.getSetting('backup_key'), isNull);
    expect(cancelled, [1]);

    await account().logIn(mail, pass); // empty phone: comes back by itself
    expect(await db.getAllowance(), 30000);
    expect((await db.categories()).single.name, 'Netflix');
  });

  test(
    'chat history rides in the backup: wiped on log out, back on log in',
    () async {
      await addData();
      await db.insertMessages([
        (
          role: 'user',
          content: 'Netflix rakhun?',
          createdAt: DateTime(2026),
          local: false,
        ),
        (
          role: 'assistant',
          content: 'Rakh le',
          createdAt: DateTime(2026),
          local: false,
        ),
        (
          role: 'user',
          content: 'Turf 2000 add kar',
          createdAt: DateTime(2026),
          local: true,
        ),
      ]);
      await signUp();
      await account().logOut();
      expect(await db.messages(), isEmpty);

      await account().logIn(mail, pass);
      final back = await db.messages();
      expect(
        [for (final m in back) m.content],
        ['Netflix rakhun?', 'Rakh le', 'Turf 2000 add kar'],
      );
      expect([for (final m in back) m.local], [false, false, true]);
    },
  );

  test(
    'a backup from before chat history restores with an empty chat',
    () async {
      await addData();
      final old = await db.exportData()
        ..remove('messages');
      // Old backups also predate the one-time-cost flag.
      for (final category in old['categories'] as List) {
        (category as Map).remove('once');
      }
      await db.insertMessages([
        (role: 'user', content: 'x', createdAt: DateTime(2026), local: false),
      ]);
      await db.importData(old);
      expect(await db.messages(), isEmpty);
      expect((await db.categories()).single.name, 'Netflix');
      expect((await db.categories()).single.once, false);
    },
  );

  test('a failed backup stops log out unless the user accepts', () async {
    await addData();
    await signUp();
    cloud.offline = true;
    await expectLater(account().logOut(), throwsException);
    expect(await phone.read(accountProvider.future), mail);
    expect(await db.getAllowance(), 25000);
    await account().logOut(discard: true);
    expect(await db.getAllowance(), 0);
    expect(await phone.read(accountProvider.future), isNull);
  });

  test('logging in never overwrites data already on the phone', () async {
    await addData();
    await signUp();
    await newPhone();
    await db.setAllowance(9000);
    await db.setOnboarded();
    await account().logIn(mail, pass);
    expect(await db.getAllowance(), 9000);
  });

  test('name from email', () {
    expect(nameFromEmail('bilal899@example.com'), 'Bilal');
    expect(nameFromEmail('a.khan@x.com'), 'Khan');
    expect(nameFromEmail('ali_raza@x.com'), 'Ali');
    expect(nameFromEmail('12345@x.com'), isNull);
    expect(nameFromEmail(null), isNull);
  });

  test('nickname: email name by default, saved with the account', () async {
    await signUp();
    phone.listen(displayNameProvider, (_, _) {});
    await phone.read(nicknameProvider.future);
    expect(phone.read(displayNameProvider), 'Ali');
    await addData();
    expect(await account().setNickname(' Boss '), isTrue);
    await phone.read(nicknameProvider.future);
    expect(phone.read(displayNameProvider), 'Boss');

    await newPhone();
    expect(await db.getNickname(), isNull);
    await account().logIn(mail, pass);
    expect(await db.getNickname(), 'Boss');
    await account().setNickname('');
    expect(await db.getNickname(), isNull);
  });

  test('nickname is kept on the phone when the backup fails', () async {
    await addData();
    await signUp();
    cloud.offline = true;
    expect(await account().setNickname('Boss'), isFalse);
    expect(await db.getNickname(), 'Boss');
  });

  test('clear phone wipes everything local but keeps the backup', () async {
    await addData();
    await signUp();
    await db.setSetting('bot_consent', '1');
    phone.listen(botConsentProvider, (_, _) {});
    await account().clearPhone();
    expect(cancelled, [1]);
    expect(await db.reminders(), isEmpty);
    expect(await db.categories(), isEmpty);
    expect(await db.isOnboarded(), isFalse);
    expect(await db.getSetting('backup_key'), isNull);
    expect(await phone.read(botConsentProvider.future), isNull);
    expect(await phone.read(accountProvider.future), isNull);
    expect(cloud.payload, isNotNull);
  });

  test('a damaged backup changes nothing on the phone', () async {
    await addData();
    final bad =
        jsonDecode(jsonEncode(await db.exportData())) as Map<String, Object?>;
    (bad['categories'] as List).first['monthly_cost'] = -5;
    await expectLater(db.importData(bad), throwsA(isA<DatabaseException>()));
    expect((await db.categories()).single.monthlyCost, 1100);
    expect(await db.getAllowance(), 25000);
    expect((await db.reminders()).length, 1);
    await expectLater(db.importData({'v': 2}), throwsFormatException);
  });

  testWidgets('backup card shows when logged out and not dismissed', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cloudProvider.overrideWithValue(cloud),
          backupCardHiddenProvider.overrideWith((ref) async => false),
        ],
        child: MaterialApp(
          home: Scaffold(body: ListView(children: const [BackupCard()])),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Wanna save all this?'), findsOneWidget);
  });

  testWidgets('log out button returns to the first page', (t) async {
    final account = _StubAccount();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cloudProvider.overrideWithValue(cloud),
          accountProvider.overrideWith(() => account),
          backupTimeProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => openAccount(c),
              child: const Text('first page'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('first page'));
    await t.pumpAndSettle();
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    await t.tap(find.text('Log out').last); // confirm
    await t.pumpAndSettle();
    // Backup failed: cancelling keeps the user logged in.
    expect(find.text('Latest changes are not backed up'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(account.out, isFalse);
    await t.tap(find.text('Log out'));
    await t.pumpAndSettle();
    await t.tap(find.text('Log out').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Log out anyway'));
    await t.pumpAndSettle();
    expect(account.out, isTrue);
    expect(find.text('first page'), findsOneWidget);
  });

  testWidgets('form validates, and fits 360 dp at 2x font', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          cloudProvider.overrideWithValue(cloud), // logged out
        ],
        child: const MaterialApp(home: AccountScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('email')), 'nope');
    await t.ensureVisible(find.byType(FilledButton));
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(find.text('Sahi email likho'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('password')), 'Chaigar7');
    await t.ensureVisible(find.byType(FilledButton));
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(
      find.text('Add 2 more characters and a special character like ! @ #.'),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });
}
