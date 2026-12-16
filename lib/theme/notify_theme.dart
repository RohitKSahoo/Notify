import 'package:flutter/material.dart';

/// Signature Dark Charcoal + Warm Cream + Coral-Orange theme for Notify.
class NotifyTheme {
  NotifyTheme._();

  static const Color bgDark = Color(0xFF141413);
  static const Color surfaceDark = Color(0xFF1E1E1C);
  static const Color surfaceElevated = Color(0xFF282825);
  static const Color borderDark = Color(0xFF343430);
  static const Color cream = Color(0xFFFAF9F5);
  static const Color creamInk = Color(0xFF141413);
  static const Color creamMuted = Color(0xFF706E68);
  // Iconic Anthropic / Claude terracotta-orange accent (#D97757).
  static const Color coral = Color(0xFFD97757);
  static const Color textPrimary = Color(0xFFFAF9F5);
  static const Color textMuted = Color(0xFFB0AEA5);

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: coral,
      onPrimary: Colors.white,
      primaryContainer: Color(0xFF4A251D),
      onPrimaryContainer: Color(0xFFFFDAD1),
      secondary: cream,
      onSecondary: creamInk,
      secondaryContainer: surfaceElevated,
      onSecondaryContainer: textPrimary,
      tertiary: Color(0xFFE58F65),
      onTertiary: creamInk,
      tertiaryContainer: Color(0xFF463026),
      onTertiaryContainer: cream,
      error: Color(0xFFFF6B57),
      onError: Colors.white,
      errorContainer: Color(0xFF5A231E),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: bgDark,
      onSurface: textPrimary,
      surfaceContainerHighest: surfaceElevated,
      onSurfaceVariant: textMuted,
      outline: borderDark,
      outlineVariant: Color(0xFF3A3D42),
    );

    const fontFallback = ['Lora', 'Georgia', 'serif'];
    final baseTextTheme = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
    ).textTheme.apply(
          fontFamily: 'serif',
          fontFamilyFallback: fontFallback,
          bodyColor: textPrimary,
          displayColor: textPrimary,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgDark,
      splashFactory: NoSplash.splashFactory,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      hoverColor: Colors.transparent,
      focusColor: Colors.transparent,
      fontFamily: 'serif',
      fontFamilyFallback: fontFallback,
      textTheme: baseTextTheme,
      primaryTextTheme: baseTextTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'serif',
          fontFamilyFallback: fontFallback,
          color: textPrimary,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderDark, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderDark,
        thickness: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
        labelStyle: const TextStyle(color: textMuted, fontSize: 13),
        hintStyle: const TextStyle(color: textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: coral.withValues(alpha: 0.55), width: 1.2),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return textMuted;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return coral;
          return surfaceElevated;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return coral;
          return borderDark;
        }),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: coral,
        thumbColor: coral,
        inactiveTrackColor: borderDark,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: coral,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceDark,
        selectedColor: cream,
        side: const BorderSide(color: borderDark),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        labelStyle: const TextStyle(
          fontFamily: 'serif',
          fontFamilyFallback: fontFallback,
          color: textPrimary,
          fontSize: 12.5,
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Color(0xFF1A1A18),
        indicatorColor: Color(0xFF38241E),
        elevation: 0,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'serif',
            fontFamilyFallback: fontFallback,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  static const TextStyle serifHeading = TextStyle(
    fontFamily: 'serif',
    fontFamilyFallback: ['Lora', 'Georgia', 'serif'],
    fontSize: 20,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.3,
  );
}
