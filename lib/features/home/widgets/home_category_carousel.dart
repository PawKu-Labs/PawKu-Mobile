// lib/features/home/widgets/home_category_carousel.dart
//
// Dua widget baru untuk Beranda PawKu:
//   1. PawHeroHeader        -> header oranye berwarna (gantikan bagian atas putih)
//   2. PawCategoryCarousel  -> deretan kategori yang geser sendiri tiap 3 detik
//
// Warna diambil dari AppColors (core/theme.dart).

import 'dart:async';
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

class PawCategoryCarousel extends StatefulWidget {
  final List<PawCategory> items;
  final Duration interval;
  final double viewportFraction;

  const PawCategoryCarousel({
    super.key,
    required this.items,
    this.interval = const Duration(seconds: 3),
    this.viewportFraction = 0.25, // 4 item kelihatan sekaligus
  });

  @override
  State<PawCategoryCarousel> createState() => _PawCategoryCarouselState();
}

class _PawCategoryCarouselState extends State<PawCategoryCarousel> {
  late final PageController _controller;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Mulai dari halaman besar kelipatan jumlah item -> looping tak terbatas.
    final start = widget.items.length * 1000;
    _controller = PageController(
      viewportFraction: widget.viewportFraction,
      initialPage: start,
    );
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      // HomeScreen pakai IndexedStack: saat tab lain aktif, TickerMode
      // dimatikan. Jangan geser kalau Beranda lagi gak kelihatan.
      if (!TickerMode.valuesOf(context).enabled) return;
      _controller.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    return SizedBox(
      height: 96,
      // Pause saat jari menyentuh, lanjut lagi setelah dilepas.
      child: Listener(
        onPointerDown: (_) => _timer?.cancel(),
        onPointerUp: (_) => _startTimer(),
        onPointerCancel: (_) => _startTimer(),
        child: PageView.builder(
          controller: _controller,
          padEnds: false,
          itemBuilder: (context, index) {
            final item = widget.items[index % n];
            return _CategoryTile(item: item);
          },
        ),
      ),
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
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.brown,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DAFTAR KATEGORI
// ---------------------------------------------------------------------------

List<PawCategory> defaultPawCategories({
  VoidCallback? onFeeding,
  VoidCallback? onBath,
  VoidCallback? onVaccine,
  VoidCallback? onCalculator,
  VoidCallback? onWeight,
  VoidCallback? onPetshop,
  VoidCallback? onBooking,
}) {
  final orangeTint = AppColors.primary.withValues(alpha: 0.22);
  const whiteTint = Colors.white;
  return [
    PawCategory(icon: Icons.restaurant, label: 'Makan', tint: orangeTint, onTap: onFeeding),
    PawCategory(icon: Icons.bathtub_outlined, label: 'Mandi', tint: whiteTint, onTap: onBath),
    PawCategory(icon: Icons.vaccines_outlined, label: 'Vaksin', tint: orangeTint, onTap: onVaccine),
    PawCategory(icon: Icons.calculate_outlined, label: 'Kalkulator', tint: whiteTint, onTap: onCalculator),
    PawCategory(icon: Icons.monitor_weight_outlined, label: 'Berat', tint: orangeTint, onTap: onWeight),
    PawCategory(icon: Icons.storefront_outlined, label: 'Petshop', tint: whiteTint, onTap: onPetshop),
    PawCategory(icon: Icons.receipt_long_outlined, label: 'Booking', tint: orangeTint, onTap: onBooking),
  ];
}