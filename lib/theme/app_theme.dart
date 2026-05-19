import 'package:flutter/material.dart';

class AppTheme {
  // Ocean-inspired color palette
  static const Color primaryBlue = Color(0xFF0369A1);      // Main interactive elements
  static const Color secondaryCyan = Color(0xFF06B6D4);    // Secondary actions
  static const Color accentTeal = Color(0xFF14B8A6);       // Accent elements
  static const Color background = Color(0xFFF0F9FF);       // Light blue background
  static const Color foregroundText = Color(0xFF0C4A6E);   // Dark blue for text
  static const Color muted = Color(0xFFE0F2FE);            // Lighter backgrounds for cards
  static const Color mutedForeground = Color(0xFF0E7490);  // Secondary text
  static const Color border = Color(0xFFBAE6FD);           // Light blue borders
  static const Color destructive = Color(0xFFDC2626);      // Error states
  static const Color sidebar = Color(0xFF075985);          // Dark blue sidebar
  static const Color sidebarForeground = Color(0xFFF0F9FF); // Light text on sidebar

  // Chart colors
  static const List<Color> chartColors = [
    primaryBlue,
    secondaryCyan,
    accentTeal,
    Color(0xFF10B981), // Green
    Color(0xFF3B82F6), // Blue
  ];

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    primaryColor: primaryBlue,
    scaffoldBackgroundColor: background,
    colorScheme: const ColorScheme.light(
      primary: primaryBlue,
      secondary: secondaryCyan,
      tertiary: accentTeal,
      surface: muted,
      error: destructive,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: foregroundText,
    ),
    
    // Text theme
    textTheme: const TextTheme(
      displayLarge: TextStyle(color: foregroundText),
      displayMedium: TextStyle(color: foregroundText),
      displaySmall: TextStyle(color: foregroundText),
      headlineLarge: TextStyle(color: foregroundText),
      headlineMedium: TextStyle(color: foregroundText),
      headlineSmall: TextStyle(color: foregroundText),
      titleLarge: TextStyle(color: foregroundText),
      titleMedium: TextStyle(color: foregroundText),
      titleSmall: TextStyle(color: foregroundText),
      bodyLarge: TextStyle(color: foregroundText),
      bodyMedium: TextStyle(color: foregroundText),
      bodySmall: TextStyle(color: mutedForeground),
      labelLarge: TextStyle(color: foregroundText),
      labelMedium: TextStyle(color: foregroundText),
      labelSmall: TextStyle(color: foregroundText),
    ),

    // Card theme
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10), // 0.625rem = 10px
        side: const BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
    ),

    // App bar theme
    appBarTheme: const AppBarTheme(
      backgroundColor: background,
      foregroundColor: foregroundText,
      elevation: 0,
      centerTitle: false,
    ),

    // Button themes
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        minimumSize: const Size(120, 40),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: primaryBlue,
        side: const BorderSide(color: primaryBlue),
        minimumSize: const Size(120, 40),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: primaryBlue,
        minimumSize: const Size(120, 40),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    ),

    // Input decoration theme
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: primaryBlue, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: destructive),
      ),
      labelStyle: const TextStyle(color: foregroundText),
      hintStyle: const TextStyle(color: mutedForeground),
    ),

    // Divider theme
    dividerTheme: const DividerThemeData(
      color: border,
      thickness: 1,
      space: 1,
    ),
  );
}