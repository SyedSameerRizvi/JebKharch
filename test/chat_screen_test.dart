import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/db/database.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/chat_entry.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/providers/bot_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/screens/chat/budget_summary.dart';
import 'package:jebkharch/screens/chat/chat_screen.dart';
import 'package:jebkharch/services/bot_service.dart';
import 'package:jebkharch/theme.dart';
import 'package:material_ui/material_ui.dart';

class _Database extends AppDatabase {
  _Database({
    this.allowance = 25000,
    List<ChatEntry>? saved,
    this.broken = false,
    int bykea = 4000,
  }) : saved = saved ?? [],
       cats = [
         Category(
           id: 1,
           name: 'Bykea',
           monthlyCost: bykea,
           createdAt: DateTime(2026),
         ),
       ];
  final int allowance;
  final List<ChatEntry> saved;
  final bool broken;
  final List<Category> cats;
  @override
  Future<int> getAllowance() async => allowance;

  @override
  Future<List<Category>> categories() async => [...cats];

  @override
  Future<void> updateCategory(Category c) async =>
      cats[cats.indexWhere((x) => x.id == c.id)] = c;

  @override
  Future<Category> insertCategory(Category c) async {
    final saved = c.copyWith(id: cats.length + 1);
    cats.add(saved);
    return saved;
  }

  @override
  Future<List<Reminder>> reminders() async =>
      broken ? throw Exception('db') : [];

  @override
  Future<List<ChatEntry>> messages() async => [...saved];

  @override
  Future<void> insertMessage(String role, String content, DateTime now) async =>
      saved.add((role: role, content: content, createdAt: now));

  @override
  Future<void> clearMessages() async => saved.clear();
}

class _SlowBot extends BotService {
  _SlowBot() : super(url: '');

  final response = Completer<String>();
  final questions = <String>[];
  List<ChatMsg> sent = [];

  @override
  Future<String> reply(BotSnapshot snapshot, List<ChatMsg> history) {
    sent = history;
    questions.add(history.last.content);
    return response.future;
  }
}

Future<_SlowBot> _open(
  WidgetTester tester, {
  double scale = 1,
  int allowance = 25000,
  _Database? database,
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bot = _SlowBot();
  final db = database ?? _Database(allowance: allowance);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        botServiceProvider.overrideWithValue(bot),
      ],
      child: MaterialApp(
        theme: appTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 800),
            textScaler: TextScaler.linear(scale),
          ),
          child: const ChatScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bot;
}

