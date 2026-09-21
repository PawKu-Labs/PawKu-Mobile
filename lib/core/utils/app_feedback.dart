import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';

enum FeedbackType { error, success, warning, info }

class AppFeedback {
  AppFeedback._();

  /// Menampilkan notifikasi error kustom dengan tampilan kartu mengambang yang estetik
  static void showError(
    BuildContext context, {
    required String message,
    String title = 'Terjadi Kesalahan',
    Duration duration = const Duration(seconds: 4),
  }) {
    _show(
      context,
      message: message,
      title: title,
      type: FeedbackType.error,
      duration: duration,
    );
  }

  /// Menampilkan notifikasi sukses kustom
  static void showSuccess(
    BuildContext context, {
    required String message,
    String title = 'Berhasil',
    Duration duration = const Duration(seconds: 3),
  }) {
    _show(
      context,
      message: message,
      title: title,
      type: FeedbackType.success,
      duration: duration,
    );
  }

  /// Menampilkan notifikasi peringatan / validasi
  static void showWarning(
    BuildContext context, {
    required String message,
    String title = 'Perhatian',
    Duration duration = const Duration(seconds: 3),
  }) {
    _show(
      context,
      message: message,
      title: title,
      type: FeedbackType.warning,
      duration: duration,
    );
  }

  /// Menampilkan notifikasi informasi kustom
  static void showInfo(
    BuildContext context, {
    required String message,
    String title = 'Informasi',
    Duration duration = const Duration(seconds: 3),
  }) {
    _show(
      context,
      message: message,
      title: title,
      type: FeedbackType.info,
      duration: duration,
    );
  }

  static void _show(
    BuildContext context, {
    required String message,
    required String title,
    required FeedbackType type,
    required Duration duration,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();

    Color primaryColor;
    Color backgroundColor;
    Color borderColor;
    IconData icon;

    switch (type) {
      case FeedbackType.error:
        primaryColor = AppColors.danger;
        backgroundColor = const Color(0xFFFFF5F5);
        borderColor = const Color(0xFFFFD2D2);
        icon = Icons.error_outline_rounded;
        break;
      case FeedbackType.success:
        primaryColor = AppColors.success;
        backgroundColor = const Color(0xFFF2FAF5);
        borderColor = const Color(0xFFC7ECD4);
        icon = Icons.check_circle_outline_rounded;
        break;
      case FeedbackType.warning:
        primaryColor = AppColors.warning;
        backgroundColor = const Color(0xFFFFFBF2);
        borderColor = const Color(0xFFFFE7BA);
        icon = Icons.warning_amber_rounded;
        break;
      case FeedbackType.info:
        primaryColor = AppColors.primary;
        backgroundColor = const Color(0xFFF6F4FB);
        borderColor = const Color(0xFFDDD5F2);
        icon = Icons.info_outline_rounded;
        break;
    }

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        padding: EdgeInsets.zero,
        duration: duration,
        content: Container(
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: primaryColor.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 6),
                spreadRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
                spreadRadius: 0,
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.montserrat(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      message,
                      style: GoogleFonts.montserrat(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary.withValues(alpha: 0.85),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => messenger.hideCurrentSnackBar(),
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.textSecondary.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Menerjemahkan berbagai pesan error teknis menjadi pesan bahasa Indonesia yang jelas dan ramah
  static String getErrorMessage(dynamic error) {
    if (error == null) return 'Terjadi kesalahan. Silakan coba lagi.';

    // Supabase AuthException
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      final code = error.statusCode?.toLowerCase() ?? '';

      if (msg.contains('invalid login credentials') ||
          msg.contains('invalid_grant') ||
          code == 'invalid_grant' ||
          msg.contains('invalid credentials')) {
        return 'Email atau kata sandi salah. Silakan periksa kembali.';
      }
      if (msg.contains('user already registered') ||
          msg.contains('already been registered') ||
          msg.contains('user_already_exists')) {
        return 'Email ini sudah terdaftar. Silakan masuk atau gunakan email lain.';
      }
      if (msg.contains('email not confirmed')) {
        return 'Email belum dikonfirmasi. Harap periksa kotak masuk email Anda.';
      }
      if (msg.contains('password should be at least') ||
          msg.contains('weak_password')) {
        return 'Kata sandi terlalu pendek. Minimal harus 6 karakter.';
      }
      if (msg.contains('signup requires a valid password')) {
        return 'Kata sandi tidak memenuhi kriteria keamanan.';
      }
      if (msg.contains('rate limit') || msg.contains('too many requests')) {
        return 'Terlalu banyak percobaan. Harap tunggu beberapa saat sebelum mencoba lagi.';
      }
      if (msg.contains('token has expired') ||
          msg.contains('otp expired') ||
          msg.contains('invalid token')) {
        return 'Kode verifikasi salah atau sudah kedaluwarsa.';
      }
      if (msg.contains('user not found')) {
        return 'Akun dengan email ini tidak ditemukan.';
      }
      return error.message;
    }

    // PostgrestException (Supabase Database)
    if (error is PostgrestException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('duplicate key') || msg.contains('unique constraint')) {
        return 'Data sudah terdaftar sebelumnya.';
      }
      if (msg.contains('permission denied') || msg.contains('row-level security')) {
        return 'Akses ditolak. Anda tidak memiliki izin untuk tindakan ini.';
      }
      return 'Gagal memproses data: ${error.message}';
    }

    final errStr = error.toString().toLowerCase();

    // Koneksi & Jaringan
    if (errStr.contains('socketexception') ||
        errStr.contains('network') ||
        errStr.contains('failed host lookup') ||
        errStr.contains('connection refused') ||
        errStr.contains('clientexception')) {
      return 'Koneksi internet bermasalah. Pastikan perangkat Anda terhubung ke internet.';
    }
    if (errStr.contains('timeout') || errStr.contains('timed out')) {
      return 'Koneksi waktu habis. Silakan periksa jaringan Anda dan coba lagi.';
    }

    // General fallback pembersihan exception prefix
    final cleanStr = error.toString()
        .replaceAll('Exception:', '')
        .replaceAll('AuthException:', '')
        .trim();

    if (cleanStr.isNotEmpty && cleanStr.length < 120) {
      return cleanStr;
    }

    return 'Terjadi kendala saat memproses permintaan. Silakan coba beberapa saat lagi.';
  }
}
