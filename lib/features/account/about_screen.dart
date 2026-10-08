import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/account/help_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Tentang PawKu: apa itu PawKu, fitur utama, dan jenis Mitra.
/// Nomor versi sengaja tidak ditampilkan (butuh paket package_info_plus).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _features = [
    (
      Icons.pets_rounded,
      'Profil & kesehatan kucing',
      'Catat berat badan dan vaksin, lalu pantau status kesehatannya.',
      Color(0xFFFF7A45),
    ),
    (
      Icons.receipt_long_outlined,
      'Booking layanan',
      'Cari petshop terdekat, pilih jadwal, dan pantau antrean.',
      Color(0xFF4C6EF5),
    ),
    (
      Icons.reviews_outlined,
      'Ulasan & rating',
      'Baca pengalaman pemilik lain sebelum memesan.',
      Color(0xFFF59F00),
    ),
    (
      Icons.storefront_outlined,
      'Kelola usaha',
      'Punya usaha untuk kucing? Daftar jadi Mitra dan terima booking.',
      Color(0xFF12B886),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    const mitraCodes = ['PAW_SHOP', 'PAW_HEALTH', 'PAW_HOTEL', 'PAW_GROOMING'];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Tentang PawKu')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            // ---- Header ----
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, const Color(0xFF9775FA)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.25),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 76,
                    height: 76,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.pets_rounded,
                        size: 38, color: AppColors.primary),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'PawKu',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Aplikasi perawatan kucing',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // ---- Apa itu ----
            Text('Apa itu PawKu?',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'PawKu membantu pemilik kucing merawat kucingnya dalam satu '
              'aplikasi: memantau kesehatan, memesan layanan di petshop, klinik, '
              'hotel, dan grooming terdekat, sekaligus menjadi tempat bagi '
              'pelaku usaha untuk mengelola layanan dan booking mereka.',
              style: const TextStyle(fontSize: 13.5, height: 1.5),
            ),
            const SizedBox(height: 22),

            // ---- Fitur ----
            Text('Fitur utama',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            for (final f in _features)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: f.$4.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(f.$1, color: f.$4, size: 21),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.$2,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14)),
                          const SizedBox(height: 2),
                          Text(f.$3,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),

            // ---- Jenis Mitra ----
            Text('Jenis Mitra',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final code in mitraCodes)
                  Builder(builder: (_) {
                    final info = mitraTypeInfo(code);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: info.soft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(info.icon, size: 16, color: info.color),
                          const SizedBox(width: 6),
                          Text(info.label,
                              style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: info.color)),
                        ],
                      ),
                    );
                  }),
              ],
            ),
            const SizedBox(height: 28),

            // ---- Bantuan ----
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                ),
                icon: const Icon(Icons.help_outline_rounded, size: 20),
                label: const Text('Bantuan',
                    style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}