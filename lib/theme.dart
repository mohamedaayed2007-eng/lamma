import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const kViolet = Color(0xFF6C4DFF);
const kTeal = Color(0xFF00C2A8);
const kGradient = LinearGradient(
  colors: [Color(0xFF7B5CFF), Color(0xFF4F7BFF)],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final base = ThemeData(brightness: b, useMaterial3: true);
  final scheme = ColorScheme.fromSeed(seedColor: kViolet, brightness: b);
  final bg = dark ? const Color(0xFF0E0F14) : const Color(0xFFF6F5FB);
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    textTheme: GoogleFonts.cairoTextTheme(base.textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: GoogleFonts.cairo(
          fontSize: 26, fontWeight: FontWeight.w800, color: scheme.onSurface),
    ),
  );
}
