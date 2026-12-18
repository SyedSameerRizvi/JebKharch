import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// A jeans pocket and the money in it: denim, orange stitching, copper rivets,
/// and the colours of Pakistani banknotes.
abstract final class PocketColors {
  static const ground = Color(0xFFFFC94A),
      panel = Color(0xFFFFF4D6),
      line = Color(0xFFE5A92B);
  static const text = Color(0xFF14203F), muted = Color(0xFF4F4A3E);

  /// The pocket, and everything the user can press.
  static const denim = Color(0xFF2B4C9B),
      denimShade = Color(0xFF1C3474),
      onDenim = Color(0xFFFFF8E7);
  static const stitch = Color(0xFFFF9F2E), rivet = Color(0xFFB65A28);

  /// Text on notes and slips.
  static const ink = Color(0xFF14203F);
  static const note = Color(0xFFCBE7C3), noteEdge = Color(0xFF6BA36F);
  static const alert = Color(0xFFAE2413), alertShade = Color(0xFF7C160A);
  static const amber = Color(0xFF8A4B00);

  /// Like the Rs 1,000, 100, 10 and 50 notes, and plain paper.
  static const slips = [
    Color(0xFFB4CDF2),
    Color(0xFFF6B5AD),
    Color(0xFFBFE0B4),
    Color(0xFFD8C6EE),
    panel,
  ];
}

final ThemeData appTheme = _buildTheme();
ThemeData _buildTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: PocketColors.denim,
    brightness: Brightness.light,
    surface: PocketColors.ground,
    onSurface: PocketColors.text,
    surfaceContainerLow: PocketColors.panel,
    surfaceContainer: PocketColors.panel,
    surfaceContainerHigh: PocketColors.panel,
    surfaceContainerHighest: PocketColors.line,
    onSurfaceVariant: PocketColors.muted,
    primary: PocketColors.denim,
    onPrimary: PocketColors.onDenim,
    secondary: PocketColors.denim,
    onSecondary: PocketColors.onDenim,
    secondaryContainer: PocketColors.denim,
    onSecondaryContainer: PocketColors.onDenim,
    tertiary: PocketColors.amber,
    onTertiary: PocketColors.onDenim,
    error: PocketColors.alert,
    onError: PocketColors.onDenim,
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
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: PocketColors.panel,
        systemNavigationBarIconBrightness: Brightness.dark,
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
      backgroundColor: PocketColors.ink,
      contentTextStyle: TextStyle(
        color: PocketColors.onDenim,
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
      indicatorColor: PocketColors.denim,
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
              ? PocketColors.onDenim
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
