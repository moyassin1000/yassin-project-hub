import 'package:flutter/material.dart';

ThemeData noorTheme(Brightness brightness, {bool paper = false}) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff14796f),
    brightness: brightness,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: paper ? const Color(0xfff8efe1) : null,
    appBarTheme: const AppBarTheme(centerTitle: false),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    cardTheme: const CardThemeData(elevation: 0, margin: EdgeInsets.only(bottom: 12)),
  );
}
