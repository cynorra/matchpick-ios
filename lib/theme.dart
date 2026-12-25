import 'package:flutter/material.dart';

const ink = Color(0xFF050914);
const surface = Color(0xFF0E1628);
const surfaceHigh = Color(0xFF16213A);
const line = Color(0xFF233253);
const paper = Color(0xFFF4F7FB);
const paperDim = Color(0xFF9AABC6);
const paperFaint = Color(0xFF62718D);
const accent = Color(0xFF19E6A5);
const aqua = Color(0xFF12D6F0);
const violet = Color(0xFF7C6BFF);
const gold = Color(0xFFFFC857);
const accentSoft = Color(0x2619E6A5);
const accentOn = Color(0xFF03150F);
const ok = Color(0xFF5EEAA8);
const bad = Color(0xFFFF6B6B);

const accentGradient = LinearGradient(
    colors: [accent, aqua], begin: Alignment.topLeft, end: Alignment.bottomRight);

TextStyle display(double size, {Color color = paper, FontWeight weight = FontWeight.w800}) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.1, letterSpacing: -size * 0.025);

const caps = TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1.4, color: paperDim);

ThemeData appTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: ink,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    colorScheme: const ColorScheme.dark(
        primary: accent, onPrimary: accentOn, surface: surface, onSurface: paper, secondary: accent),
    textTheme: base.textTheme.apply(bodyColor: paper, displayColor: paper),
    pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.iOS: CupertinoPageTransitionsBuilder()}),
    inputDecorationTheme: InputDecorationTheme(
      hintStyle: const TextStyle(color: paperFaint),
      counterStyle: const TextStyle(color: paperFaint, fontSize: 11),
      filled: true,
      fillColor: const Color(0x66050914),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: line)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: accent, width: 1.5)),
    ),
    snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceHigh,
        elevation: 12,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16), side: const BorderSide(color: line)),
        contentTextStyle: const TextStyle(color: paper, fontWeight: FontWeight.w600)),
  );
}
