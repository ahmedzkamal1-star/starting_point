import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // الهوية البصرية الجديدة: Luxury Golden Premium 👑✨
  static const Color primaryColor = Color(0xFFFFB300); // Golden Amber
  static const Color accentColor = Color(0xFFFFD700); // Gold
  static const Color backgroundDark = Color(0xFF0F0F0F); 
  static const Color surfaceDark = Color(0xFF1A1A1A); 
  
  // Elite Colors 👑
  static const Color royalGold = Color(0xFFD4AF37);
  static const Color deepObsidian = Color(0xFF0A0A0A);
  static const Color pearlSilver = Color(0xFFC0C0C0); 
  static const Color white05 = Color(0x0DFFFFFF); // Colors.white.withValues(alpha: 0.05)

  // Luxury Gold Gradients
  static const Gradient primaryGradient = LinearGradient(
    colors: [primaryColor, Color(0xFFE69B00)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      brightness: Brightness.light,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: const Color(0xFFF1F5F9), // Slate 100 for better contrast
      textTheme: GoogleFonts.cairoTextTheme(),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: primaryColor),
        titleTextStyle: TextStyle(color: Color(0xFF1E293B), fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 10,
        shadowColor: Colors.black.withValues(alpha: 0.04),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      colorScheme: const ColorScheme.light(
        primary: primaryColor,
        secondary: Color(0xFF0EA5E9),
        surface: Colors.white,
      ),
      useMaterial3: true,
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundDark,
      cardColor: surfaceDark,
      textTheme: GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: backgroundDark,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: primaryColor),
        titleTextStyle: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 0, // No shadow in dark mode, use border
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: const BorderSide(color: Colors.white10)),
      ),
      colorScheme: const ColorScheme.dark(
        primary: primaryColor,
        secondary: accentColor,
        surface: surfaceDark,
        onSurface: Colors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          elevation: 8,
          shadowColor: primaryColor.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      useMaterial3: true,
    );
  }
}
