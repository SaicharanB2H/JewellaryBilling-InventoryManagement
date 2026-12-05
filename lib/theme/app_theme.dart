import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Brand & Luxury Tones
  static const Color midnightNavy = Color(0xFF0F172A); // Slate 900
  static const Color navySurface = Color(0xFF1E293B);  // Slate 800
  static const Color navyLight = Color(0xFF334155);    // Slate 700
  static const Color actionBlue = Color(0xFF1D4ED8);
  static const Color accentOnDark = Color(0xFFBFDBFE);

  // Gold & Metal Accents
  static const Color royalGold = Color(0xFFD4AF37);    // 24K Classic Gold
  static const Color warmGold = Color(0xFFC59B27);     // Rich antique gold for buttons & actions
  static const Color goldLight = Color(0xFFFFFBEB);    // Warm gold tint for background cards
  static const Color goldBorder = Color(0xFFFDE68A);   // Amber 200 border

  // Silver Tones
  static const Color silver = Color(0xFF94A3B8);       // Slate 400
  static const Color silverLight = Color(0xFFF1F5F9);  // Slate 100
  static const Color silverBorder = Color(0xFFCBD5E1); // Slate 300

  // Canvas & Surfaces
  static const Color scaffoldBg = Color(0xFFF8FAFC);   // Crisp, clean Slate 50
  static const Color cardBg = Colors.white;
  static const Color border = Color(0xFFE2E8F0);       // Slate 200

  // Typography
  static const Color textPrimary = Color(0xFF0F172A);  // Maximum contrast
  static const Color textSecondary = Color(0xFF475569);// Slate 600
  static const Color textMuted = Color(0xFF64748B);    // Slate 500

  // Semantic Status
  static const Color success = Color(0xFF10B981);      // Emerald 500
  static const Color successBg = Color(0xFFECFDF5);    // Emerald 50
  static const Color warning = Color(0xFFF59E0B);      // Amber 500
  static const Color warningBg = Color(0xFFFFFBEB);    // Amber 50
  static const Color danger = Color(0xFFEF4444);       // Red 500
  static const Color dangerBg = Color(0xFFFEF2F2);     // Red 50
  static const Color info = Color(0xFF3B82F6);         // Blue 500
  static const Color infoBg = Color(0xFFEFF6FF);       // Blue 50

  // Gradients
  static const LinearGradient navyGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [midnightNavy, navySurface],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD4AF37), Color(0xFFB48324)],
  );
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      primaryColor: AppColors.midnightNavy,
      scaffoldBackgroundColor: AppColors.scaffoldBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.actionBlue,
        primary: AppColors.midnightNavy,
        onPrimary: Colors.white,
        secondary: AppColors.actionBlue,
        onSecondary: Colors.white,
        surface: AppColors.cardBg,
        error: AppColors.danger,
      ),

      // Professional Midnight Navy AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.midnightNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: GoogleFonts.playfairDisplay(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.3,
        ),
      ),

      // High-End Card Theme with subtle border and gentle shadow
      cardTheme: CardThemeData(
        elevation: 1.5,
        shadowColor: AppColors.midnightNavy.withValues(alpha: 0.06),
        color: AppColors.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),

      // Premium Elevated Buttons
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.midnightNavy,
          foregroundColor: Colors.white,
          elevation: 1.5,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.lato(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            letterSpacing: 0.3,
          ),
        ),
      ),

      // Outlined Buttons
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.midnightNavy,
          side: const BorderSide(color: AppColors.border, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),

      // Text Buttons
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.actionBlue,
          textStyle: GoogleFonts.lato(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),

      // Floating Action Button
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.midnightNavy,
        foregroundColor: Colors.white,
        elevation: 3,
      ),

      // Clean, High-Contrast Text Theme
      textTheme: GoogleFonts.latoTextTheme(
        const TextTheme(
          displayLarge: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
          displayMedium: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
          titleLarge: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
          titleMedium: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600),
          titleSmall: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
          bodyLarge: TextStyle(color: AppColors.textPrimary, fontSize: 16),
          bodyMedium: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          bodySmall: TextStyle(color: AppColors.textMuted, fontSize: 12),
        ),
      ),

      // Input Decoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.silverBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.actionBlue, width: 2),
        ),
        labelStyle: GoogleFonts.lato(color: AppColors.textMuted, fontSize: 14),
        hintStyle: GoogleFonts.lato(color: AppColors.silver, fontSize: 14),
      ),

      // Clean Dividers
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),

      // Dialog Theme
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
      ),
    );
  }
}
