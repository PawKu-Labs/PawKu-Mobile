// lib/features/home/widgets/promo_banner_carousel.dart
import 'dart:async';
import 'dart:math' show min;
import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/promo/models/promo_banner.dart';
import 'package:pawku/features/promo/services/promo_service.dart';

/// Banner promo di Beranda: geser sendiri tiap 3 detik, berulang.
/// Kalau belum ada banner aktif (atau gagal dimuat), widget ini tidak
/// menampilkan apa-apa -- Beranda tidak rusak.
class PromoBannerCarousel extends StatefulWidget {
  final Duration interval;
  const PromoBannerCarousel({
    super.key,
    this.interval = const Duration(seconds: 3),
  });

  @override
  State<PromoBannerCarousel> createState() => _PromoBannerCarouselState();
}

class _PromoBannerCarouselState extends State<PromoBannerCarousel> {
  late final Future<List<PromoBanner>> _future =
      PromoService().getActiveBanners();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PromoBanner>>(
      future: _future,
      builder: (context, snap) {
        final banners = snap.data;
        if (banners == null || banners.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: _BannerPager(banners: banners, interval: widget.interval),
        );
      },
    );
  }
}

class _BannerPager extends StatefulWidget {
  final List<PromoBanner> banners;
  final Duration interval;
  const _BannerPager({required this.banners, required this.interval});

  @override
  State<_BannerPager> createState() => _BannerPagerState();
}

class _BannerPagerState extends State<_BannerPager> {
  late final int _n = widget.banners.length;
  late final bool _loop = _n > 1;
  late final PageController _controller =
      PageController(initialPage: _loop ? _n * 1000 : 0);
  Timer? _timer;
  int _dot = 0;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    if (!_loop) return;
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted || !_controller.hasClients) return;
      // Beranda ada di IndexedStack: jangan geser saat tab lain aktif.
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

  /// Titik maksimal [kPromoMaxDots]. Kalau banner lebih banyak, titik
  /// bergeser mengikuti banner aktif dan titik di tepi mengecil sebagai
  /// tanda "masih ada banner lagi" (gaya Instagram).
  Widget _buildDots() {
    final visible = min(_n, kPromoMaxDots);
    final start = _n <= kPromoMaxDots
        ? 0
        : (_dot - kPromoMaxDots ~/ 2).clamp(0, _n - kPromoMaxDots).toInt();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(visible, (k) {
        final idx = start + k;
        final active = idx == _dot;
        final edgeSmall = _n > kPromoMaxDots &&
            ((k == 0 && start > 0) || (k == visible - 1 && start + visible < _n));
        final size = edgeSmall ? 4.0 : 7.0;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: active ? 18 : size,
          height: size,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : AppColors.dotInactive,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.18),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: AspectRatio(
            aspectRatio: kPromoAspect,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              // Jeda saat jari menyentuh, lanjut setelah dilepas.
              child: Listener(
                onPointerDown: (_) => _timer?.cancel(),
                onPointerUp: (_) => _startTimer(),
                onPointerCancel: (_) => _startTimer(),
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _loop ? null : 1,
                  onPageChanged: (i) => setState(() => _dot = i % _n),
                  itemBuilder: (_, i) =>
                      _BannerImage(url: widget.banners[i % _n].imageUrl),
                ),
              ),
            ),
          ),
        ),
        if (_loop) ...[
          const SizedBox(height: 10),
          _buildDots(),
        ],
      ],
    );
  }
}

class _BannerImage extends StatelessWidget {
  final String url;
  const _BannerImage({required this.url});

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      cacheWidth: 1080,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: AppColors.primarySoft,
          alignment: Alignment.center,
          child: const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
        );
      },
      errorBuilder: (_, __, ___) => Container(
        color: AppColors.primarySoft,
        alignment: Alignment.center,
        child: const Icon(Icons.image_not_supported_outlined,
            color: AppColors.textSecondary),
      ),
    );
  }
}