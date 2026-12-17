import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/reminder.dart';

/// One SQLite file on the phone. Creates the full schema from AGENTS.md 6 so
/// the categories/settings owners don't need a migration. Queries for those
/// tables belong to their owners; this file only has the reminders queries.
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

  // Read-only queries the bot needs. Writes belong to the Categories /
  // onboarding owners.

  Future<List<Category>> categories() async =>
      (await (await db).query('categories', orderBy: 'monthly_cost DESC'))
          .map(Category.fromMap)
          .toList();

  Future<String?> setting(String key) async {
    final rows = await (await db).query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  /// Monthly allowance in PKR; 0 if onboarding hasn't saved one yet.
  Future<int> allowance() async =>
      int.tryParse(await setting('allowance') ?? '') ?? 0;
}
