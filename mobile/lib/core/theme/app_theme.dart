import 'package:flutter/material.dart';

/// Material 3 theme for Mero Paisa. Built from a single seed color so light
/// and dark derive consistently, then nudged with a few explicit overrides
/// (card radius, elevated surfaces) to read as a distinct fintech app rather
/// than stock Material.
class AppTheme {
  static const _seed = Color(0xFF0E7C66); // deep teal-green

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(seedColor: _seed, brightness: brightness);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      visualDensity: VisualDensity.standard,
      cardTheme: CardThemeData(
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: EdgeInsets.zero,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        elevation: 0,
        indicatorColor: colorScheme.primaryContainer,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: _textTheme(colorScheme),
    );
  }

  static TextTheme _textTheme(ColorScheme scheme) {
    return TextTheme(
      headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: scheme.onSurface),
      titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: scheme.onSurface),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: scheme.onSurface),
      bodyLarge: TextStyle(fontSize: 16, color: scheme.onSurface),
      bodyMedium: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
      labelSmall: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
    );
  }
}

/// Semantic colors that don't come from the Material seed (income/expense/
/// loan signal colors), with light/dark variants chosen for contrast.
class AppSemanticColors {
  final Color income;
  final Color expense;
  final Color lent;
  final Color borrowed;

  const AppSemanticColors({required this.income, required this.expense, required this.lent, required this.borrowed});

  static AppSemanticColors of(Brightness brightness) {
    return brightness == Brightness.dark
        ? const AppSemanticColors(
            income: Color(0xFF4ADE80),
            expense: Color(0xFFF87171),
            lent: Color(0xFF60A5FA),
            borrowed: Color(0xFFFBBF24),
          )
        : const AppSemanticColors(
            income: Color(0xFF16A34A),
            expense: Color(0xFFDC2626),
            lent: Color(0xFF2563EB),
            borrowed: Color(0xFFD97706),
          );
  }
}
