import 'package:material_ui/material_ui.dart';

abstract final class AsfalothColors {
  static const Color background = Color(0xFF0C0C0F);
  static const Color surface = Color(0xFF151519);
  static const Color surfaceHigh = Color(0xFF1D1D24);
  static const Color border = Color(0xFF2A2A32);
  static const Color textPrimary = Color(0xFFF7F5F2);
  static const Color textSecondary = Color(0xFF9B9BA4);
  static const Color accent = Color(0xFFFF5A1F);
  static const Color accentSoft = Color(0xFFFF9A6B);
  static const Color onAccent = Color(0xFF1A0B05);
  static const Color success = Color(0xFF6EE7A8);
  static const Color danger = Color(0xFFFF9B9B);
}

abstract final class AsfalothTheme {
  static ThemeData dark() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AsfalothColors.accent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AsfalothColors.accent,
      onPrimary: AsfalothColors.onAccent,
      surface: AsfalothColors.surface,
      onSurface: AsfalothColors.textPrimary,
      outline: AsfalothColors.border,
      error: AsfalothColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AsfalothColors.background,
      dividerColor: AsfalothColors.border,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AsfalothColors.surface,
        indicatorColor: AsfalothColors.accent.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.all(
          const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AsfalothColors.surfaceHigh,
        hintStyle: const TextStyle(color: AsfalothColors.textSecondary),
        labelStyle: const TextStyle(color: AsfalothColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AsfalothColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AsfalothColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AsfalothColors.accent),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AsfalothColors.accent,
          foregroundColor: AsfalothColors.onAccent,
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AsfalothColors.textPrimary,
          minimumSize: const Size(0, 44),
          side: const BorderSide(color: AsfalothColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
