import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// The colours of one look. Read them with `context.colors`, so a change of
/// look fades through the whole app.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.id,
    required this.name,
    this.dark = false,
    required this.ground,
    required this.panel,
    required this.line,
    required this.text,
    required this.muted,
    required this.pocket,
    required this.pocketShade,
    required this.onPocket,
    required this.stitch,
    required this.rivet,
    required this.ink,
    required this.note,
    required this.noteEdge,
    required this.alert,
    required this.alertShade,
    required this.amber,
    required this.slips,
  });

  /// Saved on the phone; never change it.
  final String id;
  final String name;
  final bool dark;

  /// Page background.
  final Color ground;

  /// Cards, bars and fields.
  final Color panel;
  final Color line;
  final Color text;
  final Color muted;

  /// The pocket, and everything the user can press.
  final Color pocket;
  final Color pocketShade;
  final Color onPocket;
  final Color stitch;
  final Color rivet;

  /// Text on notes, slips and the stitch colour.
  final Color ink;
  final Color note;
  final Color noteEdge;
  final Color alert;
  final Color alertShade;

  /// Warning text.
  final Color amber;

  /// Paper of the cost slips.
  final List<Color> slips;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? to, double t) {
    if (to == null || t == 0) return this;
    if (t == 1) return to;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      id: to.id,
      name: to.name,
      dark: to.dark,
      ground: mix(ground, to.ground),
      panel: mix(panel, to.panel),
      line: mix(line, to.line),
      text: mix(text, to.text),
      muted: mix(muted, to.muted),
      pocket: mix(pocket, to.pocket),
      pocketShade: mix(pocketShade, to.pocketShade),
      onPocket: mix(onPocket, to.onPocket),
      stitch: mix(stitch, to.stitch),
      rivet: mix(rivet, to.rivet),
      ink: mix(ink, to.ink),
      note: mix(note, to.note),
      noteEdge: mix(noteEdge, to.noteEdge),
      alert: mix(alert, to.alert),
      alertShade: mix(alertShade, to.alertShade),
      amber: mix(amber, to.amber),
      slips: [for (final (i, c) in slips.indexed) mix(c, to.slips[i])],
    );
  }
}

extension PaletteContext on BuildContext {
  Palette get colors => Theme.of(this).extension<Palette>() ?? palettes.first;
}

/// The looks the user can choose from. The first is the default.
const palettes = [
  Palette(
    id: 'night',
    name: 'Night denim',
    dark: true,
    ground: Color(0xFF17181C),
    panel: Color(0xFF24262C),
    line: Color(0xFF3A3D46),
    text: Color(0xFFF4F2EC),
    muted: Color(0xFFA9ABB3),
    pocket: Color(0xFF9DBEF5),
    pocketShade: Color(0xFF6F97DB),
    onPocket: Color(0xFF15203A),
    stitch: Color(0xFFFFB35C),
    rivet: Color(0xFFE08A4A),
    ink: Color(0xFF15203A),
    note: Color(0xFFF7EBC8),
    noteEdge: Color(0xFFC9AE68),
    alert: Color(0xFFFF8A73),
    alertShade: Color(0xFFDB5F48),
    amber: Color(0xFFFFC36B),
    slips: [
      Color(0xFFF7EBC8),
      Color(0xFFBFD4F9),
      Color(0xFFF9C9BD),
      Color(0xFFCFE7C6),
      Color(0xFFDCCFF3),
    ],
  ),
  Palette(
    id: 'clean',
    name: 'Clean',
    ground: Color(0xFFF4F5F7),
    panel: Color(0xFFFFFFFF),
    line: Color(0xFFD9DCE3),
    text: Color(0xFF14161B),
    muted: Color(0xFF5A606C),
    pocket: Color(0xFF2456D6),
    pocketShade: Color(0xFF173C9E),
    onPocket: Color(0xFFFFFFFF),
    stitch: Color(0xFFFF9A3D),
    rivet: Color(0xFFC96A2B),
    ink: Color(0xFF14161B),
    note: Color(0xFFD3EFCF),
    noteEdge: Color(0xFF6BA36F),
    alert: Color(0xFFC2281A),
    alertShade: Color(0xFF8F1A0F),
    amber: Color(0xFF8A4B00),
    slips: [
      Color(0xFFCFE0FF),
      Color(0xFFFFD9C2),
      Color(0xFFD3EFCF),
      Color(0xFFE4D8FA),
      Color(0xFFFFEFB8),
    ],
  ),
  Palette(
    id: 'roohafza',
    name: 'Rooh Afza',
    ground: Color(0xFFFFE3E6),
    panel: Color(0xFFFFF7F7),
    line: Color(0xFFF3BCC5),
    text: Color(0xFF3A0A1C),
    muted: Color(0xFF7A4452),
    pocket: Color(0xFFB5174B),
    pocketShade: Color(0xFF860D35),
    onPocket: Color(0xFFFFF4F2),
    stitch: Color(0xFFFFC9A8),
    rivet: Color(0xFFE2723F),
    ink: Color(0xFF3A0A1C),
    note: Color(0xFFD8EFC9),
    noteEdge: Color(0xFF7BA867),
    alert: Color(0xFF4A1020),
    alertShade: Color(0xFF2E0812),
    amber: Color(0xFF8A4300),
    slips: [
      Color(0xFFFFFFFF),
      Color(0xFFFFC7B0),
      Color(0xFFD8EFC9),
      Color(0xFFF6B9CB),
      Color(0xFFFFE9A8),
    ],
  ),
  Palette(
    id: 'pista',
    name: 'Pista',
    ground: Color(0xFFDCEBCB),
    panel: Color(0xFFF6FBEE),
    line: Color(0xFFB7CFA0),
    text: Color(0xFF2A1533),
    muted: Color(0xFF5B5064),
    pocket: Color(0xFF4A2558),
    pocketShade: Color(0xFF32163D),
    onPocket: Color(0xFFFBF3E6),
    stitch: Color(0xFFFF9C5B),
    rivet: Color(0xFFE0662E),
    ink: Color(0xFF2A1533),
    note: Color(0xFFFFF0BF),
    noteEdge: Color(0xFFD2B25A),
    alert: Color(0xFFB3261E),
    alertShade: Color(0xFF861812),
    amber: Color(0xFF854600),
    slips: [
      Color(0xFFFFF0BF),
      Color(0xFFFFC9AE),
      Color(0xFFE5D3F0),
      Color(0xFFBFE0D6),
      Color(0xFFFFFFFF),
    ],
  ),
];

