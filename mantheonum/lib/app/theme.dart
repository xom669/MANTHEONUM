import 'package:flutter/material.dart';

/// MANTHEONUM v1 Dark-Only Design System.
/// Colors and typography match IMPLEMENTATION_PLAN.md Section 5.
class MantheonumColors {
  MantheonumColors._();

  static const Color surface = Color(0xFF121212);
  static const Color rail = Color(0xFF181818);
  static const Color card = Color(0xFF1E1E1E);
  static const Color raised = Color(0xFF2A2A2A);
  static const Color border = Color(0xFF2F2F2F);

  static const Color coral = Color(0xFFF26B57); // tasks / streaks / primary CTAs
  static const Color purple = Color(0xFF6F63F6); // folders / momentum / capture
  static const Color yellow = Color(0xFFFFC857); // due reminders / overdue
  static const Color sky = Color(0xFFA9E4F2); // links / active nav
  static const Color sage = Color(0xFFC4D1C3); // notes / sync status
  static const Color error = Color(0xFFFF5449); // errors

  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF71717A);
}

class MantheonumTheme {
  MantheonumTheme._();

  static const String displayFont = 'ArchivoNarrow';
  static const String bodyFont = 'Commissioner';
  static const String monoFont = 'RedHatMono';

  static TextStyle displayTitle([double size = 24]) => TextStyle(
        fontFamily: displayFont,
        fontWeight: FontWeight.w700,
        fontSize: size,
        letterSpacing: 0.6,
        color: MantheonumColors.textPrimary,
      );

  static TextStyle monoMetric([double size = 14, Color color = MantheonumColors.textPrimary]) =>
      TextStyle(
        fontFamily: monoFont,
        fontWeight: FontWeight.w600,
        fontSize: size,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static ThemeData buildDarkTheme() {
    const scheme = ColorScheme.dark(
      surface: MantheonumColors.surface,
      primary: MantheonumColors.coral,
      secondary: MantheonumColors.purple,
      tertiary: MantheonumColors.sky,
      error: MantheonumColors.error,
      onSurface: MantheonumColors.textPrimary,
      onPrimary: Color(0xFF121212),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: MantheonumColors.surface,
      fontFamily: bodyFont,
      cardTheme: CardThemeData(
        color: MantheonumColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: MantheonumColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MantheonumColors.raised,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MantheonumColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MantheonumColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: MantheonumColors.coral),
        ),
      ),
      dividerColor: MantheonumColors.border,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: MantheonumColors.raised,
        contentTextStyle: TextStyle(color: MantheonumColors.textPrimary),
      ),
    );
  }
}
