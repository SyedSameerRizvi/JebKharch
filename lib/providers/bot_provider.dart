import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bot/actions.dart';
import '../bot/fallback.dart';
import '../bot/snapshot.dart';
import '../db/database.dart';
import '../models/category.dart';
import '../models/chat_entry.dart';
import '../services/bot_service.dart';
import 'categories_provider.dart';
import 'reminders_provider.dart' show databaseProvider;

final botServiceProvider = Provider<BotService>((ref) => BotService());

/// Whether the user allows online replies; null until asked. Off means nothing
/// is sent and the bot answers on the phone.
final botConsentProvider = AsyncNotifierProvider<BotConsent, bool?>(
  BotConsent.new,
);

class BotConsent extends AsyncNotifier<bool?> {
  // A yes counts only for the company named in the question. The old '1' was
  // for Groq, so it is asked again. Changing company: change this too.
  static const _company = 'openai';

  @override
  Future<bool?> build() async =>
      switch (await ref.read(databaseProvider).getSetting('bot_consent')) {
        _company => true,
        '0' => false,
        _ => null,
      };

  Future<void> set(bool on) async {
    await ref
        .read(databaseProvider)
        .setSetting('bot_consent', on ? _company : '0');
    state = AsyncData(on);
  }
}

/// Reads the user's latest allowance and categories from SQLite (never
/// reminders, AGENTS.md 3.9). Called before every message, so an edit in
/// Kharcha shows up in the very next reply: that is how the bot "learns" the
/// user's costs.
Future<BotSnapshot> loadSnapshot(AppDatabase db) async => buildSnapshot(
  allowance: await db.getAllowance(),
  categories: await db.categories(),
  now: DateTime.now(),
);

/// For the greeting. Re-reads when the chat screen reopens.
final snapshotProvider = FutureProvider.autoDispose<BotSnapshot>((ref) {
  final sources = (
    ref.watch(allowanceProvider.future),
    ref.watch(categoriesProvider.future),
  );
  return sources.wait.then(
    (values) => buildSnapshot(
      allowance: values.$1,
      categories: values.$2,
      now: DateTime.now(),
    ),
  );
});

/// An add-expense request waiting for the user's Confirm/Cancel tap.
/// In memory only: an unanswered proposal is never saved, so nothing stale
/// asks for confirmation after a restart.
final pendingActionProvider =
    NotifierProvider<PendingActionNotifier, ExpenseAction?>(
      PendingActionNotifier.new,
    );

class PendingActionNotifier extends Notifier<ExpenseAction?> {
  @override
  ExpenseAction? build() => null;

  void set(ExpenseAction? action) => state = action;
}

/// Online history: the last 10 non-local messages, role + content only.
List<ChatMsg> onlineHistory(List<ChatEntry> entries) {
  final online = [
    for (final e in entries)
      if (!e.local) (role: e.role, content: e.content),
  ];
  return online.length > 10 ? online.sublist(online.length - 10) : online;
}

/// Chat history, saved on the phone only (SQLite `messages`) so past advice
/// shows again after a restart. The last message being the user's means a
/// reply is on its way.
final chatProvider = NotifierProvider<ChatNotifier, List<ChatEntry>>(
  ChatNotifier.new,
);

class ChatNotifier extends Notifier<List<ChatEntry>> {
  /// Bumped by clear(): loads and replies started before it are dropped.
  var _gen = 0;

  /// History writes and deletes run one at a time, in order.
  Future<void> _io = Future.value();

  /// The unsaved add-expense turn (command + proposals), saved with its
  /// Confirm/Cancel result as one local turn.
  var _actionTurn = <ChatEntry>[];

  @override
  List<ChatEntry> build() {
    _load();
    return const [];
  }

  AppDatabase get _db => ref.read(databaseProvider);

  Future<T> _serial<T>(Future<T> Function() task) {
    final result = _io.then((_) => task());
    _io = result.then((_) {}, onError: (_) {});
    return result;
  }

  bool _stale(int gen) => !ref.mounted || gen != _gen;

  void _append(List<ChatEntry> entries) {
    final next = [...state, ...entries];
    state = next.length > AppDatabase.maxMessages
        ? next.sublist(next.length - AppDatabase.maxMessages)
        : next;
  }

  ChatEntry _entry(String role, String content, {bool local = false}) =>
      (role: role, content: content, createdAt: DateTime.now(), local: local);

  Future<void> _load() async {
    final gen = _gen;
    try {
      final saved = await _serial(_db.messages);
      if (_stale(gen)) return;
      // Turns are saved whole, but an old cut-off row must not leave the
      // chat stuck "waiting".
      final stuck = saved.isNotEmpty && saved.last.role == 'user';
      final merged = [
        ...stuck ? saved.take(saved.length - 1) : saved,
        ...state,
      ];
      state = merged.length > AppDatabase.maxMessages
          ? merged.sublist(merged.length - AppDatabase.maxMessages)
          : merged;
    } catch (_) {
      // No saved history; the chat still works in memory.
    }
  }

