import 'package:flutter/material.dart';

class AppTheme {
  static const seed = Color(0xFF1E88E5);  // civic blue

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
        appBarTheme: const AppBarTheme(centerTitle: false),
      );
}
