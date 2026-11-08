import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pawku/core/theme.dart';

/// Izin akses foto/album untuk semua tempat yang memilih foto
/// (foto kucing, foto layanan, logo dan foto usaha, dst.).
///
/// Panggil sebelum membuka ImagePicker:
/// ```dart
/// if (!await PhotoAccess.ensure(context)) return;
/// final picked = await ImagePicker().pickImage(...);
/// ```
///
/// Alurnya:
/// 1. Izin sudah diberikan -> langsung lanjut, tanpa dialog apa pun.
/// 2. Belum pernah ditanya -> dialog penjelasan PawKu, lalu dialog izin
///    sistem. Setelah itu dianggap "sudah ditanya" dan TIDAK ditanya lagi.
/// 3. Sudah pernah ditanya tapi ditolak -> tidak ada dialog lagi; tampil
///    petunjuk ringan dengan tombol ke Pengaturan.
class PhotoAccess {
  PhotoAccess._();

  static const _askedKey = 'photo_access_asked_v1';

  /// true = boleh lanjut membuka pemilih foto.
  static Future<bool> ensure(BuildContext context) async {
    if (await _isGranted()) return true;

    final prefs = await SharedPreferences.getInstance();
    final asked = prefs.getBool(_askedKey) ?? false;

    if (!asked) {
      if (!context.mounted) return false;
      final agree = await _showIntro(context);
      // "Nanti saja": belum memutuskan, jadi penjelasan boleh muncul lagi.
      if (agree != true) return false;

      final granted = await _request();
      // Sekali saja: dicatat begitu dialog izin sistem sudah ditampilkan.
      await prefs.setBool(_askedKey, true);
      if (granted) return true;
    }

    if (context.mounted) _showDeniedHint(context);
    return false;
  }

  // ---------------------------------------------------------------
  // Izin sistem
  // ---------------------------------------------------------------
  static bool _ok(PermissionStatus? s) =>
      s != null && (s.isGranted || s.isLimited);

  /// iOS dan Android 13+ memakai izin "photos"; Android 12 ke bawah memakai
  /// "storage". Android 14 bisa memberi akses terbatas (isLimited).
  static Future<bool> _isGranted() async {
    if (Platform.isIOS) return _ok(await Permission.photos.status);
    final photos = await Permission.photos.status;
    final storage = await Permission.storage.status;
    return _ok(photos) || storage.isGranted;
  }

  static Future<bool> _request() async {
    if (Platform.isIOS) return _ok(await Permission.photos.request());
    final res = await [Permission.photos, Permission.storage].request();
    return _ok(res[Permission.photos]) ||
        (res[Permission.storage]?.isGranted ?? false);
  }

  // ---------------------------------------------------------------
  // Tampilan
  // ---------------------------------------------------------------
  static Future<bool?> _showIntro(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.photo_library_rounded,
                    size: 34, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Izinkan akses foto?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'PawKu butuh akses ke galeri untuk memilih foto kucing, '
                'layanan, dan usahamu. Foto hanya dipakai saat kamu '
                'memilihnya, dan izin ini hanya ditanyakan sekali.',
                textAlign: TextAlign.center,
                style: Theme.of(ctx)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontSize: 13.5, height: 1.45),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Izinkan',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 2),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text(
                  'Nanti saja',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void _showDeniedHint(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Akses foto belum diizinkan. Aktifkan lewat Pengaturan untuk '
            'memilih foto.',
          ),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Pengaturan',
            onPressed: openAppSettings,
          ),
        ),
      );
  }
}