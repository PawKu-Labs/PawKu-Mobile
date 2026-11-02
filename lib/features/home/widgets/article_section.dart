import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/article.dart';
import 'package:pawku/features/home/widgets/article_image.dart';

/// Bagian "Artikel" di Beranda. Punya padding horizontal 20 sendiri
/// (sejajar dengan section lain di Beranda).
/// Ditampilkan sebagai katalog 2 kolom.
class ArticleSection extends StatelessWidget {
  final List<Article> articles;
  final ValueChanged<Article>? onTapArticle;

  ArticleSection({
    super.key,
    List<Article>? articles,
    this.onTapArticle,
  }) : articles = articles ?? dummyArticles;

  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    // Bagi daftar artikel jadi baris berisi 2 kartu.
    final rows = <List<Article>>[];
    for (var i = 0; i < articles.length; i += 2) {
      final end = i + 2 > articles.length ? articles.length : i + 2;
      rows.add(articles.sublist(i, end));
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Artikel', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: _gap),
              // Dua kartu dalam satu baris selalu sama tinggi.
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ArticleCard(
                        article: row[0],
                        onTap: () => onTapArticle?.call(row[0]),
                      ),
                    ),
                    const SizedBox(width: _gap),
                    Expanded(
                      child: row.length > 1
                          ? ArticleCard(
                              article: row[1],
                              onTap: () => onTapArticle?.call(row[1]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kartu ringkas untuk katalog: gambar 4:3, judul max 3 baris, tanggal.
class ArticleCard extends StatelessWidget {
  final Article article;
  final VoidCallback? onTap;
  const ArticleCard({super.key, required this.article, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: Hero(
                    tag: 'article-image-${article.id}',
                    child: ArticleImage(url: article.imageUrl),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          article.title,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 11,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                article.shortDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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