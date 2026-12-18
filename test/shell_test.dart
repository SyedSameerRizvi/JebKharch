import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jebkharch/app.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/providers/account_provider.dart';
import 'package:jebkharch/providers/categories_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/services/cloud.dart';

// sqflite does not run in `flutter test`, so every DB-backed provider is faked.
class _LoggedOut extends Fake implements Cloud {
  @override
  String? get email => null;
}

class _LoggedIn extends AccountNotifier {
  @override
  Future<String?> build() async => 'bilal899@example.com';
}

class _Cats extends CategoriesNotifier {
  _Cats(this.list);
  final List<Category> list;
  @override
  Future<List<Category>> build() async => list;
}

class _Allowance extends AllowanceNotifier {
  _Allowance(this.value);
  final int value;
  @override
  Future<int> build() async => value;
}

class _Reminders extends RemindersNotifier {
  @override
  Future<List<Reminder>> build() async => [];
}

Widget _app({
  bool onboarded = true,
  int allowance = 0,
  List<Category> cats = const [],
  Cloud? cloud,
  bool loggedIn = false,
}) => ProviderScope(
  overrides: [
    onboardedProvider.overrideWith((ref) async => onboarded),
    nicknameProvider.overrideWith((ref) async => null),
    categoriesProvider.overrideWith(() => _Cats(cats)),
    allowanceProvider.overrideWith(() => _Allowance(allowance)),
    remindersProvider.overrideWith(_Reminders.new),
    cloudProvider.overrideWithValue(cloud),
    if (loggedIn) accountProvider.overrideWith(_LoggedIn.new),
    backupCardHiddenProvider.overrideWith((ref) async => true),
  ],
  child: const JebKharchApp(),
);

void main() {
  testWidgets(
    'shell: 4 tabs, empty data does not crash, Ask the bot switches tab',
    (t) async {
      await t.pumpWidget(_app());
      await t.pumpAndSettle();
      for (final l in ['Home', 'Kharcha', 'Reminders', 'Jebby']) {
        expect(find.text(l), findsWidgets);
      }
      await t.scrollUntilVisible(
        find.text('Allowance set nahi hai'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Allowance set nahi hai'), findsWidgets);
      await t.scrollUntilVisible(
        find.text('Koi deadline nahi abhi. Chill 😌'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Koi deadline nahi abhi. Chill 😌'), findsOneWidget);

      await t.scrollUntilVisible(
        find.text('Jebby se poocho'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('Jebby se poocho'));
      await t.pumpAndSettle();
      expect(find.text('Ask Jebby'), findsOneWidget);
    },
  );

  testWidgets('every tab opens the account page', (t) async {
    await t.pumpWidget(_app(cloud: _LoggedOut()));
    await t.pumpAndSettle();
    for (final tab in ['Home', 'Kharcha', 'Reminders', 'Jebby']) {
      await t.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(tab),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Account').hitTestable());
      await t.pumpAndSettle();
      expect(find.text('Save your data'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
    }
  });

  testWidgets('home shows total, % and free money', (t) async {
    await t.pumpWidget(
      _app(
        allowance: 25000,
        cats: [
          Category(
            name: 'Netflix',
            monthlyCost: 5000,
            createdAt: DateTime(2026),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Rs 5,000 kharcha'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rs 5,000 kharcha'), findsOneWidget);
    expect(find.text('Rs 20,000 free'), findsOneWidget);
  });

  testWidgets('fresh phone: login first, setup after skipping', (t) async {
    await t.pumpWidget(_app(onboarded: false, cloud: _LoggedOut()));
    // Coins keep drifting on this page, so it never settles.
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    // The hello is playing: a tap skips it and presses nothing underneath.
    await t.tapAt(t.getCenter(find.text('Continue without an account')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Monthly allowance'), findsNothing);
    await t.tap(find.text('Continue without an account'));
    await t.pumpAndSettle();
    expect(find.text('Monthly allowance'), findsOneWidget);
    await t.tap(find.text('Already have an account? Log in'));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // Back for the second time: no long hello.
    await t.tap(find.text('New here? Sign up'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Save your data'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('login page is still with reduced motion, small and large text', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(_app(onboarded: false, cloud: _LoggedOut()));
    await t.pumpAndSettle(); // would time out if anything kept moving
    await t.tap(find.text('Continue without an account'));
    await t.pumpAndSettle();
    expect(find.text('Monthly allowance'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('logged in without data: setup offers the email name', (t) async {
    await t.pumpWidget(
      _app(onboarded: false, cloud: _LoggedOut(), loggedIn: true),
    );
    await t.pumpAndSettle();
    expect(find.text('Monthly allowance'), findsOneWidget);
    expect(find.text("Leave empty and we'll call you Bilal."), findsOneWidget);
    expect(find.text('Already have an account? Log in'), findsNothing);
  });

  testWidgets('Home and Bot greet with the email name', (t) async {
    await t.pumpWidget(_app(cloud: _LoggedOut(), loggedIn: true));
    await t.pumpAndSettle();
    expect(find.textContaining('alaikum Bilal'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Jebby se poocho'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Jebby se poocho'));
    await t.pumpAndSettle();
    expect(find.textContaining('alaikum Bilal'), findsOneWidget);
  });

  testWidgets('not onboarded shows allowance step and validates it', (t) async {
    await t.pumpWidget(_app(onboarded: false));
    await t.pumpAndSettle();
    expect(find.text('Monthly allowance'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Whole rupees only, e.g. 25000'), findsOneWidget);
  });

  testWidgets('home fits 360 dp wide with 2x font', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      _app(
        allowance: 25000,
        cats: [
          Category(
            name: 'Netflix',
            monthlyCost: 30000,
            createdAt: DateTime(2026),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