  bool get waiting => state.isNotEmpty && state.last.role == 'user';

  Future<void> _save(List<ChatEntry> turn) async {
    try {
      await _serial(() => _db.insertMessages(turn));
    } catch (_) {
      // Saving failed; the messages are still shown.
    }
  }

  Future<void> send(String text) async {
    text = text.trim();
    if (text.isEmpty || waiting) return;
    final gen = _gen;
    // A stale proposal must not be confirmable after the chat moved on.
    ref.read(pendingActionProvider.notifier).set(null);
    _actionTurn = [];
    final question = _entry('user', text);
    _append([question]);
    String reply;
    ExpenseAction? action;
    try {
      final snap = await loadSnapshot(_db);
      // "Bykea mein 500 add kar": handled here in Dart, never by the LLM.
      action = parseExpenseAction(text, snap.categories);
      if (action != null) {
        reply = action.proposal;
      } else {
        final bot = ref.read(botServiceProvider);
        // The privacy gate: no consent, nothing leaves the phone.
        final allowed =
            bot.url.isEmpty ||
            await ref.read(botConsentProvider.future) == true;
        reply = allowed
            ? await bot.reply(snap, onlineHistory(state))
            : fallbackReply(snap, text);
      }
    } catch (_) {
      if (_stale(gen)) return;
      // Shown, never saved or sent.
      _append([
        _entry(
          'assistant',
          'Uff, data load nahi hua 😵 Ek dafa phir try kar.',
          local: true,
        ),
      ]);
      return;
    }
    // Cleared or logged out while waiting: this reply belongs to nobody now.
    if (_stale(gen)) return;
    if (action != null) {
      // Local turn: never sent online, saved only once it is resolved.
      final local = <ChatEntry>[
        (
          role: 'user',
          content: text,
          createdAt: question.createdAt,
          local: true,
        ),
        _entry('assistant', reply, local: true),
      ];
      state = [...state.sublist(0, state.length - 1), ...local];
      _actionTurn = local;
      ref.read(pendingActionProvider.notifier).set(action);
      return;
    }
    final answer = _entry('assistant', reply);
    _append([answer]);
    await _save([question, answer]);
  }

  /// The only path that writes a kharcha from chat: the user's Confirm tap.
  Future<void> confirm() async {
    final action = ref.read(pendingActionProvider);
    if (action == null) return;
    final gen = _gen;
    ref.read(pendingActionProvider.notifier).set(null);
    String reply;
    try {
      final Category saved;
      switch (action) {
        case AddToCategory(:final cat, :final amount):
          final fresh = (await _db.categories()).firstWhere(
            (c) => c.id == cat.id,
          );
          if (fresh.monthlyCost != cat.monthlyCost) {
            // Changed in Kharcha while the card was open: ask again with the
            // real numbers instead of saving a total the user never saw.
            if (_stale(gen)) return;
            final again = AddToCategory(fresh, amount);
            final ask = _entry('assistant', again.proposal, local: true);
            _append([ask]);
            _actionTurn = [..._actionTurn, ask];
            ref.read(pendingActionProvider.notifier).set(again);
            return;
          }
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
      reply = doneLine(
        saved.name,
        saved.monthlyCost,
        await loadSnapshot(_db),
        once: saved.once,
      );
    } catch (_) {
      reply = 'Save nahi hua 😵 Kharcha tab se try kar.';
    }
    await _resolve(reply, gen);
  }

  Future<void> cancel() async {
    if (ref.read(pendingActionProvider) == null) return;
    ref.read(pendingActionProvider.notifier).set(null);
    await _resolve('Theek hai, kuch change nahi kiya 👍', _gen);
  }

  /// Ends an add-expense turn: shows [reply] and saves the whole local turn.
  Future<void> _resolve(String reply, int gen) async {
    if (_stale(gen)) return;
    final result = _entry('assistant', reply, local: true);
    _append([result]);
    final turn = [..._actionTurn, result];
    _actionTurn = [];
    await _save(turn);
  }

  /// Deletes the saved chat. The screen only empties once the delete worked.
  Future<void> clear() async {
    ref.read(pendingActionProvider.notifier).set(null);
    _actionTurn = [];
    _gen++;
    try {
      await _serial(_db.clearMessages);
      if (!ref.mounted) return;
      state = const [];
    } catch (_) {
      if (!ref.mounted) return;
      _append([
        _entry(
          'assistant',
          'Chat clear nahi hui 😵 Dobara try kar.',
          local: true,
        ),
      ]);
    }
  }
}
