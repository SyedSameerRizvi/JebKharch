import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jebkharch/bot/fallback.dart';
import 'package:jebkharch/bot/greetings.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/services/bot_service.dart';

void main() {
  final now = DateTime(2026, 12, 18, 12);
  final bykea = Category(
    id: 1,
    name: 'Bykea',
    monthlyCost: 1200,
    createdAt: DateTime(2026),
  );
  final netflix = Category(
    id: 2,
    name: 'Netflix',
    monthlyCost: 1200,
    createdAt: DateTime(2026),
  );
  final canteen = Category(
    id: 3,
    name: 'Canteen',
    monthlyCost: 500,
    createdAt: DateTime(2026),
  );

  BotSnapshot snap({
    int allowance = 25000,
    List<Category>? cats,
    List<Reminder> reminders = const [],
    DateTime? at,
  }) => buildSnapshot(
    allowance: allowance,
    categories: cats ?? [bykea, netflix],
    reminders: reminders,
    now: at ?? now,
  );

  group(
    'buildSnapshot (user example: Rs 25,000, Bykea 1200, Netflix 1200)',
    () {
      test('money math is done in Dart', () {
        final s = snap();
        expect(s.daysLeft, 14);
        expect(s.total, 2400);
        expect(s.free, 22600);
        expect(s.dailyLimit, 1614);
        expect(s.pctOf(s.total), 9);
        expect(s.dailyIfDropped(netflix), 1700);
        expect(s.overBy, 0);
      });

      test('categories sorted most expensive first', () {
        final s = snap(cats: [canteen, bykea]);
        expect(s.categories.map((c) => c.name), ['Bykea', 'Canteen']);
      });

      test('toJson has every key and never a reminder title', () {
        final j = snap(
          reminders: [
            Reminder(
              id: 1,
              title: 'Ammi hospital bill',
              dueAt: DateTime(2026, 12, 20, 23, 59),
            ),
          ],
        ).toJson();
        expect(
          j.keys,
          containsAll([
            'allowance',
            'categories',
            'total',
            'pct_of_allowance',
            'free',
            'over_budget_by',
            'days_left',
            'daily_limit',
            'upcoming',
          ]),
        );
        expect((j['categories'] as List).first, {
          'name': 'Bykea',
          'cost': 1200,
          'pct_of_allowance': 4,
          'daily_limit_if_dropped': 1700,
        });
        expect(j['upcoming'], [
          {'kind': 'assignment', 'due': '2026-12-20T23:59'},
        ]);
        expect(jsonEncode(j).contains('Ammi'), isFalse);
      });

      test('zero allowance: no pct, no daily limit', () {
        final s = snap(allowance: 0);
        expect(s.pctOf(s.total), isNull);
        expect(s.dailyLimit, 0);
      });

      test('over budget', () {
        final s = snap(allowance: 2000);
        expect(s.overBy, 400);
        expect(s.dailyLimit, 0);
      });

      test('last day of month counts today', () {
        expect(snap(at: DateTime(2026, 12, 31, 20)).daysLeft, 1);
      });

      test('negative allowance clamps to 0', () {
        expect(snap(allowance: -500).allowance, 0);
      });
    },
  );

  test('rs formats rupees', () {
    expect(formatRs(0), 'Rs 0');
    expect(formatRs(999), 'Rs 999');
    expect(formatRs(1100), 'Rs 1,100');
    expect(formatRs(1234567), 'Rs 1,234,567');
    expect(formatRs(-1100), '-Rs 1,100');
  });

  group('fallbackReply', () {
    test('uses the user\'s own category data', () {
      final r = fallbackReply(snap(), 'bykea ka kya karun?');
      expect(r, contains('Bykea'));
      expect(r, contains('Rs 1,200'));
      expect(r, contains('Rs 1,700/day'));
    });

    test('never sets reminders, points to the tab', () {
      expect(
        fallbackReply(snap(), 'kal 5 baje yaad dila dena'),
        contains('Reminders tab'),
      );
    });

    test('zero data does not crash', () {
      final r = fallbackReply(snap(allowance: 0, cats: const []), 'hi');
      expect(r, contains('jeb kharch'));
    });

    test('quotes the next deadline', () {
      final s = snap(
        reminders: [
          Reminder(id: 1, title: 'OS', dueAt: DateTime(2026, 12, 20, 23, 59)),
        ],
      );
      expect(
        fallbackReply(s, 'kya scene hai'),
        contains('Sun 20 Dec, 11:59 PM'),
      );
    });

    test('over budget', () {
      expect(
        fallbackReply(snap(allowance: 2000), 'kya scene hai'),
        contains('Rs 400 upar'),
      );
    });
  });

  group('greeting', () {
    test('no categories', () {
      expect(greeting(snap(cats: const [])), contains('Kharcha tab'));
    });
    test('no allowance', () {
      final g = greeting(snap(allowance: 0));
      expect(g, contains('Rs 2,400'));
      expect(g, contains('Allowance'));
    });
    test('normal', () {
      final g = greeting(snap());
      expect(g, contains('Rs 2,400'));
      expect(g, contains('9%'));
      expect(g, contains('Rs 1,614/day'));
    });
  });

  group('BotService', () {
    final s = snap();
    const hist = <ChatMsg>[(role: 'user', content: 'netflix chor dun?')];
    final fallback = fallbackReply(s, 'netflix chor dun?');

    test(
      'wire payload omits reminder titles and replies preserve UTF-8',
      () async {
        final budget = snap(
          reminders: [
            Reminder(
              id: 1,
              title: 'Private appointment',
              dueAt: DateTime(2026, 12, 19, 9),
            ),
          ],
        );
        late http.Request sent;
        const reply = 'جیب خرچ 👋';
        final bot = BotService(
          url: 'https://bot.test',
          client: MockClient((request) async {
            sent = request;
            return http.Response.bytes(
              utf8.encode(jsonEncode({'reply': reply})),
              200,
            );
          }),
        );
        expect(await bot.reply(budget, hist), reply);
        final payload = utf8.decode(sent.bodyBytes);
        expect(payload, isNot(contains('Private appointment')));
        expect(jsonDecode(payload)['snapshot']['upcoming'], [
          {'kind': 'assignment', 'due': '2026-12-19T09:00'},
        ]);
      },
    );

    test('no BOT_URL: offline fallback, no request', () async {
      var calls = 0;
      final bot = BotService(
        url: '',
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      expect(await bot.reply(s, hist), fallback);
      expect(calls, 0);
    });

    test(
      '200: returns proxy reply, sends snapshot + messages + token',
      () async {
        late http.Request sent;
        final bot = BotService(
          url: 'https://bot.test',
          token: 'tok',
          client: MockClient((req) async {
            sent = req;
            return http.Response('{"reply":"yo"}', 200);
          }),
        );
        expect(await bot.reply(s, hist), 'yo');
        expect(sent.url.toString(), 'https://bot.test/chat');
        expect(sent.headers['x-jeb-token'], 'tok');
        final body = jsonDecode(sent.body) as Map;
        expect((body['snapshot'] as Map)['total'], 2400);
        expect(body['messages'], [
          {'role': 'user', 'content': 'netflix chor dun?'},
        ]);
      },
    );

    test('500: fallback', () async {
      final bot = BotService(
        url: 'https://bot.test',
        client: MockClient((_) async => http.Response('oops', 500)),
      );
      expect(await bot.reply(s, hist), fallback);
    });

    test('network error: fallback', () async {
      final bot = BotService(
        url: 'https://bot.test',
        client: MockClient((_) async => throw Exception('offline')),
      );
      expect(await bot.reply(s, hist), fallback);
    });

    test('timeout: fallback', () async {
      final bot = BotService(
        url: 'https://bot.test',
        timeout: const Duration(milliseconds: 10),
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          return http.Response('{"reply":"late"}', 200);
        }),
      );
      expect(await bot.reply(s, hist), fallback);
    });

    test('sends only the last 10 messages', () async {
      late List messages;
      final bot = BotService(
        url: 'https://bot.test',
        client: MockClient((req) async {
          messages = (jsonDecode(req.body) as Map)['messages'] as List;
          return http.Response('{"reply":"ok"}', 200);
        }),
      );
      final long = <ChatMsg>[
        for (var i = 0; i < 12; i++)
          (role: i.isEven ? 'user' : 'assistant', content: 'm$i'),
      ];
      await bot.reply(s, long);
      expect(messages.length, 10);
      expect((messages.first as Map)['content'], 'm2');
    });
  });
}
