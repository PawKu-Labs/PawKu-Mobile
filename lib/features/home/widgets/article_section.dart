import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/article.dart';
import 'package:pawku/features/home/widgets/article_image.dart';

/// Bagian "Artikel" di Beranda. Tanpa padding horizontal sendiri karena
/// sudah berada di dalam ListView HomeTab yang ber-padding 20.
class ArticleSection extends StatelessWidget {
  final List<Article> articles;
  final ValueChanged<Article>? onTapArticle;

  ArticleSection({
    super.key,
    List<Article>? articles,
    this.onTapArticle,
  }) : articles = articles ?? dummyArticles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Artikel', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        for (final a in articles)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: ArticleCard(
              article: a,
              onTap: () => onTapArticle?.call(a),
            ),
          ),
      ],
    );
  }
}

/// Kartu seragam: gambar 16:9, judul max 2 baris, deskripsi max 3 baris.
class ArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback? onTap;
  const ArticleCard({super.key, required this.article, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Hero(
                    tag: 'article-image-${article.id}',
                    child: ArticleImage(url: article.imageUrl),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        article.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.3,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        article.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.justify,
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.45,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 12,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            article.shortDate,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}