import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract class AppTextStyles {
  static final textTheme = TextTheme(
    displayLarge: _s(57, FontWeight.w500, letterSpacing: -1),
    headlineLarge: _s(32, FontWeight.w700, letterSpacing: -0.8),
    headlineMedium: _s(28, FontWeight.w700, letterSpacing: -0.6),
    headlineSmall: _s(24, FontWeight.w700, letterSpacing: -0.4),
    titleLarge: _s(22, FontWeight.w700, letterSpacing: -0.3),
    titleMedium: _s(16, FontWeight.w600, letterSpacing: -0.1),
    titleSmall: _s(14, FontWeight.w600),
    bodyLarge: _s(16, FontWeight.w400, height: 1.5),
    bodyMedium: _s(14, FontWeight.w400, height: 1.45),
    bodySmall: _s(12, FontWeight.w400, height: 1.4),
    labelLarge: _s(14, FontWeight.w600),
    labelMedium: _s(12, FontWeight.w600, letterSpacing: 0.1),
    labelSmall: _s(11, FontWeight.w600, letterSpacing: 0.15),
  );

  static final labelLarge = _s(14, FontWeight.w600);
  static final labelMedium = _s(12, FontWeight.w600, letterSpacing: 0.1);
  static final labelSmall = _s(11, FontWeight.w600, letterSpacing: 0.15);
  static final bodyLarge = _s(16, FontWeight.w400, height: 1.5);
  static final bodyMedium = _s(14, FontWeight.w400, height: 1.45);
  static final bodySmall = _s(12, FontWeight.w400, height: 1.4);
  static final titleLarge = _s(22, FontWeight.w700, letterSpacing: -0.3);

  static TextStyle _s(
    double size,
    FontWeight weight, {
    double? letterSpacing,
    double? height,
  }) => GoogleFonts.manrope(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    height: height,
  );
}
