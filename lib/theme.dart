import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

abstract final class PocketColors {
  static const ground = Color(0xFF0A1A15),
      panel = Color(0xFF12291F),
      line = Color(0xFF234637);
  static const text = Color(0xFFEFFBF4),
      muted = Color(0xFF9DBDAE),
      mint = Color(0xFF54F5AF);
  static const deepMint = Color(0xFF1FC184),
      ink = Color(0xFF06251A),
      note = Color(0xFFFFF3C4);
  static const noteEdge = Color(0xFFD9BF6A),
      coral = Color(0xFFFF8A70),
      coralShade = Color(0xFFD9583F);
  static const slips = [note, Color(0xFFBFF7DC), Color(0xFFFFD3C7)];
}

final ThemeData appTheme = _buildTheme();
ThemeData _buildTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: PocketColors.mint,
    brightness: Brightness.dark,
    surface: PocketColors.ground,
    onSurface: PocketColors.text,
    surfaceContainerLow: PocketColors.panel,
    surfaceContainer: PocketColors.panel,
    surfaceContainerHigh: PocketColors.panel,
    surfaceContainerHighest: PocketColors.line,
    onSurfaceVariant: PocketColors.muted,
    primary: PocketColors.mint,
    onPrimary: PocketColors.ink,
    secondary: PocketColors.mint,
    onSecondary: PocketColors.ink,
    secondaryContainer: PocketColors.mint,
    onSecondaryContainer: PocketColors.ink,
    tertiary: PocketColors.note,
    onTertiary: PocketColors.ink,
    error: PocketColors.coral,
    onError: PocketColors.ink,
    outline: PocketColors.muted,
    outlineVariant: PocketColors.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: 'Figtree',
  );
  TextStyle title(double size) => TextStyle(
    fontFamily: 'Baloo',
    fontWeight: FontWeight.w800,
    fontSize: size,
    height: 1.15,
    color: PocketColors.text,
  );
  final text = base.textTheme
      .copyWith(
        displayLarge: title(74),
        displayMedium: title(52),
        displaySmall: title(36),
        headlineLarge: title(32),
        headlineMedium: title(28),
        headlineSmall: title(24),
        titleLarge: title(28),
        titleMedium: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 16,
          height: 1.4,
        ),
        bodyMedium: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 16,
          height: 1.4,
        ),
        bodySmall: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 14,
          height: 1.4,
        ),
        labelSmall: const TextStyle(fontFamily: 'Figtree', fontSize: 13),
        labelMedium: const TextStyle(fontFamily: 'Figtree', fontSize: 14),
        labelLarge: const TextStyle(
          fontFamily: 'Figtree',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      )
      .apply(bodyColor: PocketColors.text, displayColor: PocketColors.text);
  return base.copyWith(
    textTheme: text,
    scaffoldBackgroundColor: PocketColors.ground,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: PocketColors.ground,
      foregroundColor: PocketColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 20,
      titleTextStyle: title(28),
      toolbarHeight: 72,
      systemOverlayStyle: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: PocketColors.ground,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    ),
    cardTheme: CardThemeData(
      color: PocketColors.panel,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: PocketColors.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: PocketColors.panel,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: PocketColors.line,
      contentTextStyle: TextStyle(
        color: PocketColors.text,
        fontFamily: 'Figtree',
        fontSize: 16,
      ),
      behavior: SnackBarBehavior.floating,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: PocketColors.panel,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: PocketColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: PocketColors.line),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: PocketColors.panel,
      indicatorColor: PocketColors.mint,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: 'Figtree',
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? PocketColors.text
              : PocketColors.muted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? PocketColors.ink
              : PocketColors.muted,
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
    dividerTheme: const DividerThemeData(color: PocketColors.line),
  );
}
