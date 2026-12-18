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
  DateTime? time;
  bool failSetSecret = false;
  bool offline = false;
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
  Future<DateTime> upload(String p) async {
    if (offline) throw Exception('offline');
    payload = p;
    return time = (time ?? DateTime.utc(2026, 12, 19)).add(
      const Duration(minutes: 1),
    );
  }

  @override
  Future<DateTime?> backupTime() async => time;
  @override
  Future<({String payload, DateTime time})?> download() async =>
      payload == null ? null : (payload: payload!, time: time!);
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
    String? check(String p) => validateNewPassword(p, email: 'sameer9@x.com');
    for (final weak in [
      '', 'Ab1!', 'chai#garam7cup', 'CHAI#GARAM7CUP', 'Chai#GaramCup',
      'ChaiGaram7Cup', 'Chai Garam7Cup', // a space is not a special character
      'Password@123', 'P@ssw0rd#92x', 'Qwerty!9876', 'Chai#1234garam',
      'Pakistan#7786', 'Sameer9!chaiX', 'Aaaaaaaa1!',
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
    });
    expect(await db.getSetting('backup_key'), isNull);
    expect(cancelled, [1]);

    await account().logIn(mail, pass); // empty phone: comes back by itself
    expect(await db.getAllowance(), 30000);
    expect((await db.categories()).single.name, 'Netflix');
  });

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
    expect(nameFromEmail('sameer899@gmail.com'), 'Sameer');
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
