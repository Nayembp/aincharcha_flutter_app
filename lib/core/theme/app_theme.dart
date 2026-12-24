import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppTheme {
  /// Clean, standard Bengali typography font (HindSiliguri - Modern & Normal)
  static const String fontBengali = 'HindSiliguri';

  /// Standard fallback chain for complete Bengali conjunct & Unicode digit support
  static const List<String> bengaliFontFallback = [
    'HindSiliguri',
    'SolaimanLipi',
    'NotoSansBengali',
    'sans-serif',
  ];

  /// Standard Bengali text style with proper ascender/descender leading to prevent clipping
  /// Smooth rounded typography with balanced medium weight (w500) and line-height for eye comfort
  static TextStyle bnStyle({
    FontWeight fontWeight = FontWeight.w500,
    double fontSize = 13.5,
    Color? color,
    double height = 1.45,
    double letterSpacing = 0.15,
  }) {
    return TextStyle(
      fontFamily: fontBengali,
      fontFamilyFallback: bengaliFontFallback,
      fontWeight: fontWeight,
      fontSize: fontSize,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
      leadingDistribution: TextLeadingDistribution.even,
    );
  }

  static ThemeData lightTheme({bool isGlass = true}) {
    final textTheme = TextTheme(
      displayLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 32, color: AppColors.lightTextPrimary, height: 1.25),
      displayMedium: bnStyle(fontWeight: FontWeight.bold, fontSize: 28, color: AppColors.lightTextPrimary, height: 1.25),
      displaySmall: bnStyle(fontWeight: FontWeight.bold, fontSize: 24, color: AppColors.lightTextPrimary, height: 1.25),
      headlineLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 24, color: AppColors.lightTextPrimary, height: 1.3),
      headlineMedium: bnStyle(fontWeight: FontWeight.bold, fontSize: 22, color: AppColors.lightTextPrimary, height: 1.3),
      headlineSmall: bnStyle(fontWeight: FontWeight.bold, fontSize: 19, color: AppColors.lightTextPrimary, height: 1.3),
      titleLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.lightTextPrimary, height: 1.3),
      titleMedium: bnStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: AppColors.lightTextPrimary, height: 1.35),
      titleSmall: bnStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.lightTextPrimary, height: 1.35),
      bodyLarge: bnStyle(fontWeight: FontWeight.w500, fontSize: 14.5, color: AppColors.lightTextPrimary, height: 1.48),
      bodyMedium: bnStyle(fontWeight: FontWeight.w500, fontSize: 13.5, color: AppColors.lightTextPrimary, height: 1.48),
      bodySmall: bnStyle(fontWeight: FontWeight.w500, fontSize: 12.0, color: AppColors.lightTextSecondary, height: 1.38),
      labelLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white, height: 1.3),
      labelMedium: bnStyle(fontWeight: FontWeight.w600, fontSize: 12.0, color: AppColors.lightTextPrimary, height: 1.3),
      labelSmall: bnStyle(fontWeight: FontWeight.w500, fontSize: 10.5, color: AppColors.lightTextSecondary, height: 1.2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: fontBengali,
      scaffoldBackgroundColor: isGlass ? const Color(0xFFF4F6FB) : AppColors.lightBackground,
      colorScheme: ColorScheme.light(
        primary: AppColors.primary,
        secondary: AppColors.secondary,
        surface: isGlass ? const Color(0xE8FFFFFF) : AppColors.lightSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSurface: AppColors.lightTextPrimary,
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: isGlass ? Colors.white.withValues(alpha: 0.90) : Colors.white,
        foregroundColor: AppColors.lightTextPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: bnStyle(
          fontWeight: FontWeight.bold,
          fontSize: 17,
          color: AppColors.lightTextPrimary,
          height: 1.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: isGlass ? const Color(0xE8FFFFFF) : AppColors.lightSurface,
        elevation: isGlass ? 1 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isGlass ? Colors.black.withValues(alpha: 0.07) : AppColors.lightCardBorder,
            width: 0.8,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF1F5F9),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.lightCardBorder, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
        hintStyle: bnStyle(color: AppColors.lightTextSecondary, fontSize: 12),
        labelStyle: bnStyle(color: AppColors.lightTextPrimary, fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: bnStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 3,
      ),
    );
  }

  static ThemeData darkTheme({bool isGlass = true}) {
    final textTheme = TextTheme(
      displayLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 32, color: AppColors.darkTextPrimary, height: 1.25),
      displayMedium: bnStyle(fontWeight: FontWeight.bold, fontSize: 28, color: AppColors.darkTextPrimary, height: 1.25),
      displaySmall: bnStyle(fontWeight: FontWeight.bold, fontSize: 24, color: AppColors.darkTextPrimary, height: 1.25),
      headlineLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 24, color: AppColors.darkTextPrimary, height: 1.3),
      headlineMedium: bnStyle(fontWeight: FontWeight.bold, fontSize: 22, color: AppColors.darkTextPrimary, height: 1.3),
      headlineSmall: bnStyle(fontWeight: FontWeight.bold, fontSize: 19, color: AppColors.darkTextPrimary, height: 1.3),
      titleLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.darkTextPrimary, height: 1.3),
      titleMedium: bnStyle(fontWeight: FontWeight.w600, fontSize: 15.5, color: AppColors.darkTextPrimary, height: 1.35),
      titleSmall: bnStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: AppColors.darkTextPrimary, height: 1.35),
      bodyLarge: bnStyle(fontWeight: FontWeight.w500, fontSize: 14.5, color: AppColors.darkTextPrimary, height: 1.48),
      bodyMedium: bnStyle(fontWeight: FontWeight.w500, fontSize: 13.5, color: AppColors.darkTextPrimary, height: 1.48),
      bodySmall: bnStyle(fontWeight: FontWeight.w500, fontSize: 12.0, color: AppColors.darkTextSecondary, height: 1.38),
      labelLarge: bnStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white, height: 1.3),
      labelMedium: bnStyle(fontWeight: FontWeight.w600, fontSize: 12.0, color: AppColors.darkTextPrimary, height: 1.3),
      labelSmall: bnStyle(fontWeight: FontWeight.w500, fontSize: 10.5, color: AppColors.darkTextSecondary, height: 1.2),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: fontBengali,
      scaffoldBackgroundColor: isGlass ? const Color(0xFF070A12) : AppColors.darkBackground,
      colorScheme: ColorScheme.dark(
        primary: AppColors.primaryLight,
        secondary: AppColors.secondary,
        surface: isGlass ? const Color(0xB8111827) : AppColors.darkSurface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSurface: AppColors.darkTextPrimary,
      ),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: isGlass ? const Color(0xFF0F172A).withValues(alpha: 0.90) : AppColors.darkSurface,
        foregroundColor: AppColors.darkTextPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: bnStyle(
          fontWeight: FontWeight.bold,
          fontSize: 17,
          color: AppColors.darkTextPrimary,
          height: 1.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: isGlass ? const Color(0xB8111827) : AppColors.darkSurface,
        elevation: isGlass ? 2 : 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isGlass ? Colors.white.withValues(alpha: 0.12) : AppColors.darkCardBorder,
            width: 0.8,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1E293B),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF334155), width: 1.0),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF334155), width: 1.0),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.primaryLight, width: 1.5),
        ),
        hintStyle: bnStyle(color: AppColors.darkTextSecondary, fontSize: 12),
        labelStyle: bnStyle(color: AppColors.darkTextPrimary, fontSize: 13),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryLight,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: bnStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryLight,
        foregroundColor: Colors.white,
        elevation: 3,
      ),
    );
  }
}