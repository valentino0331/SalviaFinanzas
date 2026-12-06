import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class RusticTheme {
  // Paleta de Colores Salvia (Unificada al estilo Ahorros)
  static const Color background = Color(0xFFF3F6F3);     // Fondo suave orgánico y fresco
  static const Color cardBg = Color(0xFFFFFFFF);         // Blanco puro para tarjetas
  static const Color primaryGreen = Color(0xFF132A1D);    // Verde esmeralda oscuro / bosque
  static const Color accentGreen = Color(0xFF00E676);     // Verde brillante de acento / online
  static const Color secondaryGreen = Color(0xFF285038);  // Verde medio elegante
  static const Color mintGreen = Color(0xFFA7C957);       // Menta suave
  static const Color softPillBg = Color(0xFFE4EDE5);      // Fondo suave para cápsulas e iconos
  static const Color darkCardBg = Color(0xFF1D3828);      // Fondo para Hero Cards oscuras
  static const Color terracotta = Color(0xFFD97757);      // Acento cálido
  static const Color darkText = Color(0xFF132A1D);        // Texto oscuro estilo Ahorros
  static const Color lightText = Color(0xFF758A7A);       // Gris salvia para subtítulos
  static const Color alertRed = Color(0xFFD94841);        // Rojo de advertencia moderno
  static const Color borderLight = Color(0xFFE7ECE7);     // Bordes sutiles estilo Ahorros

  static TextStyle get handwrittenStyle {
    return GoogleFonts.caveat(
      fontSize: 24,
      fontWeight: FontWeight.bold,
      color: darkText,
    );
  }

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      primaryColor: primaryGreen,
      colorScheme: const ColorScheme.light(
        primary: primaryGreen,
        secondary: secondaryGreen,
        surface: cardBg,
        error: alertRed,
      ),
      textTheme: TextTheme(
        headlineLarge: GoogleFonts.outfit(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: darkText,
        ),
        headlineMedium: GoogleFonts.outfit(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: darkText,
        ),
        titleLarge: GoogleFonts.outfit(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: darkText,
        ),
        bodyLarge: GoogleFonts.outfit(
          fontSize: 16,
          fontWeight: FontWeight.normal,
          color: darkText,
        ),
        bodyMedium: GoogleFonts.outfit(
          fontSize: 14,
          color: lightText,
        ),
        labelLarge: GoogleFonts.outfit(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: borderLight, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF3F6F3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: secondaryGreen, width: 1.5),
        ),
        hintStyle: GoogleFonts.outfit(color: lightText.withOpacity(0.75)),
      ),
      buttonTheme: const ButtonThemeData(
        buttonColor: primaryGreen,
        textTheme: ButtonTextTheme.primary,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primaryGreen,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
    );
  }
}
