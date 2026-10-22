import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/app_transitions.dart';
import 'package:pawku/features/auth/login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;

  final List<_OnboardData> _pages = [
    _OnboardData(
      image: 'assets/onboarding/onboard_1.json',
      title: 'Lebih Dekat dengan Paw-mu!',
      subtitle:
          'Simpan informasi penting tentang peliharaanmu dan rawat mereka dengan lebih mudah.',
    ),
    _OnboardData(
      image: 'assets/onboarding/onboard_2.json',
      title: 'Pawku yang ingatkan kamu!',
      subtitle:
          'Dapatkan pengingat untuk vaksin, makan, mandi, dan perawatan lainnya.',
    ),
    _OnboardData(
      image: 'assets/onboarding/onboard_3.json',
      title: 'Rawat Lebih Mudah, Sayangi Lebih Maksimal',
      subtitle:
          'Pantau jadwal penting dan kebutuhan peliharaanmu dalam satu aplikasi.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(smoothRoute(const LoginScreen()));
  }

  void _onNext() {
    if (_currentPage == _pages.length - 1) {
      _goToLogin();
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _pages.length - 1;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final page = _pages[index];
                  // Parallax: konten memudar & bergeser mengikuti jari.
                  return AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) {
                      double current = _currentPage.toDouble();
                      if (_controller.hasClients &&
                          _controller.position.haveDimensions) {
                        current = _controller.page ?? current;
                      }
                      final delta = (current - index).clamp(-1.0, 1.0);
                      final abs = delta.abs();
                      return Opacity(
                        opacity: 1 - abs,
                        child: Transform.translate(
                          offset: Offset(-delta * 60, 0),
                          child: Transform.scale(
                            scale: 1 - abs * 0.08,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LottieOnboardItem(asset: page.image, height: 220),
                          const SizedBox(height: 40),
                          Text(
                            page.title,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            page.subtitle,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _pages.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _currentPage == index ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _currentPage == index
                        ? AppColors.primary
                        : AppColors.dotInactive,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            // Tinggi tetap supaya layout tidak loncat saat tombol berganti.
            SizedBox(
              height: 52,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.25),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: isLast
                    ? Padding(
                        key: const ValueKey('start'),
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _onNext,
                            // style diambil otomatis dari elevatedButtonTheme di AppTheme
                            child: const Text('Mulai Sekarang'),
                          ),
                        ),
                      )
                    : Center(
                        key: const ValueKey('skip'),
                        child: TextButton(
                          onPressed: _goToLogin,
                          child: const Text(
                            'Lewati',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _OnboardData {
  final String image;
  final String title;
  final String subtitle;

  _OnboardData({
    required this.image,
    required this.title,
    required this.subtitle,
  });
}

/// Widget kecil buat mainin animasi Lottie dengan speed yang bisa diatur.
/// Speed ini yang beneran dipakai di Flutter — bukan pilihan 1x/2x
/// yang ada di website LottieFiles, karena itu cuma buat preview
/// dan gak ke-simpan di dalam file .json-nya.
class _LottieOnboardItem extends StatefulWidget {
  final String asset;
  final double height;

  const _LottieOnboardItem({required this.asset, this.height = 220});

  @override
  State<_LottieOnboardItem> createState() => _LottieOnboardItemState();
}

class _LottieOnboardItemState extends State<_LottieOnboardItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  // Ubah angka ini buat atur speed: 2.0 = 2x lebih cepat, 0.5 = setengah speed
  static const double _speedMultiplier = 2.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      widget.asset,
      height: widget.height,
      controller: _controller,
      onLoaded: (composition) {
        _controller
          ..duration = Duration(
            milliseconds:
                (composition.duration.inMilliseconds / _speedMultiplier)
                    .round(),
          )
          ..repeat();
      },
    );
  }
}