void main() {
  testWidgets('missing allowance opens Kharcha without sending a message', (
    tester,
  ) async {
    final bot = await _open(tester, allowance: 0);
    expect(find.text('Daily limit kya hai?'), findsNothing);
    await tester.tap(find.text('Set allowance in Kharcha'));
    await tester.pumpAndSettle();
    expect(find.text('Set allowance'), findsOneWidget);
    expect(bot.questions, isEmpty);
  });

  testWidgets('a suggested question keeps an unfinished draft', (tester) async {
    final bot = await _open(tester);
    await tester.enterText(find.byType(TextField), 'What about transport?');
    await tester.tap(find.text('Bykea rakhun ya chor dun?'));
    await tester.pump();
    expect(bot.questions, ['Bykea rakhun ya chor dun?']);
    expect(find.text('Thinking…'), findsOneWidget);
    bot.response.complete('Answer');
    await tester.pumpAndSettle();
    expect(find.text('What about transport?'), findsOneWidget);
    expect(find.text('Thinking…'), findsNothing);
  });

  testWidgets('daily limit is replaced by the shortfall or hidden when unset', (
    tester,
  ) async {
    for (final allowance in [0, 2500]) {
      final snapshot = BotSnapshot(
        allowance: allowance,
        categories: [
          Category(name: 'Bykea', monthlyCost: 4000, createdAt: DateTime(2026)),
        ],
        upcoming: const [],
        daysLeft: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: Scaffold(body: BudgetSummary(snapshot: snapshot)),
        ),
      );
      expect(find.text('Daily limit'), findsNothing);
      expect(
        find.text('Rs 1,500'),
        allowance == 0 ? findsNothing : findsOneWidget,
      );
      expect(
        find.text('Over allowance by'),
        allowance == 0 ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('keyboard send preserves the next draft while waiting', (
    tester,
  ) async {
    final bot = await _open(tester);
    final field = find.byType(TextField);
    await tester.enterText(field, '  First question  ');
    await tester.pump();
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    await tester.enterText(field, 'Second question');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(bot.questions, ['First question']);
    expect(tester.widget<TextField>(field).controller!.text, 'Second question');
    bot.response.complete('First reply');
    await tester.pumpAndSettle();
    expect(find.text('First reply'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, 'Second question');
  });

  testWidgets('whitespace does not start a conversation', (tester) async {
    final bot = await _open(tester);
    await tester.enterText(find.byType(TextField), '    ');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(bot.questions, isEmpty);
    expect(find.text('Daily limit kya hai?'), findsOneWidget);
  });

  testWidgets('offline budget and prompts work at 360 dp with large text', (
    tester,
  ) async {
    final bot = await _open(tester, scale: 1.6);
    expect(find.text('Offline mode'), findsOneWidget);
    final snapshot = await loadSnapshot(_Database());
    expect(find.textContaining(formatRs(snapshot.dailyLimit)), findsWidgets);
    expect(tester.takeException(), isNull);
    final prompt = find.text('Daily limit kya hai?');
    await tester.ensureVisible(prompt);
    await tester.pumpAndSettle();
    await tester.tap(prompt);
    await tester.pump();
    expect(bot.questions, ['Daily limit kya hai?']);
    bot.response.complete('Budget reply');
    await tester.pumpAndSettle();
    expect(find.text('Budget reply'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('add expense from chat', () {
    Future<void> ask(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(); // Send enables on the next frame.
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();
    }

    final confirm = find.widgetWithText(FilledButton, 'Confirm');
    final cancel = find.widgetWithText(TextButton, 'Cancel');

    testWidgets('adding to Bykea waits for Confirm, then saves', (
      tester,
    ) async {
      final db = _Database(bykea: 1200);
      final bot = await _open(tester, database: db);
      await ask(tester, 'bykea ma 500 mazeed add krde');
      expect(bot.questions, isEmpty);
      expect(confirm, findsOneWidget);
      expect(db.cats.single.monthlyCost, 1200);

      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(db.cats.single.monthlyCost, 1700);
      expect(find.textContaining('Done'), findsOneWidget);
      expect(confirm, findsNothing);
    });

    testWidgets('Cancel changes nothing', (tester) async {
      final db = _Database(bykea: 1200);
      final bot = await _open(tester, database: db);
      await ask(tester, 'bykea ma 500 mazeed add krde');
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(db.cats.single.monthlyCost, 1200);
      expect(confirm, findsNothing);
      expect(find.text('Theek hai, kuch change nahi kiya 👍'), findsOneWidget);
      expect(bot.questions, isEmpty);
    });

    testWidgets('a new kharcha is added on Confirm', (tester) async {
      final db = _Database();
      await _open(tester, database: db);
      await ask(tester, 'new kharcha add kro 2000 turf/football ka');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(db.cats, hasLength(2));
      expect(db.cats.last.monthlyCost, 2000);
    });

    testWidgets('a normal question still asks the bot, no card', (
      tester,
    ) async {
      final bot = await _open(tester);
      await tester.enterText(find.byType(TextField), 'Netflix chor dun?');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await tester.pump();
      expect(bot.questions, ['Netflix chor dun?']);
      bot.response.complete('Haan');
      await tester.pumpAndSettle();
      expect(confirm, findsNothing);
    });

    testWidgets('card fits at 360 dp with 2x text', (tester) async {
      await _open(tester, scale: 2, database: _Database(bykea: 1200));
      await ask(tester, 'bykea ma 500 mazeed add krde');
      expect(confirm, findsOneWidget);
      expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('saved chat history', () {
    test(
      'restored timestamps stay local and only ten messages reach the service',
      () async {
        final db = _Database(
          saved: [
            for (var i = 0; i < 12; i++)
              (
                role: i.isEven ? 'user' : 'assistant',
                content: 'm$i',
                createdAt: DateTime(2026, 12, 18),
              ),
          ],
        );
        final bot = _SlowBot()..response.complete('OK');
        final container = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            botServiceProvider.overrideWithValue(bot),
          ],
        );
        addTearDown(container.dispose);
        final chat = container.read(chatProvider.notifier);
        await Future<void>.delayed(Duration.zero);
        await chat.send('Daily limit?');
        expect(bot.sent, [
          for (var i = 3; i < 12; i++)
            (role: i.isEven ? 'user' : 'assistant', content: 'm$i'),
          (role: 'user', content: 'Daily limit?'),
        ]);
      },
    );

    testWidgets('one date label per local day in restored history', (
      tester,
    ) async {
      final today = DateTime.now();
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      final db = _Database(
        saved: [
          (
            role: 'assistant',
            content: 'Earlier',
            createdAt: DateTime(today.year - 2, 12, 18),
          ),
          (role: 'assistant', content: 'Yesterday', createdAt: yesterday),
          (role: 'user', content: 'Question', createdAt: today),
          (role: 'assistant', content: 'Today', createdAt: today),
        ],
      );
      await _open(tester, database: db);
      expect(find.text('Aaj'), findsOneWidget);
      expect(find.text('Kal'), findsOneWidget);
      expect(find.text('18 Dec ${today.year - 2}'), findsOneWidget);
    });

    testWidgets('large text clear dialog can be cancelled safely', (
      tester,
    ) async {
      final db = _Database(
        saved: [
          (role: 'assistant', content: 'Keep this', createdAt: DateTime.now()),
        ],
      );
      await _open(tester, database: db, scale: 2);
      await tester.tap(find.byTooltip('Clear chat'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(db.saved.single.content, 'Keep this');
    });

    testWidgets('shows on open, and clear wipes it after confirming', (
      tester,
    ) async {
      final db = _Database(
        saved: [
          (
            role: 'user',
            content: 'Netflix chor dun?',
            createdAt: DateTime.now(),
          ),
          (
            role: 'assistant',
            content: 'Haan bhai, Rs 1,100 bachenge',
            createdAt: DateTime.now(),
          ),
        ],
      );
      await _open(tester, database: db);
      expect(find.text('Netflix chor dun?'), findsOneWidget);
      expect(find.text('Haan bhai, Rs 1,100 bachenge'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(db.saved, hasLength(2));

      await tester.tap(find.byTooltip('Clear chat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(db.saved, isEmpty);
      expect(find.text('Netflix chor dun?'), findsNothing);
      expect(find.text('Daily limit kya hai?'), findsOneWidget);
    });

    test(
      'send saves both turns; a half-saved turn is dropped on load',
      () async {
        final db = _Database(
          saved: [
            (role: 'user', content: 'cut off', createdAt: DateTime.now()),
          ],
        );
        final bot = _SlowBot()..response.complete('Rs 650/day max');
        final c = ProviderContainer(
          overrides: [
            databaseProvider.overrideWithValue(db),
            botServiceProvider.overrideWithValue(bot),
          ],
        );
        addTearDown(c.dispose);
        c.read(chatProvider);
        await Future<void>.delayed(Duration.zero);
        expect(c.read(chatProvider), isEmpty);
        await c.read(chatProvider.notifier).send('Daily limit?');
        expect(
          db.saved.skip(1).map((m) => (role: m.role, content: m.content)),
          [
            (role: 'user', content: 'Daily limit?'),
            (role: 'assistant', content: 'Rs 650/day max'),
          ],
        );
      },
    );

    test('the data-load error reply is shown but not saved', () async {
      final db = _Database(broken: true);
      final c = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          botServiceProvider.overrideWithValue(_SlowBot()),
        ],
      );
      addTearDown(c.dispose);
      await c.read(chatProvider.notifier).send('hi');
      expect(c.read(chatProvider).last.content, startsWith('Uff'));
      expect(db.saved, isEmpty);
    });
  });
}
