import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/manage_slots_screen.dart';

/// FR-23: kelola daftar layanan beserta harga dan slot tersedia
class MitraServicesTab extends StatefulWidget {
  final Petshop petshop;
  const MitraServicesTab({super.key, required this.petshop});

  @override
  State<MitraServicesTab> createState() => _MitraServicesTabState();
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

  Future<void> _openAddDialog() async {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    final durationController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Layanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nama Layanan'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: priceController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Harga (Rp)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: durationController,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'Durasi (menit, opsional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan')),
        ],
      ),
    );

    if (saved != true) return;
    final price = double.tryParse(priceController.text.trim());
    if (nameController.text.trim().isEmpty || price == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama dan harga wajib diisi')),
        );
      }
      return;
    }

    try {
      await _service.addService(
        petshopId: widget.petshop.id,
        name: nameController.text.trim(),
        price: price,
        durationMinutes: int.tryParse(durationController.text.trim()),
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddDialog,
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
                    const Icon(Icons.content_cut,
                        size: 56, color: AppColors.dotInactive),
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final s = list[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      backgroundColor: s.isActive
                          ? AppColors.primarySoft
                          : AppColors.dotInactive.withValues(alpha: 0.4),
                      child: Icon(Icons.content_cut,
                          size: 18,
                          color: s.isActive
                              ? AppColors.primary
                              : AppColors.textSecondary),
                    ),
                    title: Text(s.name,
                        style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      s.durationMinutes != null
                          ? '${s.priceLabel} • ${s.durationMinutes} menit'
                          : s.priceLabel,
                    ),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'slots') {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ManageSlotsScreen(service: s),
                            ),
                          );
                          _load();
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
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ManageSlotsScreen(service: s),
                        ),
                      );
                      _load();
                    },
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