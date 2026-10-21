import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Warna utama Pawku — pakai ini di seluruh app biar konsisten,
/// jangan hardcode Color(0xFF...) lagi di masing-masing screen.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFFE87D2F); // oranye jejak kaki
  static const Color primaryDark = Color(0xFFC9611A);
  static const Color primarySoft = Color(0xFFFCE3CC); // background ikon/chip
  static const Color background = Color(0xFFFDF3E7); // krem
  static const Color surface = Colors.white; // kartu selalu putih bersih
  static const Color textPrimary = Color(0xFF5E2F20); // cokelat tua
  static const Color textSecondary = Color(0xFF8C6B5D);
  static const Color dotInactive = Color(0xFFE9D5C2);
  static const Color divider = Color(0xFFF0E0D0);

  // Palet identitas Pawku (dari logo)
  static const Color brown = Color(0xFF5E2F20); // wordmark & outline

  // Warna status (selaras dengan palet hangat Pawku)
  static const Color success = Color(0xFF2E9E6B);
  static const Color successSoft = Color(0xFFDDF3E9);
  static const Color warning = Color(0xFFE8A33D);
  static const Color warningSoft = Color(0xFFFCEFD6);
  static const Color danger = Color(0xFFD9534F);
  static const Color dangerSoft = Color(0xFFFBE3E2);
  static const Color info = Color(0xFF3FA9D6);
  static const Color infoSoft = Color(0xFFDCF3FC);

  // Warna status booking (dipakai dashboard mitra) — satu arti, satu warna
  static const Color statusPending = warning; // menunggu respons
  static const Color statusConfirmed = primary; // dikonfirmasi
  static const Color statusInService = info; // dilayani / menginap
  static const Color statusDone = success; // selesai

  // Warna identitas per jenis mitra (dashboard mitra)
  static const Color mitraHotel = Color(0xFF9A6B4F); // cokelat hangat
  static const Color mitraHotelSoft = Color(0xFFF3E6DC);

  // Palet warna "fun" per kategori — dipakai di Home, Profile, & Jadwal
  // supaya tiap fitur punya identitas warna sendiri (bukan monoton ungu).
  static const Color feeding = Color(0xFFFF9F45); // oranye — makan
  static const Color feedingSoft = Color(0xFFFFEBDA);

  static const Color bathing = Color(0xFF4EC5F1); // biru langit — mandi
  static const Color bathingSoft = Color(0xFFDCF3FC);

  static const Color vaccine = Color(0xFFFF6B8B); // merah muda — vaksin
  static const Color vaccineSoft = Color(0xFFFFE1E7);

  static const Color weightAccent = Color(0xFF57C785); // hijau — berat badan
  static const Color weightAccentSoft = Color(0xFFDFF6E7);

  static const Color booking = Color(0xFFB185DB); // ungu muda — booking
  static const Color bookingSoft = Color(0xFFF0E4FA);

  static const Color petshop = Color(0xFFFFB100); // kuning — petshop
  static const Color petshopSoft = Color(0xFFFFF3D6);

  static const Color pregnancy = Color(0xFFE06BC0); // magenta — kehamilan
  static const Color pregnancySoft = Color(0xFFFBE1F5);
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final baseTextTheme = GoogleFonts.montserratTextTheme();

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        // Matikan tint otomatis M3 yang bikin semua permukaan keunguan
        surfaceTint: Colors.transparent,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: GoogleFonts.montserrat(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.divider),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primary,
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.primary
                : AppColors.textSecondary,
          ),
        ),
      ),
      textTheme: baseTextTheme.copyWith(
        headlineSmall: baseTextTheme.headlineSmall?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(
          fontSize: 13,
          color: AppColors.textSecondary,
          height: 1.4,
        ),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.dotInactive),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.dotInactive),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14),
          textStyle: GoogleFonts.montserrat(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          padding: const EdgeInsets.symmetric(vertical: 14),
          textStyle: GoogleFonts.montserrat(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: GoogleFonts.montserrat(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        elevation: 3,
      ),
    );
  }
}