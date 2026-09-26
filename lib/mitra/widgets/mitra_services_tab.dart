import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/manage_slots_screen.dart';
import 'package:pawku/mitra/add_service_screen.dart';

/// FR-23: kelola daftar layanan beserta harga dan slot tersedia
class MitraServicesTab extends StatefulWidget {
  final Petshop petshop;
  const MitraServicesTab({super.key, required this.petshop});

  @override
  State<MitraServicesTab> createState() => _MitraServicesTabState();
}

/// Tentuin ikon & warna kartu layanan otomatis dari namanya, biar
/// daftar layanan kelihatan hidup & gampang dipindai, bukan seragam.
class _ServiceStyle {
  final IconData icon;
  final Color color;
  final Color soft;
  const _ServiceStyle(this.icon, this.color, this.soft);
}

_ServiceStyle _styleFor(String name) {
  final n = name.toLowerCase();
  if (n.contains('vaksin') || n.contains('obat') || n.contains('sakit')) {
    return const _ServiceStyle(
        Icons.vaccines_rounded, AppColors.vaccine, AppColors.vaccineSoft);
  }
  if (n.contains('mandi') || n.contains('grooming') || n.contains('cukur')) {
    return const _ServiceStyle(
        Icons.bathtub_rounded, AppColors.bathing, AppColors.bathingSoft);
  }
  if (n.contains('makan') || n.contains('pakan') || n.contains('food')) {
    return const _ServiceStyle(
        Icons.restaurant_rounded, AppColors.feeding, AppColors.feedingSoft);
  }
  if (n.contains('timbang') || n.contains('berat')) {
    return const _ServiceStyle(Icons.monitor_weight_rounded,
        AppColors.weightAccent, AppColors.weightAccentSoft);
  }
  if (n.contains('hamil') || n.contains('kandung')) {
    return const _ServiceStyle(
        Icons.favorite_rounded, AppColors.pregnancy, AppColors.pregnancySoft);
  }
  return const _ServiceStyle(
      Icons.content_cut_rounded, AppColors.petshop, AppColors.petshopSoft);
}

class _MitraServicesTabState extends State<MitraServicesTab> {
  final _service = MitraService();
  late Future<List<PetshopService>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyServices(widget.petshop.id);
    });
  }

  Future<void> _openAddScreen() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddServiceScreen(petshopId: widget.petshop.id),
      ),
    );
    if (saved == true) _load();
  }

  Future<void> _delete(PetshopService s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Layanan'),
        content: Text(
            'Hapus "${s.name}"? Slot jadwal yang terkait juga ikut terhapus.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _service.deleteService(s.id);
    _load();
  }

  Future<void> _openSlots(PetshopService s) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ManageSlotsScreen(service: s)),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.petshop,
        onPressed: _openAddScreen,
        icon: const Icon(Icons.add),
        label: const Text('Layanan'),
      ),
      body: FutureBuilder<List<PetshopService>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: const BoxDecoration(
                        color: AppColors.petshopSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.content_cut_rounded,
                          size: 36, color: AppColors.petshop),
                    ),
                    const SizedBox(height: 16),
                    Text('Belum ada layanan',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Tambahkan layanan seperti grooming atau\nvaksin lewat tombol di bawah',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _load(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final s = list[i];
                final style = _styleFor(s.name);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: (s.isActive ? style.color : AppColors.dotInactive)
                            .withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: s.isActive
                                ? style.soft
                                : AppColors.dotInactive.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(style.icon,
                              size: 23,
                              color: s.isActive
                                  ? style.color
                                  : AppColors.textSecondary),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(s.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14)),
                                  ),
                                  if (!s.isActive)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.dotInactive
                                            .withValues(alpha: 0.5),
                                        borderRadius:
                                            BorderRadius.circular(20),
                                      ),
                                      child: const Text('Nonaktif',
                                          style: TextStyle(fontSize: 10)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                s.durationMinutes != null
                                    ? '${s.priceLabel} • ${s.durationMinutes} menit'
                                    : s.priceLabel,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: () => _openSlots(s),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 14, color: style.color),
                                    const SizedBox(width: 4),
                                    Text('Lihat & atur jadwal',
                                        style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: style.color)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'slots') {
                              _openSlots(s);
                            } else if (v == 'toggle') {
                              await _service.toggleService(s.id, !s.isActive);
                              _load();
                            } else if (v == 'delete') {
                              _delete(s);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'slots',
                              child: Text('Kelola Jadwal / Slot'),
                            ),
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text(s.isActive
                                  ? 'Nonaktifkan'
                                  : 'Aktifkan Kembali'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}