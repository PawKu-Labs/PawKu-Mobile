// lib/features/home/widgets/home_category_carousel.dart
//
// Widget Beranda PawKu:
//   1. PawHeroHeader   -> header oranye berwarna
//   2. PawCategoryRow  -> baris kategori statis (4 item, tanpa geser)
//   3. PawHomeCategories -> dua baris kategori Beranda
//
// Warna diambil dari AppColors (core/theme.dart).

import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

// ---------------------------------------------------------------------------
// HEADER
// ---------------------------------------------------------------------------

class PawHeroHeader extends StatelessWidget {
  final String greeting; // contoh: 'Halo, Gasor!'
  final String subtitle; // contoh: 'Hari ini kucingmu udah makan?'
  final Widget? child; // opsional: kartu ringkas kucing, dll.

  const PawHeroHeader({
    super.key,
    required this.greeting,
    required this.subtitle,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          // Hiasan: jejak kaki besar samar + lingkaran putih
          Positioned(
            right: -18,
            top: -6,
            child: Icon(Icons.pets,
                size: 110, color: AppColors.background.withValues(alpha: 0.14)),
          ),
          Positioned(
            right: 54,
            bottom: -26,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.20),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.background,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.background.withValues(alpha: 0.9),
                ),
              ),
              if (child != null) ...[
                const SizedBox(height: 18),
                child!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// KATEGORI
// ---------------------------------------------------------------------------

class PawCategory {
  final IconData icon;
  final String label;
  final Color tint; // warna latar kotak ikon
  final VoidCallback? onTap;

  const PawCategory({
    required this.icon,
    required this.label,
    required this.tint,
    this.onTap,
  });
}

/// Satu baris kategori statis. Tiap item dapat lebar sama (Expanded),
/// jadi 4 item selalu pas satu layar, tidak ada geser-geser.
class PawCategoryRow extends StatelessWidget {
  final List<PawCategory> items;
  const PawCategoryRow({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final item in items) Expanded(child: _CategoryTile(item: item)),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final PawCategory item;
  const _CategoryTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: item.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: item.tint,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AppColors.brown.withValues(alpha: 0.12),
                ),
              ),
              child: Icon(item.icon, size: 28, color: AppColors.brown),
            ),
            const SizedBox(height: 6),
            // FittedBox: "PawGrooming" tetap muat di HP layar sempit.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.brown,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DUA BARIS KATEGORI
// ---------------------------------------------------------------------------

/// Baris 1: PawShop, PawClinic, PawGrooming, PawHotel
/// Baris 2: Mandi, Vaksin, Berat, Booking
/// Baris 1: PawShop, PawClinic, PawGrooming, PawHotel
/// Baris 2: Mandi, Berat, Booking, Lainnya
class PawHomeCategories extends StatelessWidget {
  final VoidCallback? onShop;
  final VoidCallback? onClinic;
  final VoidCallback? onGrooming;
  final VoidCallback? onHotel;
  final VoidCallback? onBath;
  final VoidCallback? onWeight;
  final VoidCallback? onBooking;
  final VoidCallback? onMore;

  const PawHomeCategories({
    super.key,
    this.onShop,
    this.onClinic,
    this.onGrooming,
    this.onHotel,
    this.onBath,
    this.onWeight,
    this.onBooking,
    this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    final orangeTint = AppColors.primary.withValues(alpha: 0.22);
    const whiteTint = Colors.white;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 0),
      child: Column(
        children: [
          PawCategoryRow(items: [
            PawCategory(icon: Icons.storefront_outlined, label: 'PawShop', tint: orangeTint, onTap: onShop),
            PawCategory(icon: Icons.local_hospital_outlined, label: 'PawClinic', tint: whiteTint, onTap: onClinic),
            PawCategory(icon: Icons.content_cut, label: 'PawGrooming', tint: orangeTint, onTap: onGrooming),
            PawCategory(icon: Icons.hotel_outlined, label: 'PawHotel', tint: whiteTint, onTap: onHotel),
          ]),
          const SizedBox(height: 12),
          PawCategoryRow(items: [
            PawCategory(icon: Icons.bathtub_outlined, label: 'Mandi', tint: whiteTint, onTap: onBath),
            PawCategory(icon: Icons.monitor_weight_outlined, label: 'Berat', tint: orangeTint, onTap: onWeight),
            PawCategory(icon: Icons.receipt_long_outlined, label: 'Booking', tint: whiteTint, onTap: onBooking),
            PawCategory(icon: Icons.grid_view_rounded, label: 'Lainnya', tint: orangeTint, onTap: onMore),
          ]),
        ],
      ),
    );
  }
}