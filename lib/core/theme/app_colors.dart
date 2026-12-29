import 'package:flutter/material.dart';

class ThemePalette {
  final String key;
  final String nameBn;
  final Color primary;
  final Color primaryLight;
  final Color primaryDark;
  final Color secondary;
  final Color accent;
  final List<Color> lightGradient;
  final List<Color> darkGradient;

  const ThemePalette({
    required this.key,
    required this.nameBn,
    required this.primary,
    required this.primaryLight,
    required this.primaryDark,
    required this.secondary,
    required this.accent,
    required this.lightGradient,
    required this.darkGradient,
  });
}

class AppColors {
  // Available Presets
  static final Map<String, ThemePalette> palettes = {
    'aincharcha_brand': const ThemePalette(
      key: 'aincharcha_brand',
      nameBn: 'আইনচর্চা অফিসিয়াল লোগো থিম (ন্যাভি ব্লু ও লাল)',
      primary: Color(0xFF0F2A4A),      // Official Judicial Navy Blue
      primaryLight: Color(0xFF0284C7), // Sky Blue Scales
      primaryDark: Color(0xFF0B1E35),  // Deep Night Navy
      secondary: Color(0xFFDC2626),    // Red Brand Badge
      accent: Color(0xFF0D9488),       // Teal
      lightGradient: [Color(0xFFF0F6FF), Color(0xFFE2E8F0)],
      darkGradient: [Color(0xFF0B1E35), Color(0xFF070E1A)],
    ),
    'emerald': const ThemePalette(
      key: 'emerald',
      nameBn: '১০এমএস এমারেল্ড (১০ মিনিট স্কুল স্টাইল)',
      primary: Color(0xFF0E8345),      // 10MS Fresh Emerald
      primaryLight: Color(0xFF10B981), // Mint
      primaryDark: Color(0xFF065F38),  // Deep Forest
      secondary: Color(0xFFF97316),    // Energetic Orange
      accent: Color(0xFF059669),
      lightGradient: [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
      darkGradient: [Color(0xFF064E3B), Color(0xFF022C22)],
    ),
    'sapphire': const ThemePalette(
      key: 'sapphire',
      nameBn: 'রয়্যাল স্যাফায়ার (আইনচর্চা ক্লাসিক)',
      primary: Color(0xFF022F97),      // Aincharcha Classic Sapphire
      primaryLight: Color(0xFF1D4ED8), // Vibrant Blue
      primaryDark: Color(0xFF011C5E),
      secondary: Color(0xFF3B82F6),
      accent: Color(0xFF2563EB),
      lightGradient: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
      darkGradient: [Color(0xFF011C5E), Color(0xFF0F172A)],
    ),
    'amethyst': const ThemePalette(
      key: 'amethyst',
      nameBn: 'এক্সিকিউটিভ অ্যামিথিস্ট (মর্ডান ভায়োলেট)',
      primary: Color(0xFF6366F1),      // Indigo/Purple
      primaryLight: Color(0xFF8B5CF6), // Amethyst
      primaryDark: Color(0xFF4338CA),
      secondary: Color(0xFFEC4899),    // Rose Pink
      accent: Color(0xFFA855F7),
      lightGradient: [Color(0xFFF5F3FF), Color(0xFFEDE9FE)],
      darkGradient: [Color(0xFF31104B), Color(0xFF180828)],
    ),
    'ruby': const ThemePalette(
      key: 'ruby',
      nameBn: 'ক্রিমসন রুবি (প্রিমিয়াম প্যাশন)',
      primary: Color(0xFFBE123C),      // Deep Ruby
      primaryLight: Color(0xFFE11D48), // Crimson Rose
      primaryDark: Color(0xFF881337),
      secondary: Color(0xFFF59E0B),    // Amber Gold
      accent: Color(0xFFF43F5E),
      lightGradient: [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
      darkGradient: [Color(0xFF4C0519), Color(0xFF26020C)],
    ),
  };

  // Currently Active Theme Palette (Default to Aincharcha Official Brand Theme)
  static ThemePalette currentPalette = palettes['aincharcha_brand']!;

  static void setPalette(String key) {
    if (palettes.containsKey(key)) {
      currentPalette = palettes[key]!;
    }
  }

  // Dynamic Theme Resolvers (Dark-mode aware for high contrast)
  static Color get primary => currentPalette.primary;
  static Color get primaryLight => currentPalette.primaryLight;
  static Color get primaryDark => currentPalette.primaryDark;
  static Color get secondary => currentPalette.secondary;
  static Color get accent => currentPalette.accent;

  static Color primaryFor(bool isDark) => isDark ? currentPalette.primaryLight : currentPalette.primary;

  // Status & Semantic Colors
  static const Color success = Color(0xFF10B981); // Emerald
  static const Color warning = Color(0xFFF59E0B); // Amber
  static const Color error = Color(0xFFEF4444);   // Crimson
  static const Color liveAlert = Color(0xFFDC2626); // Live Red

  // Dark Theme Tokens (Deep High-Contrast Slate)
  static const Color darkBackground = Color(0xFF070A12);
  static const Color darkSurface = Color(0xFF111827);
  static const Color darkCard = Color(0xCC111827); // Translucent Frosted Glass
  static const Color darkCardBorder = Color(0xFF334155); // High Contrast Glass Border
  static const Color darkTextPrimary = Color(0xFFFFFFFF); // Pure Crisp White
  static const Color darkTextSecondary = Color(0xFFCBD5E1); // Bright Visible Slate White

  // Light Theme Tokens (Crisp Frosted Alabaster)
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xF7FFFFFF); // Translucent Frosted White
  static const Color lightCardBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);

  // Glassmorphism System
  static Color glassBackground(bool isDark) =>
      isDark ? const Color(0xB8111827) : const Color(0xE8FFFFFF);

  static Color glassBorder(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.07);

  static BoxDecoration glassCardDecoration({
    required bool isDark,
    bool isGlass = true,
    double radius = 14,
    Color? borderColor,
    Color? fillColor,
    bool showGlow = false,
  }) {
    if (!isGlass) {
      return BoxDecoration(
        color: fillColor ?? (isDark ? darkSurface : Colors.white),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? (isDark ? darkCardBorder : lightCardBorder),
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      );
    }

    return BoxDecoration(
      color: fillColor ?? glassBackground(isDark),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? glassBorder(isDark),
        width: 0.8,
      ),
      boxShadow: [
        BoxShadow(
          color: isDark ? Colors.black.withValues(alpha: 0.35) : const Color(0x0A000000),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
        if (showGlow)
          BoxShadow(
            color: primary.withValues(alpha: 0.08),
            blurRadius: 20,
            spreadRadius: 1,
          ),
      ],
    );
  }
}