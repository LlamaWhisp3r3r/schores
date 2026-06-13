// ============================================================
// app_theme.dart
// Central theme definition for the Shores app.
//
// Design identity: coastal / beachside – sandy neutrals, ocean blues,
// sea-glass greens. Clean and airy with high legibility on both
// Android and iOS. Supports both light and dark modes.
// ============================================================

import 'package:flutter/material.dart';

class AppTheme {
  // ---- Palette ----
  static const Color oceanBlue = Color(0xFF1A6B8A);    // Primary action
  static const Color seafoam = Color(0xFF3DAA8A);      // Accent / complete
  static const Color sandDune = Color(0xFFF5EDD6);     // Background light
  static const Color driftwood = Color(0xFF7A6952);    // Text secondary
  static const Color deepSea = Color(0xFF0D3B52);      // Text primary dark
  static const Color waveWhite = Color(0xFFFBF9F5);    // Surface light
  static const Color coralRed = Color(0xFFE05C4B);     // Destructive/warning

  // Dark mode colours
  static const Color darkSurface = Color(0xFF0F2A38);
  static const Color darkBackground = Color(0xFF091E2A);
  static const Color darkCardSurface = Color(0xFF163347);

  // ------------------------------------
  // Light Theme
  // ------------------------------------
  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: oceanBlue,
          brightness: Brightness.light,
          primary: oceanBlue,
          secondary: seafoam,
          surface: waveWhite,
          background: sandDune,
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onBackground: deepSea,
          onSurface: deepSea,
        ),

        scaffoldBackgroundColor: sandDune,

        // AppBar: deep ocean with white text
        appBarTheme: const AppBarTheme(
          backgroundColor: oceanBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
          ),
        ),

        // Cards: white with subtle shadow
        cardTheme: CardThemeData(
          color: waveWhite,
          elevation: 2,
          shadowColor: deepSea.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        ),

        // Checkboxes: seafoam when checked
        checkboxTheme: CheckboxThemeData(
          fillColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return seafoam;
            return Colors.transparent;
          }),
          checkColor: WidgetStateProperty.all(Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
          side: const BorderSide(color: oceanBlue, width: 1.5),
        ),

        // Elevated buttons: ocean blue
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: oceanBlue,
            foregroundColor: Colors.white,
            elevation: 2,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            textStyle: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),

        // Text buttons: driftwood
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: driftwood,
            textStyle: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),

        // Input fields: clean underline style
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: waveWhite,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: oceanBlue, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: oceanBlue, width: 2),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: oceanBlue.withValues(alpha: 0.3), width: 1),
          ),
          labelStyle: const TextStyle(color: driftwood),
          hintStyle: TextStyle(color: driftwood.withValues(alpha: 0.6)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),

        // Dividers
        dividerTheme: DividerThemeData(
          color: driftwood.withValues(alpha: 0.15),
          thickness: 1,
        ),

        // List tiles
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        ),

        // Dropdown
        dropdownMenuTheme: DropdownMenuThemeData(
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: waveWhite,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),

        fontFamily: 'Roboto', // Fallback; Flutter uses system fonts on device
      );

  // ------------------------------------
  // Dark Theme
  // ------------------------------------
  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: oceanBlue,
          brightness: Brightness.dark,
          primary: const Color(0xFF4FB8D8),
          secondary: seafoam,
          surface: darkCardSurface,
          background: darkBackground,
          onPrimary: Colors.white,
          onSecondary: Colors.white,
          onBackground: Colors.white,
          onSurface: Colors.white,
        ),
        scaffoldBackgroundColor: darkBackground,
        appBarTheme: const AppBarTheme(
          backgroundColor: darkSurface,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: CardThemeData(
          color: darkCardSurface,
          elevation: 4,
          shadowColor: Colors.black45,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        ),
      );
}

// ------------------------------------
// Text styles – reusable across screens
// ------------------------------------
class AppTextStyles {
  static const TextStyle choreTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );

  static const TextStyle choresCompleted = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    decoration: TextDecoration.lineThrough,
    height: 1.3,
  );

  static const TextStyle assignedTo = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    color: AppTheme.driftwood,
  );

  static const TextStyle sectionHeader = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.8,
    color: AppTheme.driftwood,
  );

  static const TextStyle settingsLabel = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
  );
}
