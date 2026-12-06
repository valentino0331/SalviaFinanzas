import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';


class AppColors {
  static const Color background = Color(0xFFF3F6F3);
  static const Color card = Color(0xFFFFFFFF);
  static const Color heroStart = Color(0xFF1D3828);
  static const Color heroEnd = Color(0xFF335841);
  static const Color brandGreen = Color(0xFF285038);
  static const Color actionGreen = Color(0xFF2B4434);
  static const Color pillGreen = Color(0xFFE4EDE5);
  static const Color ringTrack = Color(0xFFE4EDE5);
  static const Color textDark = Color(0xFF132A1D);
  static const Color textMuted = Color(0xFF758A7A);
  static const Color border = Color(0xFFE7ECE7);
  static const Color danger = Color(0xFFD94841);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brandGreen,
      surface: AppColors.card,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.outfitTextTheme(base.textTheme).apply(
      bodyColor: AppColors.textDark,
      displayColor: AppColors.textDark,
    ),
  );
}
