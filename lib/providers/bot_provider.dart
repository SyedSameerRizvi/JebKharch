import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bot/fallback.dart';
import '../bot/snapshot.dart';
import '../db/database.dart';
import '../services/bot_service.dart';
import 'categories_provider.dart';
import 'reminders_provider.dart';

final botServiceProvider = Provider<BotService>((ref) => BotService());

/// Whether the user allows online replies; null until asked. Off means nothing
/// is sent and the bot answers on the phone.
final botConsentProvider = AsyncNotifierProvider<BotConsent, bool?>(
  BotConsent.new,
);

class BotConsent extends AsyncNotifier<bool?> {
  @override
  Future<bool?> build() async =>
      switch (await ref.read(databaseProvider).getSetting('bot_consent')) {
        '1' => true,
        '0' => false,
        _ => null,
      };

  Future<void> set(bool on) async {
    await ref.read(databaseProvider).setSetting('bot_consent', on ? '1' : '0');
    state = AsyncData(on);
  }
}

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

/// Chat history, in memory only (AGENTS.md 7.3). The last message being the
/// user's means a reply is on its way.
final chatProvider = NotifierProvider<ChatNotifier, List<ChatMsg>>(
  ChatNotifier.new,
);

class ChatNotifier extends Notifier<List<ChatMsg>> {
  @override
  List<ChatMsg> build() => const [];

  bool get waiting => state.isNotEmpty && state.last.role == 'user';

  Future<void> send(String text) async {
    text = text.trim();
    if (text.isEmpty || waiting) return;
    state = [...state, (role: 'user', content: text)];
    String reply;
    try {
      final snap = await loadSnapshot(ref.read(databaseProvider));
      final bot = ref.read(botServiceProvider);
      // The privacy gate: no consent, nothing leaves the phone.
      final allowed =
          bot.url.isEmpty || await ref.read(botConsentProvider.future) == true;
      reply = allowed
          ? await bot.reply(snap, state)
          : fallbackReply(snap, text);
    } catch (_) {
      reply = 'Uff, data load nahi hua 😵 Ek dafa phir try kar.';
    }
    // Logged out while waiting: this reply belongs to the previous user.
    if (state.isEmpty) return;
    state = [...state, (role: 'assistant', content: reply)];
  }
}
