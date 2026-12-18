import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/category.dart';
import 'package:jebkharch/providers/categories_provider.dart';
import 'package:jebkharch/screens/categories/categories_screen.dart';
import 'package:material_ui/material_ui.dart';

class _Categories extends CategoriesNotifier {
  @override
  Future<List<Category>> build() async => [];
}

class _Allowance extends AllowanceNotifier {
  @override
  Future<int> build() async => 25000;

  @override
  Future<void> set(int pkr) async => state = AsyncData(pkr);
}

void main() {
  testWidgets('Pasting invalid amounts never silently changes their value', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith(_Categories.new),
          allowanceProvider.overrideWith(_Allowance.new),
        ],
        child: const MaterialApp(home: CategoriesScreen()),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Edit allowance');
    final field = find.byType(TextFormField);
    await tester.enterText(field, '12.50');
    await tap('Save');
    expect(find.text('Whole rupees only, e.g. 25000'), findsOneWidget);
    await tester.enterText(field, '0');
    await tap('Save');
    expect(find.text('Rs 1 to Rs 1,000,000'), findsOneWidget);
    await tester.enterText(field, '24000');
    await tap('Save');
    expect(find.textContaining('Rs 24,000 allowance'), findsOneWidget);
    await tap('Jeb mein kharcha daalo');
    await tester.enterText(field.first, 'Netflix');
    await tester.enterText(field.at(1), '-500');
    await tap('Save');
    expect(find.text('Rs 0 to Rs 1,000,000'), findsOneWidget);
  });
}
