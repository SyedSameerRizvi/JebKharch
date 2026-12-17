import 'package:material_ui/material_ui.dart';

/// Shared dark theme for the shell and all four tabs.
final ThemeData appTheme = _buildTheme();

ThemeData _buildTheme() {
  const mint = Color(0xFF54F5AF);
  const ink = Color(0xFF092319);
  const background = Color(0xFF0E1211);
  const panel = Color(0xFF1B211F);
  final colors = ColorScheme.fromSeed(
    seedColor: mint,
    brightness: Brightness.dark,
    surface: background,
    surfaceContainerLow: panel,
    primary: mint,
    onPrimary: ink,
    secondary: mint,
    onSecondary: ink,
    secondaryContainer: const Color(0xFF164332),
    onSecondaryContainer: mint,
  );
  final base = ThemeData(colorScheme: colors, useMaterial3: true);
  final text = base.textTheme;

  // Keep columns of rupee amounts aligned as the values change.
  TextStyle amount(TextStyle style) => style.copyWith(
    fontWeight: FontWeight.w800,
    fontFeatures: const [FontFeature.tabularFigures()],
    letterSpacing: -0.8,
    height: 1.15,
  );

  return base.copyWith(
    textTheme: text.copyWith(
      displaySmall: amount(text.displaySmall!), // Home balance
      headlineMedium: amount(text.headlineMedium!), // Card totals
      titleLarge: text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: panel,
      indicatorColor: mint,
      iconTheme: WidgetStateProperty.fromMap({
        WidgetState.selected: IconThemeData(color: ink),
      }),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  );
}
