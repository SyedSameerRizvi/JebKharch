import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bot/actions.dart';
import '../bot/snapshot.dart';
import '../db/database.dart';
import '../models/category.dart';
import '../models/chat_entry.dart';
import '../services/bot_service.dart';
import 'categories_provider.dart';
import 'reminders_provider.dart';

final botServiceProvider = Provider<BotService>((ref) => BotService());

/// Reads the user's latest allowance, categories and reminders from SQLite.
/// Called before every message, so an edit in Kharcha shows up in the very
/// next reply: that is how the bot "learns" the user's costs.
Future<BotSnapshot> loadSnapshot(AppDatabase db) async => buildSnapshot(
  allowance: await db.getAllowance(),
  categories: await db.categories(),
  reminders: await db.reminders(),
  now: DateTime.now(),
);

/// For the greeting. Re-reads when the chat screen reopens.
final snapshotProvider = FutureProvider.autoDispose<BotSnapshot>((ref) {
  final sources = (
    ref.watch(allowanceProvider.future),
    ref.watch(categoriesProvider.future),
    ref.watch(remindersProvider.future),
  );
  return sources.wait.then(
    (values) => buildSnapshot(
      allowance: values.$1,
      categories: values.$2,
      reminders: values.$3,
      now: DateTime.now(),
    ),
  );
});

/// An add-expense request waiting for the user's Confirm/Cancel tap.
/// In memory only: a restart drops it (the proposal text stays in history).
final pendingActionProvider =
    NotifierProvider<PendingActionNotifier, ExpenseAction?>(
      PendingActionNotifier.new,
    );

class PendingActionNotifier extends Notifier<ExpenseAction?> {
  @override
  ExpenseAction? build() => null;

  void set(ExpenseAction? action) => state = action;
}

/// Chat history, saved on the phone only (SQLite `messages`) so past advice
/// shows again after a restart. The last message being the user's means a
/// reply is on its way.
final chatProvider = NotifierProvider<ChatNotifier, List<ChatEntry>>(
  ChatNotifier.new,
);

class ChatNotifier extends Notifier<List<ChatEntry>> {
  @override
  List<ChatEntry> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    try {
      final saved = await ref.read(databaseProvider).messages();
      // A turn cut off mid-save would leave the chat stuck "waiting".
      final stuck = saved.isNotEmpty && saved.last.role == 'user';
      state = [...stuck ? saved.take(saved.length - 1) : saved, ...state];
    } catch (_) {
      // No saved history; the chat still works in memory.
    }
  }

  bool get waiting => state.isNotEmpty && state.last.role == 'user';

  Future<void> send(String text) async {
    text = text.trim();
    if (text.isEmpty || waiting) return;
    // A stale proposal must not be confirmable after the chat moved on.
    final pending = ref.read(pendingActionProvider.notifier)..set(null);
    final sentAt = DateTime.now();
    state = [...state, (role: 'user', content: text, createdAt: sentAt)];
    final db = ref.read(databaseProvider);
    String reply;
    var save = true;
    try {
      final snap = await loadSnapshot(db);
      // "Bykea mein 500 add kar": handled here in Dart, never by the LLM.
      final action = parseExpenseAction(text, snap.categories);
      pending.set(action);
      reply =
          action?.proposal ??
          await ref.read(botServiceProvider).reply(snap, [
            for (final entry in state.skip(
              state.length > 10 ? state.length - 10 : 0,
            ))
              (role: entry.role, content: entry.content),
          ]);
    } catch (_) {
      reply = 'Uff, data load nahi hua 😵 Ek dafa phir try kar.';
      save = false;
    }
    final repliedAt = DateTime.now();
    state = [
      ...state,
      (role: 'assistant', content: reply, createdAt: repliedAt),
    ];
    if (!save) return;
    try {
      await db.insertMessage('user', text, sentAt);
      await db.insertMessage('assistant', reply, repliedAt);
    } catch (_) {
      // Saving failed; the reply is still shown.
    }
  }

  /// The only path that writes a kharcha from chat: the user's Confirm tap.
  Future<void> confirm() async {
    final pending = ref.read(pendingActionProvider.notifier);
    final action = ref.read(pendingActionProvider);
    if (action == null) return;
    pending.set(null);
    final db = ref.read(databaseProvider);
    String reply;
    try {
      final Category saved;
      switch (action) {
        case AddToCategory(:final cat, :final amount):
          // Re-read so an edit made in Kharcha meanwhile is not overwritten.
          final fresh = (await db.categories()).firstWhere(
            (c) => c.id == cat.id,
          );
          final cost = fresh.monthlyCost + amount;
          if (validateCost('$cost') != null) throw RangeError.value(cost);
          saved = fresh.copyWith(monthlyCost: cost);
        case NewCategory(:final name, :final amount):
          saved = Category(
            name: name,
            monthlyCost: amount,
            createdAt: DateTime.now(),
          );
      }
      await ref.read(categoriesProvider.notifier).save(saved);
      reply = doneLine(saved.name, saved.monthlyCost, await loadSnapshot(db));
    } catch (_) {
      reply = 'Save nahi hua 😵 Kharcha tab se try kar.';
    }
    await _say(reply);
  }

  Future<void> cancel() async {
    if (ref.read(pendingActionProvider) == null) return;
    ref.read(pendingActionProvider.notifier).set(null);
    await _say('Theek hai, kuch change nahi kiya 👍');
  }

  Future<void> _say(String reply) async {
    final repliedAt = DateTime.now();
    state = [
      ...state,
      (role: 'assistant', content: reply, createdAt: repliedAt),
    ];
    try {
      await ref
          .read(databaseProvider)
          .insertMessage('assistant', reply, repliedAt);
    } catch (_) {}
  }

  Future<void> clear() async {
    ref.read(pendingActionProvider.notifier).set(null);
    state = const [];
    try {
      await ref.read(databaseProvider).clearMessages();
    } catch (_) {}
  }
}
