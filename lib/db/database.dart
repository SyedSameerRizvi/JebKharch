import 'package:sqflite/sqflite.dart';

import '../models/category.dart';
import '../models/chat_entry.dart';
import '../models/reminder.dart';

/// One SQLite file on the phone. Creates the full schema from AGENTS.md 6;
/// v2 adds the bot chat history. Queries for reminders, categories,
/// settings, messages.
class AppDatabase {
  AppDatabase();

  Future<Database>? _db;
  Future<Database> get db => _db ??= _open();

  /// Bot chat history (v2; v3 adds `local`). Stays on the phone; only the
  /// last 10 non-local messages are sent.
  static const _messagesTable = '''
    CREATE TABLE messages (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      role TEXT NOT NULL CHECK (role IN ('user','assistant')),
      content TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )''';
  static const _addLocal =
      'ALTER TABLE messages ADD COLUMN local INTEGER NOT NULL DEFAULT 0';
  static const _addOnce =
      'ALTER TABLE categories ADD COLUMN once INTEGER NOT NULL DEFAULT 0';
  static const maxMessages = 500;

  Future<Database> _open() async => openDatabase(
    '${await getDatabasesPath()}/jebkharch.db',
    version: 4,
    onUpgrade: (db, oldVersion, _) async {
      if (oldVersion < 2) await db.execute(_messagesTable);
      if (oldVersion < 3) await db.execute(_addLocal);
      if (oldVersion < 4) await db.execute(_addOnce);
    },
    onCreate: (db, _) async {
      await db.execute(_messagesTable);
      await db.execute(_addLocal);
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
      await db.execute(_addOnce);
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

  Future<List<Reminder>> reminders() async => (await (await db).query(
    'reminders',
    orderBy: 'due_at',
  )).map(Reminder.fromMap).toList();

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
  Future<List<Category>> categories() async => (await (await db).query(
    'categories',
    orderBy: 'created_at',
  )).map(Category.fromMap).toList();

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

  Future<void> deleteSetting(String key) async =>
      (await db).delete('settings', where: 'key = ?', whereArgs: [key]);

  // Account keys (backup_key, backup_seen...) must never go in here.
  static const _backedUpSettings = ['allowance', 'nickname', 'onboarded'];

  /// Everything a backup holds (AGENTS.md 7.4). New tables go here and in
  /// [importData].
  Future<Map<String, Object?>> exportData() async => {
    'v': 1,
    'settings': {for (final k in _backedUpSettings) k: ?await getSetting(k)},
    'categories': [for (final c in await categories()) c.toMap()],
    'reminders': [for (final r in await reminders()) r.toMap()],
    // Bot chat (AGENTS.md 7.3): newest 500, oldest first.
    'messages': [
      for (final m in await messages())
        {
          'role': m.role,
          'content': m.content,
          'created_at': m.createdAt.millisecondsSinceEpoch,
          'local': m.local ? 1 : 0,
        },
    ],
  };

  /// Replaces all user data, or changes nothing if [data] is not valid.
  Future<void> importData(Map<String, Object?> data) async {
    if (data['v'] != 1) throw const FormatException('Unknown backup version');
    final settings = data['settings'] as Map;
    final cats = [
      for (final m in data['categories'] as List) Category.fromMap(m),
    ];
    final rems = [
      for (final m in data['reminders'] as List) Reminder.fromMap(m),
    ];
    // Backups made before chat history have no 'messages': restore none.
    final msgs = [
      for (final m in (data['messages'] as List?) ?? const [])
        {
          'role': m['role'] as String,
          'content': m['content'] as String,
          'created_at': m['created_at'] as int,
          'local': m['local'] == 1 ? 1 : 0,
        },
    ];
    await (await db).transaction((t) async {
      await t.delete('categories');
      await t.delete('reminders');
      await t.delete('messages');
      // The table's role CHECK rejects a bad row and rolls everything back.
      for (final m in msgs) {
        await t.insert('messages', m);
      }
      for (final k in _backedUpSettings) {
        await t.delete('settings', where: 'key = ?', whereArgs: [k]);
        final value = k == 'onboarded' ? '1' : settings[k] as String?;
        if (value != null) {
          await t.insert('settings', {'key': k, 'value': value});
        }
      }
      for (final c in cats) {
        await t.insert('categories', c.toMap());
      }
      for (final r in rems) {
        // A demo lead would fire 1 minute after the restore.
        final lead = r.remindBeforeMin == Reminder.demoLead
            ? 0
            : r.remindBeforeMin;
        await t.insert('reminders', r.copyWith(remindBeforeMin: lead).toMap());
      }
    });
  }

  /// Deletes everything on this phone. New tables go here too.
  Future<void> clearAll() async => (await db).transaction((t) async {
    for (final table in ['settings', 'categories', 'reminders', 'messages']) {
      await t.delete(table);
    }
  });

  /// Monthly allowance in PKR; 0 when not set yet.
  Future<int> getAllowance() async =>
      int.tryParse(await getSetting('allowance') ?? '') ?? 0;

  Future<void> setAllowance(int pkr) => setSetting('allowance', '$pkr');

  Future<bool> isOnboarded() async => await getSetting('onboarded') == '1';

  Future<void> setOnboarded() => setSetting('onboarded', '1');

  Future<String?> getNickname() => getSetting('nickname');

  Future<void> setNickname(String name) => setSetting('nickname', name);

  // Bot chat history, oldest first, capped at the newest [maxMessages].
  Future<List<ChatEntry>> messages() async =>
      (await (await db).query(
            'messages',
            orderBy: 'id DESC',
            limit: maxMessages,
          )).reversed
          .map(
            (m) => (
              role: m['role'] as String,
              content: m['content'] as String,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                m['created_at'] as int,
              ),
              local: m['local'] == 1,
            ),
          )
          .toList();

  /// Saves one whole chat turn atomically (all rows or none) and drops rows
  /// beyond the newest [maxMessages].
  Future<void> insertMessages(List<ChatEntry> turn) async =>
      (await db).transaction((t) async {
        for (final m in turn) {
          await t.insert('messages', {
            'role': m.role,
            'content': m.content,
            'created_at': m.createdAt.millisecondsSinceEpoch,
            'local': m.local ? 1 : 0,
          });
        }
        await t.delete(
          'messages',
          where: 'id NOT IN (SELECT id FROM messages ORDER BY id DESC LIMIT ?)',
          whereArgs: [maxMessages],
        );
      });

  Future<void> clearMessages() async => (await db).delete('messages');
}
