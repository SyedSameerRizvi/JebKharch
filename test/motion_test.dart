import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/bot/snapshot.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/providers/account_provider.dart';
import 'package:jebkharch/providers/categories_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/screens/shell.dart';
import 'package:jebkharch/theme.dart';
import 'package:jebkharch/widgets/motion.dart';
import 'package:jebkharch/widgets/pocket.dart';
import 'package:material_ui/material_ui.dart';

class _Cats extends CategoriesNotifier {
  _Cats(this.list);
  List<Category> list;
  @override
  Future<List<Category>> build() async => list;
  @override
  Future<void> save(Category c) async =>
      state = AsyncData(list = [...list.where((o) => o.id != c.id), c]);
  @override
  Future<void> delete(Category c) async =>
      state = AsyncData(list = [...list.where((o) => o.id != c.id)]);
}

class _Allowance extends AllowanceNotifier {
  @override
  Future<int> build() async => 25000;
}

class _Reminders extends RemindersNotifier {
  _Reminders(this.list);
  List<Reminder> list;
  @override
  Future<List<Reminder>> build() async => list;
  @override
  Future<void> setDone(Reminder r, bool done) async => state = AsyncData(
    list = [for (final o in list) o.id == r.id ? o.copyWith(done: done) : o],
  );
}

Category cat(int id, {int cost = 100, String? name}) => Category(
  id: id,
  name: name ?? 'Cost $id',
  monthlyCost: cost,
  createdAt: DateTime(2026),
);

Reminder rem(int id, String title, {int days = 3}) => Reminder(
  id: id,
  title: title,
  dueAt: DateTime.now().add(Duration(days: days)),
);

Future<void> open(
  WidgetTester t,
  String tab, {
  List<Category> cats = const [],
  List<Reminder> reminders = const [],
  bool still = false,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        nicknameProvider.overrideWith((ref) async => null),
        categoriesProvider.overrideWith(() => _Cats(cats)),
        allowanceProvider.overrideWith(_Allowance.new),
        remindersProvider.overrideWith(() => _Reminders(reminders)),
        cloudProvider.overrideWithValue(null),
      ],
      child: MaterialApp(
        theme: appTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: const Shell(),
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)),
  );
  await t.pumpAndSettle();
}

void smallLargeText(WidgetTester t) {
  t.view.physicalSize = const Size(360, 740);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('coins fly only when free money changes, never with reduced '
      'motion', (t) async {
    for (final still in [false, true]) {
      Widget at(int allowance) => MaterialApp(
        theme: appTheme,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: PocketGauge(
            snapshot: buildSnapshot(
              allowance: allowance,
              categories: const [],
              now: DateTime(2026, 12, 18),
            ),
          ),
        ),
      );
      await t.pumpWidget(at(20000));
      await t.pumpAndSettle();
      await t.pumpWidget(at(15000));
      await t.pump(const Duration(milliseconds: 16));
      expect(t.hasRunningAnimations, !still);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }
    await t.pumpWidget(const SizedBox());
  });

  for (final still in [false, true]) {
    testWidgets('a slip is deleted from its form (still: $still)', (t) async {
      await open(
        t,
        'Kharcha',
        still: still,
        cats: [
          cat(1, cost: 5000, name: 'Petrol'),
          cat(2, name: 'Canteen'),
        ],
      );
      await t.tap(find.text('Petrol').hitTestable());
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Delete kharcha'));
      await t.tap(find.text('Delete kharcha'));
      await t.pumpAndSettle();
      await t.tap(find.text('Delete'));
      await t.pumpAndSettle();
      expect(find.text('Petrol').hitTestable(), findsNothing);
      expect(find.text('Canteen').hitTestable(), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('a ticked reminder moves down (still: $still)', (t) async {
      await open(
        t,
        'Reminders',
        still: still,
        reminders: [rem(1, 'First'), rem(2, 'Second', days: 5)],
      );
      await t.tap(find.byTooltip('Mark First done'));
      await t.pump(const Duration(milliseconds: 50));
      await t.pumpAndSettle();
      final first = find.byTooltip('Mark First not done');
      expect(
        t.getTopLeft(first).dy,
        greaterThan(t.getTopLeft(find.byTooltip('Mark Second done')).dy),
      );
      await t.tap(first);
      await t.pumpAndSettle();
      expect(find.byTooltip('Mark First done'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('changes during a row animation keep the list right', (t) async {
    t.view.physicalSize = const Size(800, 1400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await open(t, 'Kharcha', cats: [cat(1), cat(2), cat(3)]);
    final notes = ProviderScope.containerOf(t.element(find.byType(Shell)))
        .read(categoriesProvider.notifier);
    Future<void> step() => t.pump(const Duration(milliseconds: 60));
    await notes.delete(cat(2));
    await step();
    await notes.save(cat(4, cost: 900));
    await step();
    await step();
    await notes.delete(cat(4)); // leaves while still opening
    await notes.save(cat(2)); // back while the old row is still closing
    await step();
    await t.pumpAndSettle();
    expect(find.text('Cost 4'), findsNothing);
    for (final i in [1, 2, 3]) {
      expect(find.text('Cost $i'), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('30 costs scroll, biggest first', (t) async {
    await open(
      t,
      'Kharcha',
      cats: [for (var i = 1; i <= 30; i++) cat(i, cost: i)],
    );
    expect(find.text('Cost 30'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Cost 1'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(AnimatedRows<Category>),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Kharcha fits 360 dp with 2x text', (t) async {
    smallLargeText(t);
    await open(
      t,
      'Kharcha',
      cats: [
        cat(1, cost: 1000000, name: 'A very long cost name for a phone'),
        cat(2),
      ],
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Reminders fits 360 dp with 2x text', (t) async {
    smallLargeText(t);
    await open(
      t,
      'Reminders',
      reminders: [rem(1, 'A very long assignment title for a phone', days: 99)],
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('the pocket can be poked, blinks, and comes to rest', (t) async {
    await open(t, 'Reminders');
    await t.tap(find.byType(Pocket).hitTestable().first);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
