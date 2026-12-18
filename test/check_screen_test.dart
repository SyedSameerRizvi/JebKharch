import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/actions.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/providers/bot_provider.dart';
import 'package:jebkharch/screens/home/check_screen.dart';
import 'package:jebkharch/screens/shell.dart';
import 'package:jebkharch/theme.dart';
import 'package:material_ui/material_ui.dart';

Category _cat(int id, String name, int cost) =>
    Category(id: id, name: name, monthlyCost: cost, createdAt: DateTime(2026));

BotSnapshot _snap([int allowance = 20000]) => BotSnapshot(
  allowance: allowance,
  daysLeft: 10,
  categories: [_cat(1, 'Bykea', 4000), _cat(2, 'Netflix', 1000)],
);

void main() {
  testWidgets('pasted invalid prices are preserved and cannot be sent', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 1800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [snapshotProvider.overrideWithValue(AsyncData(_snap()))],
        child: MaterialApp(theme: appTheme, home: const CheckScreen()),
      ),
    );
    await t.pumpAndSettle();
    for (final invalid in ['-500', '12.50', '1000001', 'abc']) {
      await t.enterText(find.byType(TextField), invalid);
      await t.pumpAndSettle();
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        invalid,
      );
      expect(find.text(validateCost(invalid)!), findsOneWidget);
      await t.ensureVisible(find.text('Jebby se poocho'));
      final ask = t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Jebby se poocho'),
      );
      expect(ask.onPressed, isNull);
      expect(
        t
            .widget<ActionChip>(find.widgetWithText(ActionChip, '+Rs 500'))
            .onPressed,
        isNull,
      );
      await t.ensureVisible(find.byType(TextField));
    }
    await t.enterText(find.byType(TextField), '0');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Jebby se poocho'));
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Jebby se poocho'),
          )
          .onPressed,
      isNull,
    );
    await t.ensureVisible(find.byType(TextField));
    await t.enterText(find.byType(TextField), '500');
    await t.pumpAndSettle();
    expect(find.text('Ho jayega, roz Rs 50 kam'), findsOneWidget);
    await t.ensureVisible(find.text('Jebby se poocho'));
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Jebby se poocho'),
          )
          .onPressed,
      isNotNull,
    );
  });

  test('tryOut takes the price out and the dropped costs back', () {
    final s = _snap(); // free 15,000
    expect(s.tryOut().dailyLimit, 1500);
    expect(s.tryOut(price: 5000).dailyLimit, 1000);
    expect(s.tryOut(dropped: {2}).dailyLimit, 1600);
    expect(s.tryOut(price: 5000, dropped: {1, 2}).dailyLimit, 1500);
    expect(s.tryOut(price: 16000).overBy, 1000);
    expect(s.total, 5000); // the real one is untouched
  });

  test('verdicts', () {
    String v(BotSnapshot s, {int price = 0, Set<int?> drop = const {}}) =>
        checkVerdict(s, s.tryOut(price: price, dropped: drop));
    expect(v(_snap()), contains('Price likho'));
    expect(v(_snap(), price: 5), contains('Rs 1 kam'));
    expect(v(_snap(), price: 5000), 'Ho jayega, roz Rs 500 kam');
    expect(v(_snap(), price: 10000), 'Soch lo, roz Rs 1,000 kam');
    expect(v(_snap(), price: 16000), contains('Rs 1,000 se over'));
    expect(v(_snap(), drop: {2}), 'W! Roz Rs 100 zyada');
    expect(v(_snap(4000), drop: {1}), contains('line pe'));
    expect(v(_snap(500), drop: {1}), contains('abhi bhi Rs 500 over'));
    expect(v(_snap(4000), price: 500), contains('ab Rs 1,500'));
  });

  test('the question is never taken for "add an expense"', () {
    final s = _snap();
    for (final after in [
      (5000, s.tryOut(price: 5000)),
      (0, s.tryOut(dropped: {1, 2})),
      (5000, s.tryOut(price: 5000, dropped: {2})),
    ]) {
      final q = checkQuestion(s, after.$2, after.$1);
      expect(parseExpenseAction(q, s.categories), isNull, reason: q);
      expect(q.length, lessThan(500));
    }
    expect(
      checkQuestion(s, s.tryOut(price: 5000, dropped: {2}), 5000),
      'Agar Rs 5,000 ki cheez loon aur Netflix chhor dun to roz ka limit '
      'Rs 1,100 hoga. Theek hai?',
    );
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('price and slips move the limit, Jebby gets asked (x$scale)', (
      t,
    ) async {
      t.view.physicalSize = const Size(360, 1600);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pumpWidget(
        ProviderScope(
          overrides: [snapshotProvider.overrideWithValue(AsyncData(_snap()))],
          child: MaterialApp(
            theme: appTheme,
            home: Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.of(c).push(
                  MaterialPageRoute<void>(builder: (_) => const CheckScreen()),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      final ref = ProviderScope.containerOf(t.element(find.text('open')));
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '4000');
      await t.tap(find.text('+Rs 1,000'));
      await t.pumpAndSettle();
      expect(find.text('Rs 1,000'), findsWidgets);
      expect(find.text('Ho jayega, roz Rs 500 kam'), findsOneWidget);
      await t.ensureVisible(find.textContaining('Bykea'));
      await t.tap(find.textContaining('Bykea'));
      await t.pumpAndSettle();
      expect(find.text('Ho jayega, roz Rs 100 kam'), findsOneWidget);
      await t.ensureVisible(find.text('Jebby se poocho'));
      await t.tap(find.text('Jebby se poocho'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(CheckScreen), findsNothing);
      expect(ref.read(tabProvider), botTab);
      expect(ref.read(askProvider), contains('Bykea chhor dun'));
    });
  }
}
