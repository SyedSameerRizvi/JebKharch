import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/providers/categories_provider.dart';
import 'package:jebkharch/screens/categories/categories_screen.dart';
import 'package:jebkharch/screens/categories/category_form_screen.dart';
import 'package:jebkharch/theme.dart';
import 'package:jebkharch/widgets/cost_slip.dart';
import 'package:material_ui/material_ui.dart';

class _Categories extends CategoriesNotifier {
  @override
  Future<List<Category>> build() async => [
    for (final (i, n) in ['Petrol', 'Netflix'].indexed)
      Category(
        id: i + 1,
        name: n,
        monthlyCost: 2000 - i * 1000,
        createdAt: DateTime(2026),
      ),
  ];
}

class _Allowance extends AllowanceNotifier {
  @override
  Future<int> build() async => 5000;
}

void main() {
  Future<void> open(WidgetTester t, double scale) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith(_Categories.new),
          allowanceProvider.overrideWith(_Allowance.new),
        ],
        child: MaterialApp(theme: appTheme, home: const CategoriesScreen()),
      ),
    );
    await t.pumpAndSettle();
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('a new slip fills in live (x$scale)', (t) async {
      await open(t, scale);
      await t.tap(find.text('Jeb mein kharcha daalo'));
      await t.pumpAndSettle();
      Finder onSlip(String s) =>
          find.descendant(of: find.byType(CostSlip), matching: find.text(s));
      expect(onSlip('Naya kharcha'), findsOneWidget);
      await t.ensureVisible(find.textContaining('Spotify'));
      await t.tap(find.textContaining('Spotify'));
      await t.pumpAndSettle();
      expect(onSlip('Spotify'), findsOneWidget);
      expect(onSlip('Rs 350'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).at(1), '9000');
      await t.pumpAndSettle();
      // 5,000 - 3,000 - 9,000
      expect(onSlip('Budget Rs 7,000 se over'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('a tapped slip flies into its form and back', (t) async {
    await open(t, 1);
    t.view.physicalSize = const Size(400, 1000);
    await t.pumpAndSettle();
    await t.tap(find.text('Netflix'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 120));
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
    final form = find.byType(CategoryFormScreen);
    expect(form, findsOneWidget);
    final slip = t.widget<CostSlip>(
      find.descendant(of: form, matching: find.byType(CostSlip)),
    );
    expect((slip.heroTag, slip.index), (2, 1)); // same paper as in the list
    await t.pageBack();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Netflix'), findsOneWidget);
  });
}
