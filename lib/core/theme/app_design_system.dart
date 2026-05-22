import 'package:flutter/material.dart';

/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
///  AppDesignSystem — The Visual Source of Truth 🎨
/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
/// Following "Minimal Professional" principles:
/// 1. Consistency > Creativity.
/// 2. Semantic reasoning for colors and text.
/// 3. Fixed rhythm (12, 16, 20).
/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

class AppColors {
  // Primary Palette
  static const Color primary = Color(0xFFFFB300); // Golden Amber
  static const Color primarySoft = Color(0x1AFFB300); // 10% Opacity
  
  // Semantic Backgrounds
  static const Color bgLight = Color(0xFFF8FAFC);
  static const Color bgDark = Color(0xFF020617);
  
  // Surfaces (Cards, Containers)
  static const Color surfaceLight = Colors.white;
  static const Color surfaceDark = Color(0xFF111827);
  
  // Border & Divider
  static Color borderLight = Colors.black.withValues(alpha: 0.05);
  static Color borderDark = Colors.white.withValues(alpha: 0.05);
  
  // Text Colors
  static const Color textPrimaryLight = Color(0xFF1E293B);
  static const Color textSecondaryLight = Color(0xFF64748B);
  static const Color textPrimaryDark = Color(0xFFF1F5F9);
  static const Color textSecondaryDark = Color(0xFF94A3B8);
  
  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color error = danger;
  static const Color secondary = Color(0xFF3B82F6);
}

class AppTextStyles {
  // Headings
  static const TextStyle h1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.0,
  );
  
  static const TextStyle h2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  // Titles
  static const TextStyle titleLarge = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );
  
  static const TextStyle titleMedium = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  // Body
  static const TextStyle bodyLarge = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
  );
  
  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  // Labels & Captions
  static const TextStyle labelSmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );
  
  static const TextStyle caption = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w400,
  );
}

class AppRadius {
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  
  static BorderRadius borderRadiusSm = BorderRadius.circular(sm);
  static BorderRadius borderRadiusMd = BorderRadius.circular(md);
  static BorderRadius borderRadiusLg = BorderRadius.circular(lg);
  static BorderRadius borderRadiusXl = BorderRadius.circular(xl);
}

class AppSpacing {
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
}

class AppShadows {
  static List<BoxShadow> subtle = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.03),
      blurRadius: 10,
      offset: const Offset(0, 4),
    ),
  ];
}

class AppThemeAnimations {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 350);
  static const Curve curve = Curves.easeInOutCubic;
}

/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
/// Context Extensions for easy access
/// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
extension AppThemeExt on BuildContext {
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  
  // Background & Surface
  Color get bgColor => isDarkMode ? AppColors.bgDark : AppColors.bgLight;
  Color get surfaceColor => isDarkMode ? AppColors.surfaceDark : AppColors.surfaceLight;
  Color get borderColor => isDarkMode ? AppColors.borderDark : AppColors.borderLight;
  
  // Text Colors
  Color get textPrimary => isDarkMode ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
  Color get textSecondary => isDarkMode ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
  
  // Quick Text Styles
  TextStyle get h1 => AppTextStyles.h1.copyWith(color: textPrimary);
  TextStyle get h2 => AppTextStyles.h2.copyWith(color: textPrimary);
  TextStyle get titleLarge => AppTextStyles.titleLarge.copyWith(color: textPrimary);
  TextStyle get titleMedium => AppTextStyles.titleMedium.copyWith(color: textPrimary);
  TextStyle get bodyMedium => AppTextStyles.bodyMedium.copyWith(color: textPrimary);
  TextStyle get bodySmall => AppTextStyles.bodyMedium.copyWith(color: textSecondary, fontSize: 13);
  TextStyle get labelSmall => AppTextStyles.labelSmall.copyWith(color: textSecondary);
  TextStyle get caption => AppTextStyles.caption.copyWith(color: textSecondary);
}
