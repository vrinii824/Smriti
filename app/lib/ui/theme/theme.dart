import 'package:flutter/material.dart';

import 'tokens.dart';

/// Material 3 theme built strictly from [HelixTokens].
/// Default mode is the signature dark cosmic-glass "Memory Helix" aesthetic.
class HelixTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: HelixTokens.accent,
      brightness: Brightness.dark,
      surface: HelixTokens.bgMid,
    ).copyWith(
      primary: HelixTokens.accent,
      secondary: HelixTokens.evidence,
      error: HelixTokens.conflict,
      surface: HelixTokens.bgMid,
      surfaceContainerHighest: HelixTokens.bgSurface,
      onSurface: HelixTokens.textPrimary,
      onSurfaceVariant: HelixTokens.textSecondary,
      outlineVariant: HelixTokens.borderGlass,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: HelixTokens.bgVoid,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xD9050814),
        foregroundColor: HelixTokens.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: HelixTokens.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: HelixTokens.bgGlass,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HelixTokens.rMd),
          side: const BorderSide(color: HelixTokens.borderGlass),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xE6070D1D),
        indicatorColor: HelixTokens.accent.withValues(alpha: 0.18),
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final sel = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
            color: sel ? HelixTokens.accent : HelixTokens.textMuted,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: HelixTokens.bgSurface,
        selectedColor: HelixTokens.accent.withValues(alpha: 0.28),
        side: BorderSide(color: HelixTokens.textSecondary.withValues(alpha: 0.45)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HelixTokens.rSm)),
        labelStyle: const TextStyle(color: HelixTokens.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: HelixTokens.bgGlass,
        hintStyle: const TextStyle(color: HelixTokens.textMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HelixTokens.rMd),
          borderSide: const BorderSide(color: HelixTokens.borderGlass),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HelixTokens.rMd),
          borderSide: const BorderSide(color: HelixTokens.borderGlass),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HelixTokens.rMd),
          borderSide: const BorderSide(color: HelixTokens.accent, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: HelixTokens.accent,
          foregroundColor: HelixTokens.bgVoid,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HelixTokens.rMd)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: HelixTokens.textPrimary,
          side: const BorderSide(color: HelixTokens.borderGlass),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(HelixTokens.rMd)),
        ),
      ),
    );
  }
}
