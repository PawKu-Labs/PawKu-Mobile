// lib/features/promo/models/promo_banner.dart

/// Semua banner promo dipaksa rasio 16:9 dan ukuran sama.
const double kPromoAspect = 16 / 9;
const int kPromoWidth = 1280;
const int kPromoHeight = 720;

/// Jumlah titik indikator maksimal di Beranda (banner boleh lebih banyak).
const int kPromoMaxDots = 5;

class PromoBanner {
  final String id;
  final String imageUrl;
  final String storagePath;
  final int sortOrder;
  final bool isActive;

  const PromoBanner({
    required this.id,
    required this.imageUrl,
    required this.storagePath,
    required this.sortOrder,
    required this.isActive,
  });

  factory PromoBanner.fromJson(Map<String, dynamic> j) => PromoBanner(
        id: j['id'] as String,
        imageUrl: j['image_url'] as String,
        storagePath: j['storage_path'] as String,
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
        isActive: j['is_active'] as bool? ?? true,
      );
}