import 'package:flutter/material.dart';

abstract final class AppElevation {
  static const double subtle = 1.0;
  static const double standard = 2.5;
  static const double prominent = 5.0;
  static const double hero = 8.0;
  static const double modal = 12.0;

  static List<BoxShadow> shadowFor(
    Brightness brightness, {
    required double elevation,
  }) {
    final isDark = brightness == Brightness.dark;
    final keyAlpha = isDark ? 0.42 : 0.10;
    final ambientAlpha = isDark ? 0.28 : 0.05;
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: keyAlpha),
        blurRadius: elevation * 3.0,
        spreadRadius: -elevation * 0.15,
        offset: Offset(0, elevation * 0.85),
      ),
      BoxShadow(
        color: Colors.black.withValues(alpha: ambientAlpha),
        blurRadius: elevation * 1.4,
        offset: Offset(0, elevation * 0.25),
      ),
    ];
  }
}

abstract final class AppTheme {
  static const Color primarySeed = Color(0xFF007AFF);
  static const double dropdownMenuMaxHeight = 320.0;

  static const List<Color> chartPalette = [
    Color(0xFF007AFF),
    Color(0xFF0D9488),
    Color(0xFF4F46E5),
    Color(0xFF0284C7),
    Color(0xFFD97706),
    Color(0xFFDC2626),
    Color(0xFF059669),
    Color(0xFF7C3AED),
  ];

  static ThemeData light() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.light,
    );
    final colorScheme = baseScheme.copyWith(
      primary: const Color(0xFF007AFF),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFFD6EAFF),
      onPrimaryContainer: const Color(0xFF003B7A),
      secondary: const Color(0xFF0D6EFD),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFFDCEEFF),
      onSecondaryContainer: const Color(0xFF003B7A),
    );
    return buildTheme(
      colorScheme: colorScheme,
      cardBackground: colorScheme.surfaceContainerLowest,
      dialogBackground: colorScheme.surfaceContainerLowest,
      scaffoldBackground: colorScheme.surfaceContainerLow,
      shadowColor: Colors.black.withValues(alpha: 0.30),
    );
  }

  static ThemeData dark() {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.dark,
    );
    final colorScheme = baseScheme.copyWith(
      primary: const Color(0xFF0A84FF),
      onPrimary: Colors.white,
      primaryContainer: const Color(0xFF004085),
      onPrimaryContainer: const Color(0xFFD6EAFF),
      secondary: const Color(0xFF3D8BFD),
      onSecondary: Colors.white,
      secondaryContainer: const Color(0xFF0D3B6E),
      onSecondaryContainer: const Color(0xFFDCEEFF),
    );
    return buildTheme(
      colorScheme: colorScheme,
      cardBackground: colorScheme.surfaceContainer,
      dialogBackground: colorScheme.surfaceContainer,
      scaffoldBackground: colorScheme.surface,
      shadowColor: Colors.black.withValues(alpha: 0.72),
    );
  }

  static TextTheme buildCompactTextTheme(TextTheme baseTheme) {
    return baseTheme.copyWith(
      displaySmall: baseTheme.displaySmall?.copyWith(fontSize: 30),
      headlineLarge: baseTheme.headlineLarge?.copyWith(fontSize: 26),
      headlineMedium: baseTheme.headlineMedium?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
      headlineSmall: baseTheme.headlineSmall?.copyWith(fontSize: 19),
      titleLarge: baseTheme.titleLarge?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      titleMedium: baseTheme.titleMedium?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: baseTheme.titleSmall?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: baseTheme.bodyLarge?.copyWith(fontSize: 14),
      bodyMedium: baseTheme.bodyMedium?.copyWith(fontSize: 13),
      bodySmall: baseTheme.bodySmall?.copyWith(fontSize: 11.5),
      labelLarge: baseTheme.labelLarge?.copyWith(fontSize: 12.5),
      labelMedium: baseTheme.labelMedium?.copyWith(fontSize: 11),
      labelSmall: baseTheme.labelSmall?.copyWith(fontSize: 10.5),
    );
  }

  static ThemeData buildTheme({
    required ColorScheme colorScheme,
    required Color cardBackground,
    required Color dialogBackground,
    required Color scaffoldBackground,
    required Color shadowColor,
  }) {
    final isDark = colorScheme.brightness == Brightness.dark;
    final inputFillColor = isDark
        ? colorScheme.surfaceContainerHighest
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55);
    final baseTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: colorScheme.brightness,
    );
    final compactTextTheme = buildCompactTextTheme(baseTheme.textTheme);

    return baseTheme.copyWith(
      textTheme: compactTextTheme,
      visualDensity: VisualDensity.standard,
      scaffoldBackgroundColor: scaffoldBackground,
      appBarTheme: AppBarTheme(
        elevation: 0,
        toolbarHeight: 50,
        scrolledUnderElevation: AppElevation.standard,
        shadowColor: shadowColor,
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: compactTextTheme.titleLarge?.copyWith(
          color: colorScheme.onSurface,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        dense: true,
        visualDensity: VisualDensity.compact,
      ),
      cardTheme: CardThemeData(
        elevation: AppElevation.standard,
        shadowColor: shadowColor,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        surfaceTintColor: Colors.transparent,
        color: cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: AppElevation.modal,
        shadowColor: shadowColor,
        surfaceTintColor: Colors.transparent,
        backgroundColor: dialogBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFillColor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: AppElevation.prominent,
        shadowColor: shadowColor,
        backgroundColor: cardBackground,
        surfaceTintColor: Colors.transparent,
        indicatorColor: colorScheme.primaryContainer,
      ),
      navigationRailTheme: NavigationRailThemeData(
        elevation: AppElevation.standard,
        backgroundColor: cardBackground,
        indicatorColor: colorScheme.primaryContainer,
      ),
    );
  }
}
