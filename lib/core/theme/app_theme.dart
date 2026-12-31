import 'package:flutter/material.dart';
import 'app_colors.dart';

export 'app_colors.dart';

abstract final class AppTheme {
  // Retain the original theme entry point for existing embedders.
  static ThemeData get light => wave;

  static final ThemeData wave = _build();

  static ThemeData _build() {
    const scheme = ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: AppColors.textOnAccent,
      secondary: AppColors.secondary,
      onSecondary: AppColors.textOnAccent,
      tertiary: AppColors.success,
      onTertiary: AppColors.textOnAccent,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.surfacePrimary,
      surfaceContainer: AppColors.surface,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.border,
      outlineVariant: AppColors.divider,
      error: AppColors.error,
      onError: AppColors.textOnAccent,
    );

    const title = TextStyle(
        fontFamily: 'Manrope',
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.16,
        letterSpacing: -.8,
        color: AppColors.textPrimary);
    const label = TextStyle(
        fontFamily: 'Onest',
        fontFamilyFallback: ['NotoMusic'],
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: -.25);
    final curve =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(21));
    final border = OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: AppColors.border));
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      fontFamily: 'Onest',
      fontFamilyFallback: const ['NotoMusic'],
      disabledColor: AppColors.textDisabled,
      textTheme: TextTheme(
        displaySmall:
            title.copyWith(fontSize: 38, letterSpacing: -1.35, height: 1.1),
        headlineMedium: title.copyWith(fontSize: 32),
        headlineSmall: title,
        titleLarge: title.copyWith(fontSize: 21, letterSpacing: -.5),
        titleMedium: label.copyWith(color: AppColors.textPrimary, fontSize: 17),
        bodyLarge: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            height: 1.4,
            letterSpacing: -.15),
        bodyMedium: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
            height: 1.38,
            letterSpacing: -.1),
        labelLarge: label.copyWith(fontSize: 15),
        labelMedium: label.copyWith(fontSize: 12, color: AppColors.textMuted),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        centerTitle: true,
        titleTextStyle:
            label.copyWith(color: AppColors.textPrimary, fontSize: 17),
        actionsIconTheme: const IconThemeData(color: AppColors.primary),
      ),
      cardTheme: CardThemeData(
          color: AppColors.surface,
          elevation: 0,
          margin: EdgeInsets.zero,
          shape:
              curve.copyWith(side: const BorderSide(color: AppColors.divider))),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnAccent,
              disabledBackgroundColor: AppColors.disabled,
              disabledForegroundColor: AppColors.textDisabled,
              textStyle: label)),
      elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.textOnAccent,
              elevation: 0,
              disabledBackgroundColor: AppColors.disabled,
              disabledForegroundColor: AppColors.textDisabled,
              minimumSize: const Size(48, 52),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              textStyle: label)),
      outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              disabledForegroundColor: AppColors.textDisabled,
              minimumSize: const Size(48, 50),
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              textStyle: label,
              shape: curve)),
      inputDecorationTheme: InputDecorationTheme(
        fillColor: AppColors.surface,
        filled: true,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
            borderSide: const BorderSide(color: AppColors.primary, width: 1.4)),
        errorBorder: border.copyWith(
            borderSide: const BorderSide(color: AppColors.error)),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primary,
        labelStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary),
        secondaryLabelStyle: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textOnAccent),
        side: BorderSide.none,
        shape: StadiumBorder(),
        showCheckmark: false,
      ),
      listTileTheme: const ListTileThemeData(
          iconColor: AppColors.textMuted,
          textColor: AppColors.textPrimary,
          contentPadding: EdgeInsets.symmetric(horizontal: 16)),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: AppColors.primary,
        indicatorShape: const StadiumBorder(),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
              fontFamily: 'Onest',
              fontSize: 11.5,
              height: 1.16,
              letterSpacing: -.15,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? AppColors.primary : AppColors.textMuted);
        }),
      ),
      dividerTheme:
          const DividerThemeData(color: AppColors.divider, thickness: 1),
      snackBarTheme: SnackBarThemeData(
          backgroundColor: AppColors.darkCard,
          contentTextStyle: const TextStyle(
              color: AppColors.textPrimary, fontFamily: 'Onest'),
          behavior: SnackBarBehavior.floating,
          shape: curve),
    );
  }
}
