import 'package:flutter/material.dart';

abstract final class AppTheme {
  static const Color primarySeed = Color(0xFF2563EB);

  static const List<Color> chartPalette = [
    Color(0xFF2563EB),
    Color(0xFF0D9488),
    Color(0xFF4F46E5),
    Color(0xFF0284C7),
    Color(0xFFD97706),
    Color(0xFFDC2626),
    Color(0xFF059669),
    Color(0xFF7C3AED),
  ];

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.light,
    );
    return buildTheme(
      colorScheme: colorScheme,
      cardBackground: colorScheme.surfaceContainerLowest,
      scaffoldBackground: colorScheme.surface,
    );
  }

  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primarySeed,
      brightness: Brightness.dark,
    );
    return buildTheme(
      colorScheme: colorScheme,
      cardBackground: colorScheme.surfaceContainerLow,
      scaffoldBackground: colorScheme.surface,
    );
  }

  static ThemeData buildTheme({
    required ColorScheme colorScheme,
    required Color cardBackground,
    required Color scaffoldBackground,
  }) {
    final borderSide = BorderSide(color: colorScheme.outlineVariant);
    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBackground,
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        color: cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: borderSide,
        ),
      ),
      dialogTheme: DialogThemeData(
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: borderSide,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: borderSide,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: borderSide,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: cardBackground,
        indicatorColor: colorScheme.primaryContainer,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardBackground,
        indicatorColor: colorScheme.primaryContainer,
      ),
    );
  }
}