/// The default look.
final ThemeData appTheme = themeFor(palettes.first);

ThemeData themeFor(Palette p) {
  final colors = ColorScheme.fromSeed(
    seedColor: p.pocket,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    surface: p.ground,
    onSurface: p.text,
    surfaceContainerLow: p.panel,
    surfaceContainer: p.panel,
    surfaceContainerHigh: p.panel,
    surfaceContainerHighest: p.line,
    onSurfaceVariant: p.muted,
    primary: p.pocket,
    onPrimary: p.onPocket,
    secondary: p.pocket,
    onSecondary: p.onPocket,
    secondaryContainer: p.pocket,
    onSecondaryContainer: p.onPocket,
    tertiary: p.amber,
    onTertiary: p.onPocket,
    error: p.alert,
    onError: p.onPocket,
    outline: p.muted,
    outlineVariant: p.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Onest',
  );
  // Unbounded is very wide: about 3/4 of the size of a normal font.
  TextStyle title(double size) => TextStyle(
    fontFamily: 'Unbounded',
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.15,
    color: p.text,
  );
  final text = base.textTheme
      .copyWith(
        displayLarge: title(57),
        displayMedium: title(40),
        displaySmall: title(28),
        headlineLarge: title(25),
        headlineMedium: title(21),
        headlineSmall: title(18),
        titleLarge: title(22),
        titleMedium: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 18,
          letterSpacing: 0,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 16,
          letterSpacing: 0,
          height: 1.4,
        ),
        bodyMedium: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 16,
          letterSpacing: 0,
          height: 1.4,
        ),
        bodySmall: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 14,
          letterSpacing: 0,
          height: 1.4,
        ),
        labelSmall: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 13,
          letterSpacing: 0,
        ),
        labelMedium: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 14,
          letterSpacing: 0,
        ),
        labelLarge: const TextStyle(
          fontFamily: 'Onest',
          fontSize: 16,
          letterSpacing: 0,
          fontWeight: FontWeight.w700,
        ),
      )
      .apply(bodyColor: p.text, displayColor: p.text);
  return base.copyWith(
    extensions: [p],
    textTheme: text,
    scaffoldBackgroundColor: p.ground,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.ground,
      foregroundColor: p.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 20,
      titleTextStyle: title(28),
      toolbarHeight: 72,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: p.panel,
        systemNavigationBarIconBrightness: p.dark
            ? Brightness.light
            : Brightness.dark,
      ),
    ),
    cardTheme: CardThemeData(
      color: p.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.panel,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.text,
      contentTextStyle: TextStyle(
        color: p.ground,
        fontFamily: 'Onest',
        fontSize: 16,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.panel,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: p.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: BorderSide(color: p.line),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.panel,
      indicatorColor: p.pocket,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Onest',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected) ? p.text : p.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? p.onPocket : p.muted,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: const StadiumBorder(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    dividerTheme: DividerThemeData(color: p.line),
  );
}
