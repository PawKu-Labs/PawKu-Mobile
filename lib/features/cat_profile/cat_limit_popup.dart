import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Popup saat akun gratis sudah penuh dan pemilik menekan tombol tambah
/// kucing. Mengembalikan true kalau memilih "Berlangganan", false kalau
/// "Kembali" atau popup ditutup.
///
/// Pemanggil yang membuka layar langganan, mis.:
/// ```dart
/// final upgrade = await showCatLimitPopup(context, limit: 2);
/// if (upgrade && mounted) await showOwnerPremiumOffer(context);
/// ```
Future<bool> showCatLimitPopup(BuildContext context, {required int limit}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, _, __) => _CatLimitPopup(limit: limit),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeIn,
      );
      return FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.85, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result == true;
}

class _CatLimitPopup extends StatelessWidget {
  final int limit;
  const _CatLimitPopup({required this.limit});

  @override
  Widget build(BuildContext context) {
    // Maksimal 5 lingkaran supaya tetap muat kalau batasnya diubah admin.
    final shown = limit.clamp(1, 5);

    return SafeArea(
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            constraints: const BoxConstraints(maxWidth: 380),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  blurRadius: 32,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildHeader(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                    child: Column(
                      children: [
                        const Text(
                          'Kucingmu makin banyak! 🐱',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Akun gratis bisa mengelola $limit kucing, dan semua '
                          'slotnya sudah terisi. Berlangganan untuk menambah '
                          'kucing tanpa batas.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 13.5, height: 1.45),
                        ),
                        const SizedBox(height: 18),
                        _buildSlots(shown),
                        const SizedBox(height: 18),
                        const _Benefits(),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => Navigator.of(context).pop(true),
                            icon: const Icon(Icons.workspace_premium_rounded,
                                size: 21),
                            label: const Text(
                              'Berlangganan',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text(
                            'Kembali',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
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
      ),
    );
  }

  /// Header gradien oranye dengan lencana mahkota yang memantul masuk.
  Widget _buildHeader() {
    return Container(
      height: 150,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            left: -22,
            top: -22,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
          Positioned(
            right: -16,
            top: -8,
            child: Icon(Icons.pets_rounded,
                size: 104, color: Colors.white.withValues(alpha: 0.14)),
          ),
          Positioned(
            left: 22,
            bottom: 16,
            child: Icon(Icons.pets_rounded,
                size: 34, color: Colors.white.withValues(alpha: 0.20)),
          ),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.4, end: 1.0),
              duration: const Duration(milliseconds: 750),
              curve: Curves.elasticOut,
              builder: (context, v, child) =>
                  Transform.scale(scale: v, child: child),
              child: Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.18),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.workspace_premium_rounded,
                  size: 48,
                  color: AppColors.warning,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Deretan slot: yang terisi (cakar) lalu satu slot terkunci.
  Widget _buildSlots(int shown) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < shown; i++)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: _Slot(filled: true),
              ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: _Slot(filled: false),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '$limit/$limit kucing terisi',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ],
    );
  }
}

class _Slot extends StatelessWidget {
  final bool filled;
  const _Slot({required this.filled});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? AppColors.primarySoft : AppColors.surface,
        border: Border.all(
          color: filled
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.dotInactive,
          width: 1.6,
        ),
      ),
      child: Icon(
        filled ? Icons.pets_rounded : Icons.lock_outline_rounded,
        size: 20,
        color: filled ? AppColors.primary : AppColors.textSecondary,
      ),
    );
  }
}

class _Benefits extends StatelessWidget {
  const _Benefits();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: const Column(
        children: [
          _BenefitRow(text: 'Tambah kucing tanpa batas'),
          SizedBox(height: 10),
          _BenefitRow(
              text: 'Profil, berat, vaksin, dan pengingat untuk tiap kucing'),
          SizedBox(height: 10),
          _BenefitRow(text: 'Bayar mudah lewat QRIS'),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final String text;
  const _BenefitRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.check_circle_rounded,
            size: 19, color: AppColors.success),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}