import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/vets/vet_list_screen.dart';

/// Halaman menu lengkap PawKu. Semua aksi dikirim dari HomeTab lewat
/// callback, jadi halaman ini hanya menampilkan dan menutup dirinya dulu
/// sebelum memanggil aksi.
class MenuScreen extends StatelessWidget {
  // Layanan Mitra
  final VoidCallback? onShop;
  final VoidCallback? onClinic;
  final VoidCallback? onGrooming;
  final VoidCallback? onHotel;
  // Perawatan & kesehatan
  final VoidCallback? onBath;
  final VoidCallback? onWeight;
  final VoidCallback? onVaccine;
  final VoidCallback? onHealth;
  // Kucing & booking
  final VoidCallback? onMyCats;
  final VoidCallback? onBooking;
  final VoidCallback? onFindPetshop;
  final VoidCallback? onFindVet; // opsional, default: buka VetListScreen
  // Mitra
  final VoidCallback? onBecomeMitra;

  const MenuScreen({
    super.key,
    this.onShop,
    this.onClinic,
    this.onGrooming,
    this.onHotel,
    this.onBath,
    this.onWeight,
    this.onVaccine,
    this.onHealth,
    this.onMyCats,
    this.onBooking,
    this.onFindPetshop,
    this.onFindVet,
    this.onBecomeMitra,
  });

  @override
  Widget build(BuildContext context) {
    // Diambil sebelum menu ditutup, supaya tetap valid saat aksi dijalankan.
    final nav = Navigator.of(context);

    final sections = <_MenuSection>[
      _MenuSection('Layanan Mitra', [
        _MenuItem(
          Icons.storefront_outlined,
          'PawShop',
          AppColors.primary,
          onShop,
        ),
        _MenuItem(
          Icons.local_hospital_outlined,
          'PawClinic',
          AppColors.info,
          onClinic,
        ),
        _MenuItem(
          Icons.content_cut,
          'PawGrooming',
          AppColors.warning,
          onGrooming,
        ),
        _MenuItem(
          Icons.hotel_outlined,
          'PawHotel',
          AppColors.mitraHotel,
          onHotel,
        ),
      ]),
      _MenuSection('Perawatan & Kesehatan', [
        _MenuItem(Icons.bathtub_outlined, 'Mandi', AppColors.info, onBath),
        _MenuItem(
          Icons.monitor_weight_outlined,
          'Berat',
          AppColors.primary,
          onWeight,
        ),
        _MenuItem(
          Icons.vaccines_outlined,
          'Vaksin',
          AppColors.success,
          onVaccine,
        ),
        _MenuItem(
          Icons.favorite_border,
          'Kesehatan',
          AppColors.danger,
          onHealth,
        ),
      ]),
      _MenuSection('Kucing & Booking', [
        _MenuItem(
          Icons.pets_rounded,
          'Kucing Saya',
          AppColors.primary,
          onMyCats,
        ),
        _MenuItem(
          Icons.receipt_long_outlined,
          'Booking',
          AppColors.warning,
          onBooking,
        ),
        _MenuItem(
          Icons.search_rounded,
          'Cari Petshop',
          AppColors.info,
          onFindPetshop,
        ),
        _MenuItem(
          Icons.medical_services_outlined,
          'Cari Dokter',
          AppColors.success,
          onFindVet ??
              () => nav.push(
                MaterialPageRoute(builder: (_) => const VetListScreen()),
              ),
        ),
      ]),
      _MenuSection('Kemitraan', [
        _MenuItem(
          Icons.add_business_rounded,
          'Jadi Mitra',
          AppColors.success,
          onBecomeMitra,
        ),
      ]),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Semua Menu'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final s in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
              child: Text(
                s.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 0.85,
              children: [
                for (final item in s.items)
                  _MenuTile(
                    item: item,
                    onPressed: () {
                      // Tutup menu dulu, baru jalankan aksinya.
                      nav.pop();
                      item.onTap?.call();
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuSection {
  final String title;
  final List<_MenuItem> items;
  const _MenuSection(this.title, this.items);
}

class _MenuItem {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const _MenuItem(this.icon, this.label, this.color, this.onTap);
}

class _MenuTile extends StatelessWidget {
  final _MenuItem item;
  final VoidCallback onPressed;
  const _MenuTile({required this.item, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: item.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Icon(item.icon, size: 26, color: item.color),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
