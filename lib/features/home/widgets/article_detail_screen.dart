import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/article.dart';
import 'package:pawku/features/home/widgets/article_image.dart';

const Color _kTextPrimary = Color(0xFF1F2937);

/// Halaman baca artikel: latar putih, gambar bersudut membulat di bawah
/// AppBar (tidak menempel ke tepi layar), lalu label, judul, tanggal,
/// waktu baca, dan isi artikel.
class ArticleDetailScreen extends StatelessWidget {
  final Article article;
  const ArticleDetailScreen({super.key, required this.article});

  /// Perkiraan waktu baca (200 kata per menit), minimal 1 menit.
  int get _readMinutes {
    final words = article.content.trim().split(RegExp(r'\s+')).length;
    final minutes = (words / 200).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  @override
  Widget build(BuildContext context) {
    final paragraphs = article.content
        .split('\n\n')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        leadingWidth: 68,
        leading: Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Center(
            child: Material(
              color: AppColors.surface,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 17,
                    color: _kTextPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Artikel',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _kTextPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gambar: rasio asli 5:3, sudut membulat, tidak menempel layar.
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AspectRatio(
                  aspectRatio: 5 / 3,
                  child: Hero(
                    tag: 'article-image-${article.id}',
                    child: ArticleImage(url: article.imageUrl),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Label kategori
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Tips Hewan',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Judul
              Text(
                article.title,
                style: const TextStyle(
                  fontSize: 24,
                  height: 1.3,
                  fontWeight: FontWeight.w800,
                  color: _kTextPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 14),

              // Tanggal dan waktu baca
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    article.formattedDate,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Icon(
                    Icons.schedule_rounded,
                    size: 15,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$_readMinutes menit baca',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Divider(color: Colors.black.withValues(alpha: 0.08), height: 1),
              const SizedBox(height: 20),

              // Isi artikel: paragraf pertama sedikit lebih besar.
              for (var i = 0; i < paragraphs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(
                    paragraphs[i],
                    style: TextStyle(
                      fontSize: i == 0 ? 16.5 : 15.5,
                      height: 1.75,
                      fontWeight: i == 0 ? FontWeight.w600 : FontWeight.w400,
                      color: i == 0
                          ? _kTextPrimary
                          : _kTextPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}