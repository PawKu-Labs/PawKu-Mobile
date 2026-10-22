import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';

class _LayananItem {
  final String name;
  final String mitraType;
  final String description;
  final IconData icon;
  final Color color;
  const _LayananItem({
    required this.name,
    required this.mitraType,
    required this.description,
    required this.icon,
    required this.color,
  });
}

const _items = <_LayananItem>[
  _LayananItem(
    name: 'Paw Health',
    mitraType: 'Klinik hewan',
    description:
        'Booking pemeriksaan, vaksinasi, dan sterilisasi. Riwayat kesehatan kucing tercatat rapi.',
    icon: Icons.medical_services_rounded,
    color: AppColors.vaccine,
  ),
  _LayananItem(
    name: 'Paw Shop',
    mitraType: 'Pet shop',
    description:
        'Temukan toko kebutuhan kucing terdekat beserta info dan layanannya.',
    icon: Icons.storefront_rounded,
    color: AppColors.petshop,
  ),
  _LayananItem(
    name: 'Paw Hotel',
    mitraType: 'Cat hotel (penitipan)',
    description:
        'Titipkan kucing dengan aman. Cek ketersediaan kamar dan booking penitipan.',
    icon: Icons.hotel_rounded,
    color: AppColors.booking,
  ),
  _LayananItem(
    name: 'Paw Grooming',
    mitraType: 'Grooming',
    description:
        'Pilih paket grooming dan booking jadwal untuk kucing kesayanganmu.',
    icon: Icons.bathtub_rounded,
    color: AppColors.bathing,
  ),
];

class LayananTab extends StatelessWidget {
  const LayananTab({super.key});

  void _open(BuildContext context, _LayananItem item) {
    // TODO: arahkan ke daftar mitra yang difilter sesuai item.mitraType.
    // Sementara semuanya membuka daftar petshop.
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PetshopListScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        Text('Layanan', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('Pilih layanan untuk kucingmu',
            style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 18),
        for (final item in _items)
          _LayananCard(item: item, onTap: () => _open(context, item)),
      ],
    );
  }
}

class _LayananCard extends StatelessWidget {
  final _LayananItem item;
  final VoidCallback onTap;
  const _LayananCard({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: item.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(item.icon, color: item.color, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      item.mitraType,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: item.color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(item.description,
                        style: Theme.of(context).textTheme.bodyMedium,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: item.color),
            ],
          ),
        ),
      ),
    );
  }
}