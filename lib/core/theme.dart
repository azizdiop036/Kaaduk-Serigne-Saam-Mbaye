import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  static const Color primary = Color(0xFF163C2C); // deep forest green
  static const Color secondary =
      Color(0xFFC9A24B); // muted gold, light mode accent
  static const Color mintAccent = Color(0xFF2EE6A6); // dark mode accent
  static const Color background = Color(0xFFFAF6EE); // warm cream
  static const Color darkBackground = Color(0xFF0C1F17);

  /// Accent color of the active theme: gold in light mode, mint in dark
  /// mode. Prefer it over [secondary].
  static Color accentOf(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? mintAccent : secondary;

  /// Extra colors for shortcut cards.
  static const List<Color> accents = [
    Color(0xFF163C2C), // deep forest green (primary)
    Color(0xFFC9A24B), // muted gold (secondary)
    Color(0xFFB2603D), // warm terracotta
    Color(0xFF2F5D45), // mid green
    Color(0xFF8C5B3D), // warm brown
    Color(0xFF3D6E8C), // muted slate blue
  ];

  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        secondary: secondary,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: background,
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(bodyColor: Colors.black, displayColor: Colors.black),
      primaryTextTheme: base.primaryTextTheme
          .apply(bodyColor: Colors.black, displayColor: Colors.black),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: background,
        foregroundColor: Colors.black,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        elevation: 0.5,
        margin: EdgeInsets.zero,
        shadowColor: Color(0x1A163C2C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: background,
        indicatorColor: secondary.withValues(alpha: 0.25),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  /// Slightly lighter than [darkBackground], for cards and the nav bar.
  static const Color darkSurface = Color(0xFF16291F);

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        secondary: mintAccent,
        brightness: Brightness.dark,
      ).copyWith(surface: darkSurface),
      scaffoldBackgroundColor: darkBackground,
    );
    return base.copyWith(
      textTheme: base.textTheme
          .apply(bodyColor: Colors.white, displayColor: Colors.white),
      primaryTextTheme: base.primaryTextTheme
          .apply(bodyColor: Colors.white, displayColor: Colors.white),
      appBarTheme: base.appBarTheme.copyWith(
        backgroundColor: darkBackground,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        color: darkSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: const StadiumBorder(),
      ),
      navigationBarTheme: base.navigationBarTheme.copyWith(
        backgroundColor: darkSurface,
        indicatorColor: mintAccent.withValues(alpha: 0.3),
      ),
      floatingActionButtonTheme: base.floatingActionButtonTheme.copyWith(
        backgroundColor: mintAccent,
        foregroundColor: primary,
      ),
    );
  }
}
