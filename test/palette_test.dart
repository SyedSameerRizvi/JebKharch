import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jebkharch/db/database.dart';
import 'package:jebkharch/providers/palette_provider.dart';
import 'package:jebkharch/providers/reminders_provider.dart';
import 'package:jebkharch/theme.dart';
import 'package:jebkharch/widgets/palette_button.dart';
import 'package:material_ui/material_ui.dart';

class _Db extends AppDatabase {
  final settings = <String, String>{};
  @override
  Future<String?> getSetting(String key) async => settings[key];
  @override
  Future<void> setSetting(String key, String value) async =>
      settings[key] = value;
}

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  for (final p in palettes) {
    test('${p.name}: all text is readable', () {
      final pairs = {
        for (final (n, c) in [
          ('text', p.text),
          ('muted', p.muted),
          ('pocket', p.pocket),
          ('alert', p.alert),
        ]) ...{'$n on ground': (c, p.ground), '$n on panel': (c, p.panel)},
        'amber on panel': (p.amber, p.panel),
        'on pocket': (p.onPocket, p.pocket),
        'on alert': (p.onPocket, p.alert),
        'ink on note': (p.ink, p.note),
        'ink on stitch': (p.ink, p.stitch),
        for (final (i, s) in p.slips.indexed) 'ink on slip $i': (p.ink, s),
      };
      for (final MapEntry(:key, value: (a, b)) in pairs.entries) {
        expect(_contrast(a, b), greaterThanOrEqualTo(4.5), reason: key);
      }
    });
  }

  testWidgets('picking a look changes the app and is remembered', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final db = _Db();
    await t.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: Consumer(
          builder: (_, ref, _) => MaterialApp(
            theme: themeFor(ref.watch(paletteProvider)),
            home: Scaffold(appBar: AppBar(actions: const [PaletteButton()])),
          ),
        ),
      ),
    );
    expect((await savedPalette(db))?.id, isNull);
    await t.tap(find.byTooltip('Colours'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Pista'));
    await t.tap(find.text('Pista'));
    await t.pumpAndSettle();
    final context = t.element(find.byType(PaletteButton));
    expect(context.colors.id, 'pista');
    expect((await savedPalette(db))?.id, 'pista');
    expect(t.takeException(), isNull);

    // A log out builds it again: the default.
    ProviderScope.containerOf(context).invalidate(paletteProvider);
    await t.pumpAndSettle();
    expect(context.colors.id, palettes.first.id);
  });

  test('an unknown saved look is ignored', () async {
    final db = _Db()..settings['palette'] = 'gone';
    expect(await savedPalette(db), isNull);
  });
}
