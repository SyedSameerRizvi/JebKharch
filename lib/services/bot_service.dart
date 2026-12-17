import 'dart:convert';

import 'package:http/http.dart' as http;

import '../bot/fallback.dart';
import '../bot/snapshot.dart';

typedef ChatMsg = ({String role, String content}); // role: user | assistant

/// Talks to the Worker proxy (AGENTS.md 7.3, 8). Any failure, timeout or
/// missing config falls back to the scripted reply: never throws.
/// Build with `--dart-define=BOT_URL=https://... --dart-define=BOT_TOKEN=...`;
/// without BOT_URL the bot runs fully offline.
class BotService {
  BotService({
    http.Client? client,
    this.url = const String.fromEnvironment('BOT_URL'),
    this.token = const String.fromEnvironment('BOT_TOKEN'),
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String url;
  final String token;
  final Duration timeout;

  Future<String> reply(BotSnapshot snapshot, List<ChatMsg> history) async {
    final last = history.isEmpty ? '' : history.last.content;
    if (url.isEmpty) return fallbackReply(snapshot, last);
    try {
      final recent = history.length > 10
          ? history.sublist(history.length - 10)
          : history;
      final res = await _client
          .post(
            Uri.parse('${url.replaceFirst(RegExp(r'/+$'), '')}/chat'),
            headers: {'content-type': 'application/json', 'x-jeb-token': token},
            body: jsonEncode({
              'snapshot': snapshot.toJson(),
              'messages': [
                for (final m in recent) {'role': m.role, 'content': m.content},
              ],
            }),
          )
          .timeout(timeout);
      if (res.statusCode == 200) {
        final reply = (jsonDecode(utf8.decode(res.bodyBytes)) as Map)['reply'];
        if (reply is String && reply.trim().isNotEmpty) return reply.trim();
      }
    } catch (_) {
      // Offline, timeout, bad JSON: the demo must never show an error.
    }
    return fallbackReply(snapshot, last);
  }
}
