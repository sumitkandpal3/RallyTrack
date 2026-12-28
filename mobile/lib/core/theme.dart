import 'package:flutter/material.dart';

abstract final class AppColors {
  static const navy = Color(0xFF14294B);
  static const navyTint = Color(0xFFB9C6DC);
  static const background = Color(0xFFF7F8FA);
  static const surface = Colors.white;
  static const border = Color(0xFFE1E5EC);
  static const text = Color(0xFF1A2233);
  static const textMuted = Color(0xFF566074);

  // Text shades: each has at least 4.5:1 contrast on its tint and on white.
  static const green = Color(0xFF14713D);
  static const greenTint = Color(0xFFE3F4EA);
  static const amber = Color(0xFF8A5300);
  static const amberTint = Color(0xFFFDF0D5);
  static const red = Color(0xFFB3261E);
  static const redTint = Color(0xFFFCE8E6);

  /// Neighbours stay distinct for colour-blind readers in this order only.
  static const _slices = [
    Color(0xFF257DE0),
    Color(0xFFF47230),
    Color(0xFF00B894),
    Color(0xFFF2A600),
    Color(0xFFEE7FAC),
    Color(0xFF008A17),
  ];

  /// Pie slices by position. Those past the sixth are the smallest and share a grey.
  static Color slice(int i) => i < _slices.length ? _slices[i] : const Color(0xFF8B93A3);
}

abstract final class Gap {
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 24.0;
}

/// Room for a full-width button that floats above a list.
const floatingButtonSpace = 96.0;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    onPrimary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    onSurfaceVariant: AppColors.textMuted,
    error: AppColors.red,
    outlineVariant: AppColors.border,
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const buttonText = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
  const buttonSize = Size(64, 52);
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: AppColors.background);
  // Devanagari vowel signs need more line height than Latin text.
  final text = base.textTheme
      .copyWith(
        titleLarge: base.textTheme.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700),
        titleMedium: base.textTheme.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w600),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 16, height: 1.45),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 15, height: 1.45),
        bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 13, height: 1.4),
      )
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text);

  return base.copyWith(
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.navy,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: AppColors.navy),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: buttonSize, shape: rounded, textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        shape: rounded,
        textStyle: buttonText,
        side: const BorderSide(color: AppColors.navyTint),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48), textStyle: buttonText),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.all(Gap.l),
      helperMaxLines: 3,
      errorMaxLines: 3,
      border: border(AppColors.border),
      enabledBorder: border(const Color(0xFFC3CAD6)),
      focusedBorder: border(AppColors.navy, 2),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: AppColors.surface,
      selectedColor: AppColors.navy,
      side: const BorderSide(color: AppColors.border),
      labelStyle: text.bodyMedium,
      secondaryLabelStyle: text.bodyMedium?.copyWith(color: Colors.white),
      padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: 10),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: const Color(0xFFDFE6F2),
      height: 68,
      labelTextStyle: WidgetStatePropertyAll(text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.surface, surfaceTintColor: Colors.transparent),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
