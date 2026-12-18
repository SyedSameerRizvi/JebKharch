import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jebkharch/theme.dart';

void main() {
  testWidgets('Dark theme renders amounts on narrow screens', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(
            body: Card(
              child: Column(
                children: [
                  Text('Rs 25,000', style: appTheme.textTheme.displaySmall),
                  Text('Rs 1,100', style: appTheme.textTheme.headlineMedium),
                  FilledButton(
                    onPressed: () {},
                    child: const Text('Ask the bot'),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: NavigationBar(
              destinations: [
                for (final label in ['Home', 'Kharcha', 'Reminders', 'Jebby'])
                  NavigationDestination(
                    icon: const Icon(Icons.home),
                    label: label,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(
      Theme.of(tester.element(find.byType(Card))).brightness,
      Brightness.light,
    );
    expect(tester.takeException(), isNull);
  });
}
