import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/db/database.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/providers/bot_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/screens/chat/budget_summary.dart';
import 'package:jebkharch/screens/chat/chat_screen.dart';
import 'package:jebkharch/services/bot_service.dart';
import 'package:jebkharch/theme.dart';
import 'package:material_ui/material_ui.dart';

class _Database extends AppDatabase {
  _Database({this.allowance = 25000});
  final int allowance;
  @override
  Future<int> getAllowance() async => allowance;

  @override
  Future<List<Category>> categories() async => [
    Category(name: 'Bykea', monthlyCost: 4000, createdAt: DateTime(2026)),
  ];

  @override
  Future<List<Reminder>> reminders() async => [];

  final settings = <String, String>{};
  @override
  Future<String?> getSetting(String key) async => settings[key];
  @override
  Future<void> setSetting(String key, String value) async =>
      settings[key] = value;
}

class _SlowBot extends BotService {
  _SlowBot({super.url = ''});

  final response = Completer<String>();
  final questions = <String>[];

  @override
  Future<String> reply(BotSnapshot snapshot, List<ChatMsg> history) {
    questions.add(history.last.content);
    return response.future;
  }
}

Future<_SlowBot> _open(
  WidgetTester tester, {
  double scale = 1,
  int allowance = 25000,
  String url = '',
}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final bot = _SlowBot(url: url);
  final db = _Database(allowance: allowance);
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
  testWidgets('nothing is sent online before the user agrees', (t) async {
    final bot = await _open(t, url: 'https://bot.test');
    Future<void> ask(String q) async {
      await t.enterText(find.byType(TextField), q);
      await t.pump();
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
    }

    await ask('Bykea rakhun?');
    expect(find.text('Use AI replies?'), findsOneWidget);
    expect(bot.questions, isEmpty);
    await t.tap(find.text('No, stay offline'));
    await t.pumpAndSettle();
    expect(bot.questions, isEmpty);
    expect(find.text('Bykea rakhun?'), findsOneWidget);
    expect(find.text('Offline mode'), findsOneWidget);

    await ask('Aur ab?'); // asked once, still offline
    expect(find.text('Use AI replies?'), findsNothing);
    expect(bot.questions, isEmpty);
  });

  testWidgets('agreeing sends the message', (t) async {
    final bot = await _open(t, url: 'https://bot.test');
    await t.enterText(find.byType(TextField), 'Bykea rakhun?');
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    await t.pumpAndSettle();
    await t.tap(find.text('Use AI'));
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(bot.questions, ['Bykea rakhun?']);
    bot.response.complete('Rakh le');
    await t.pumpAndSettle();
    expect(find.text('Rakh le'), findsOneWidget);
  });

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
}
