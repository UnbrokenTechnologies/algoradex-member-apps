import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const Color deepNavy = Color(0xFF0B1933);
  static const Color ink = Color(0xFF101B30);
  static const Color teal = Color(0xFF00776F);
  static const Color offWhite = Color(0xFFF4F7FB);
  static const Color white = Color(0xFFFFFFFF);

  /// Reserved strictly for details on dark backgrounds (e.g., Navy balance card / dark surfaces).
  static const Color mintOnDark = Color(0xFF39DBA5);

  static const Color darkSurface = Color(0xFF13223D);
  static const Color darkCard = Color(0xFF182A49);
  static const Color lightBorder = Color(0xFFDDE5F0);
  static const Color darkBorder = Color(0xFF283B5E);

  static const Color successLight = Color(0xFF0E7C5B);
  static const Color successDark = Color(0xFF39DBA5);
  static const Color warningLight = Color(0xFFB45309);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color dangerLight = Color(0xFFC81E1E);
  static const Color dangerDark = Color(0xFFF87171);
  static const Color mutedLight = Color(0xFF526179);
  static const Color mutedDark = Color(0xFFA7B6CC);
}

class AppSpacing {
  const AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double page = 20;
  static const double lg = 24;
  static const double xl = 32;
  static const double radius = 16;
  static const double touchMin = 48;
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.teal,
      onPrimary: AppColors.white,
      primaryContainer: Color(0xFFD9F2EE),
      onPrimaryContainer: AppColors.deepNavy,
      secondary: AppColors.deepNavy,
      onSecondary: AppColors.white,
      secondaryContainer: Color(0xFFE3EAF4),
      onSecondaryContainer: AppColors.deepNavy,
      tertiary: AppColors.ink,
      onTertiary: AppColors.white,
      error: AppColors.dangerLight,
      onError: AppColors.white,
      surface: AppColors.white,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.mutedLight,
      outline: AppColors.lightBorder,
      outlineVariant: Color(0xFFE8EEF6),
      surfaceContainerLowest: AppColors.white,
      surfaceContainerLow: AppColors.offWhite,
      surfaceContainer: AppColors.offWhite,
      surfaceContainerHigh: Color(0xFFEBF0F7),
      surfaceContainerHighest: Color(0xFFE2E9F3),
    );
    return _baseTheme(scheme, isDark: false);
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.teal,
      onPrimary: AppColors.white,
      primaryContainer: Color(0xFF0A4742),
      onPrimaryContainer: AppColors.mintOnDark,
      secondary: AppColors.mintOnDark,
      onSecondary: AppColors.deepNavy,
      secondaryContainer: AppColors.darkCard,
      onSecondaryContainer: AppColors.offWhite,
      tertiary: AppColors.mintOnDark,
      onTertiary: AppColors.deepNavy,
      error: AppColors.dangerDark,
      onError: AppColors.deepNavy,
      surface: AppColors.darkSurface,
      onSurface: AppColors.offWhite,
      onSurfaceVariant: AppColors.mutedDark,
      outline: AppColors.darkBorder,
      outlineVariant: Color(0xFF203252),
      surfaceContainerLowest: AppColors.deepNavy,
      surfaceContainerLow: AppColors.ink,
      surfaceContainer: AppColors.darkSurface,
      surfaceContainerHigh: AppColors.darkCard,
      surfaceContainerHighest: Color(0xFF213659),
    );
    return _baseTheme(scheme, isDark: true);
  }

  static ThemeData _baseTheme(ColorScheme scheme, {required bool isDark}) {
    final scaffoldBg = isDark ? AppColors.deepNavy : AppColors.offWhite;
    final cardColor = isDark ? AppColors.darkSurface : AppColors.white;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textColor = scheme.onSurface;
    final mutedColor = scheme.onSurfaceVariant;

    final baseTextTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: textColor,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textColor,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: textColor,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: textColor,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: textColor,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: mutedColor,
      ),
      labelLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'SF Pro Text', 'sans-serif'],
      textTheme: baseTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.deepNavy : AppColors.white,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: borderColor, width: 1)),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.ink : AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: const BorderSide(color: AppColors.teal, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide(color: scheme.error),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          borderSide: BorderSide(color: borderColor.withValues(alpha: 0.6)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.touchMin),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, AppSpacing.touchMin),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: borderColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSpacing.touchMin, AppSpacing.touchMin),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: isDark ? AppColors.ink : AppColors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.teal.withValues(alpha: isDark ? 0.25 : 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? (isDark ? AppColors.mintOnDark : AppColors.teal)
                : mutedColor,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected
                ? (isDark ? AppColors.mintOnDark : AppColors.teal)
                : mutedColor,
          );
        }),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
