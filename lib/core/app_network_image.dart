import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:pawku/core/theme.dart';

/// Pengelola cache gambar PawKu. Gambar disimpan di DISK HP, jadi saat app
/// dibuka ulang foto tidak diunduh lagi (Image.network biasa hanya punya
/// cache di memori yang hilang saat app ditutup).
class AppCacheManager {
  AppCacheManager._();

  static final CacheManager instance = CacheManager(
    Config(
      'pawku_images',
      // Gambar dianggap basi setelah 14 hari, lalu diunduh ulang.
      stalePeriod: const Duration(days: 14),
      // Batas jumlah file supaya cache tidak membengkak.
      maxNrOfCacheObjects: 300,
    ),
  );

  /// Hapus semua gambar tersimpan (untuk tombol "Bersihkan cache" di
  /// Pengaturan) sekaligus mengosongkan cache memori.
  static Future<void> clear() async {
    await instance.emptyCache();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  }
}

/// ImageProvider berbasis cache disk, untuk CircleAvatar.backgroundImage,
/// DecorationImage, dll. [width] = lebar decode dalam piksel (isi sekitar
/// 3x ukuran tampil) supaya hemat memori.
ImageProvider cachedImageProvider(String url, {int? width}) {
  final provider = CachedNetworkImageProvider(
    url,
    cacheManager: AppCacheManager.instance,
  );
  return width == null ? provider : ResizeImage(provider, width: width);
}

/// Pengganti Image.network: cache disk, transisi halus, dan placeholder /
/// widget error yang bisa diatur.
class AppNetworkImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Lebar decode dalam piksel (sekitar 3x ukuran tampil).
  final int? cacheWidth;

  /// Ditampilkan saat gambar belum selesai dimuat.
  final Widget? placeholder;

  /// Ditampilkan kalau gambar gagal dimuat.
  final Widget? errorWidget;

  const AppNetworkImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.placeholder,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      cacheManager: AppCacheManager.instance,
      width: width,
      height: height,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: const Duration(milliseconds: 100),
      placeholder: (_, __) => placeholder ?? const SizedBox.shrink(),
      errorWidget: (_, __, ___) =>
          errorWidget ??
          const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: AppColors.textSecondary,
            ),
          ),
    );
  }
}