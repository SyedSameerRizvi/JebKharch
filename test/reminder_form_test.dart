import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/models/reminder.dart';
import 'package:jebkharch/screens/reminders/reminder_form_screen.dart';
import 'package:jebkharch/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('form fits 360 dp, words stay whole (x$scale)', (t) async {
      t.view.physicalSize = const Size(360, 1200);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final now = DateTime.now();
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: appTheme,
            home: ReminderFormScreen(day: now),
          ),
        ),
      );
      expect(t.takeException(), isNull);
      // Same height = "Assignment" is on one line, like "Bill".
      expect(
        t.getSize(find.text('Assignment')).height,
        t.getSize(find.text('Bill')).height,
      );
      // Due tonight: "1 day before" has passed and would never notify.
      expect(find.text(Reminder.leadLabels[1440]!), findsNothing);
    });
  }

  testWidgets('moving the due date to today picks a lead that still fires', (
    t,
  ) async {
    t.view.physicalSize = const Size(400, 1200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: appTheme, home: const ReminderFormScreen()),
      ),
    );
    await t.pumpAndSettle();
    final day = find.text(Reminder.leadLabels[1440]!);
    // Tomorrow 11:59 PM: a day before is tonight, still ahead.
    expect(day, findsOneWidget);
    await t.tap(find.byIcon(Icons.event_rounded));
    await t.pumpAndSettle();
    final now = DateTime.now();
    await t.tap(find.byTooltip('Switch to input'));
    await t.pumpAndSettle();
    await t.enterText(
      find.byType(TextField).last,
      '${now.month}/${now.day}/${now.year}',
    );
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(day, findsNothing);
  });
}
