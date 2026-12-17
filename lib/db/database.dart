import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/reminder.dart';

/// One SQLite file on the phone. Creates the full schema from AGENTS.md 6 so
/// no table needs a migration. Queries for reminders, categories, settings.
class AppDatabase {
  AppDatabase();

  Future<Database>? _db;
  Future<Database> get db => _db ??= _open();

  Future<Database> _open() async => openDatabase(
    '${await getDatabasesPath()}/jebkharch.db',
    version: 1,
    onCreate: (db, _) async {
      await db.execute(
        'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      await db.execute('''
        CREATE TABLE categories (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          monthly_cost INTEGER NOT NULL CHECK (monthly_cost >= 0),
          emoji TEXT,
          created_at INTEGER NOT NULL
        )''');
      await db.execute('''
        CREATE TABLE reminders (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          kind TEXT NOT NULL DEFAULT 'assignment',
          due_at INTEGER NOT NULL,
          remind_before_min INTEGER NOT NULL DEFAULT 1440,
          done INTEGER NOT NULL DEFAULT 0
        )''');
    },
  );

  Future<List<Reminder>> reminders() async =>
      (await (await db).query('reminders', orderBy: 'due_at'))
          .map(Reminder.fromMap)
          .toList();

  /// Returns the reminder with its new id.
  Future<Reminder> insertReminder(Reminder r) async {
    final id = await (await db).insert('reminders', r.toMap()..remove('id'));
    return r.copyWith(id: id);
  }

  Future<void> updateReminder(Reminder r) async => (await db).update(
    'reminders',
    r.toMap(),
    where: 'id = ?',
    whereArgs: [r.id],
  );

  Future<void> deleteReminder(int id) async =>
      (await db).delete('reminders', where: 'id = ?', whereArgs: [id]);

  // Categories (7.1)
  Future<List<Category>> categories() async =>
      (await (await db).query('categories', orderBy: 'created_at'))
          .map(Category.fromMap)
          .toList();

  /// Returns the category with its new id.
  Future<Category> insertCategory(Category c) async {
    final id = await (await db).insert('categories', c.toMap()..remove('id'));
    return c.copyWith(id: id);
  }

  Future<void> updateCategory(Category c) async => (await db).update(
    'categories',
    c.toMap(),
    where: 'id = ?',
    whereArgs: [c.id],
  );

  Future<void> deleteCategory(int id) async =>
      (await db).delete('categories', where: 'id = ?', whereArgs: [id]);

  // Settings: keys allowance, nickname, onboarded (AGENTS.md 6)
  Future<String?> getSetting(String key) async {
    final rows = await (await db).query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async => (await db).insert(
    'settings',
    {'key': key, 'value': value},
    conflictAlgorithm: ConflictAlgorithm.replace,
  );

  /// Monthly allowance in PKR; 0 when not set yet.
  Future<int> getAllowance() async =>
      int.tryParse(await getSetting('allowance') ?? '') ?? 0;

  Future<void> setAllowance(int pkr) => setSetting('allowance', '$pkr');

  Future<bool> isOnboarded() async => await getSetting('onboarded') == '1';

  Future<void> setOnboarded() => setSetting('onboarded', '1');

  Future<String?> getNickname() => getSetting('nickname');

  Future<void> setNickname(String name) => setSetting('nickname', name);
}
