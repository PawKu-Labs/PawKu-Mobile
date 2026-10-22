import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Gambar artikel dengan indikator loading & fallback kalau gagal dimuat.
/// Dipakai di kartu Beranda dan halaman detail.
class ArticleImage extends StatelessWidget {
  final String url;
  const ArticleImage({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: AppColors.primary.withValues(alpha: 0.08),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
      errorBuilder: (_, __, ___) => Container(
        color: AppColors.primary.withValues(alpha: 0.08),
        alignment: Alignment.center,
        child: Icon(
          Icons.pets,
          size: 36,
          color: AppColors.primary.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}