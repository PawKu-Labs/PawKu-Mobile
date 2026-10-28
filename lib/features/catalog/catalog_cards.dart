import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/catalog/service_detail_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Buka halaman detail layanan. [onClosed] dipanggil saat user kembali
/// (dipakai Beranda untuk menyegarkan data diam-diam).
Future<void> openServiceDetail(
  BuildContext context,
  CatalogService item, {
  VoidCallback? onClosed,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ServiceDetailScreen(item: item)),
  );
  onClosed?.call();
}

/// "Rp 80.000" atau "Rp 150.000 / malam" untuk hotel.
String catalogPriceText(CatalogService item) {
  final s = item.service;
  return item.petshop.mitraType == 'PAW_HOTEL'
      ? '${s.priceLabel} / malam'
      : s.priceLabel;
}

/// Label "Mitra Premium". [onPhoto] = dipakai di atas foto (latar putih).
class PremiumBadge extends StatelessWidget {
  final bool onPhoto;
  const PremiumBadge({super.key, this.onPhoto = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: onPhoto
            ? Colors.white.withValues(alpha: 0.95)
            : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded,
              size: 13, color: AppColors.warning),
          SizedBox(width: 3),
          Text(
            'Mitra Premium',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto jaringan dengan latar & ikon jenis Mitra sebagai cadangan.
class CatalogImage extends StatelessWidget {
  final String? url;
  final MitraTypeInfo info;
  final double? width;
  final double? height;

  const CatalogImage({
    super.key,
    required this.url,
    required this.info,
    this.width,
    this.height,
  });

  Widget _fallback() => Container(
        width: width,
        height: height,
        color: info.soft,
        alignment: Alignment.center,
        child: Icon(info.icon, size: 30, color: info.color),
      );

  @override
  Widget build(BuildContext context) {
    if (url == null) return _fallback();
    return Image.network(
      url!,
      width: width,
      height: height,
      fit: BoxFit.cover,
      // Foto katalog ditampilkan kecil; batasi ukuran decode supaya hemat memori.
      cacheWidth: 600,
      errorBuilder: (_, __, ___) => _fallback(),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : Container(width: width, height: height, color: info.soft),
    );
  }
}

/// Bintang + nilai rata-rata ("4.8" atau "4.8 (12)").
class _RatingInline extends StatelessWidget {
  final CatalogService item;
  final bool showCount;
  const _RatingInline({required this.item, this.showCount = false});

  @override
  Widget build(BuildContext context) {
    final avg = item.avgRating;
    if (avg == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 13, color: AppColors.warning),
        const SizedBox(width: 2),
        Text(
          showCount ? '${avg.toStringAsFixed(1)} (${item.reviewCount})' : avg.toStringAsFixed(1),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final MitraTypeInfo info;
  const _CategoryPill({required this.info});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: info.soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.icon, size: 11, color: info.color),
          const SizedBox(width: 4),
          Text(
            info.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: info.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu vertikal untuk daftar geser horizontal "Layanan Pilihan".
class CatalogFeaturedCard extends StatelessWidget {
  final CatalogService item;
  final VoidCallback? onClosed;
  const CatalogFeaturedCard({super.key, required this.item, this.onClosed});

  static const double cardWidth = 172;
  static const double photoHeight = 118;

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(item.petshop.mitraType);

    return SizedBox(
      width: cardWidth,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.brown.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openServiceDetail(context, item, onClosed: onClosed),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(18)),
                      child: CatalogImage(
                        url: item.coverUrl,
                        info: info,
                        width: cardWidth,
                        height: photoHeight,
                      ),
                    ),
                    if (item.isPremium == true)
                      const Positioned(
                        left: 8,
                        top: 8,
                        child: PremiumBadge(onPhoto: true),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.service.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.petshop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 11.5),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(info.icon, size: 12, color: info.color),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              info.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: info.color,
                              ),
                            ),
                          ),
                          if (item.avgRating != null) ...[
                            const SizedBox(width: 8),
                            _RatingInline(item: item),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        catalogPriceText(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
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

/// Kartu baris untuk daftar "Rekomendasi" dan layar Katalog.
class CatalogTile extends StatelessWidget {
  final CatalogService item;
  final VoidCallback? onClosed;
  const CatalogTile({super.key, required this.item, this.onClosed});

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(item.petshop.mitraType);
    final s = item.service;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => openServiceDetail(context, item, onClosed: onClosed),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CatalogImage(
                    url: item.coverUrl,
                    info: info,
                    width: 86,
                    height: 86,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.petshop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _CategoryPill(info: info),
                          if (item.avgRating != null)
                            _RatingInline(item: item, showCount: true),
                          if (item.isPremium == true) const PremiumBadge(),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              catalogPriceText(item),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (s.durationMinutes != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '${s.durationMinutes} menit',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Judul seksi dengan tombol "Lihat semua" opsional.
class CatalogSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  const CatalogSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null)
                Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text(
              'Lihat semua',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}