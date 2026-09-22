import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/admin/services/admin_service.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

/// FR-27: menyetujui/menolak pendaftaran petshop baru
/// FR-31: hapus permanen -- cuma tombolnya muncul kalau isSuperAdmin
class PetshopApprovalTab extends StatefulWidget {
  final bool isSuperAdmin;
  const PetshopApprovalTab({super.key, required this.isSuperAdmin});

  @override
  State<PetshopApprovalTab> createState() => _PetshopApprovalTabState();
}

class _PetshopApprovalTabState extends State<PetshopApprovalTab> {
  final _service = AdminService();
  String _filter = 'pending';
  late Future<List<Petshop>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getPetshopsByStatus(_filter);
    });
  }

  Future<void> _approve(Petshop p) async {
    try {
      await _service.approvePetshop(p.id);
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${p.name} disetujui')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  Future<void> _reject(Petshop p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tolak Pendaftaran'),
        content: Text('Tolak pendaftaran "${p.name}"? Toko masih tersimpan, '
            'pemiliknya bisa menghubungi Admin untuk info lebih lanjut.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Tolak', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.rejectPetshop(p.id);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  Future<void> _deletePermanent(Petshop p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Permanen'),
        content: Text(
          '"${p.name}" akan DIHAPUS PERMANEN beserta seluruh layanan, '
          'slot, dan riwayat booking-nya. Tindakan ini tidak bisa dibatalkan.\n\n'
          'Hanya Super Admin yang bisa melakukan ini (FR-31).',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Permanen',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.deletePetshopPermanently(p.id);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  Color _statusColor() {
    switch (_filter) {
      case 'approved':
        return AppColors.success;
      case 'rejected':
        return AppColors.danger;
      default:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(
            20,
            MediaQuery.of(context).padding.top + 20,
            20,
            22,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.primary, const Color(0xFF9775FA)],
            ),
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(28),
              bottomRight: Radius.circular(28),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.fact_check_rounded,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text(
                      'Persetujuan Petshop',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _FilterChip(
                      label: 'Menunggu',
                      selected: _filter == 'pending',
                      onTap: () {
                        setState(() => _filter = 'pending');
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Disetujui',
                      selected: _filter == 'approved',
                      onTap: () {
                        setState(() => _filter = 'approved');
                        _load();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Ditolak',
                      selected: _filter == 'rejected',
                      onTap: () {
                        setState(() => _filter = 'rejected');
                        _load();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Petshop>>(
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
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.inbox_rounded,
                              size: 40, color: AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        Text('Tidak ada petshop di kategori ini',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                onRefresh: () async => _load(),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i];
                    return _PetshopApprovalCard(
                      petshop: p,
                      filter: _filter,
                      isSuperAdmin: widget.isSuperAdmin,
                      statusColor: _statusColor(),
                      onApprove: () => _approve(p),
                      onReject: () => _reject(p),
                      onDelete: () => _deletePermanent(p),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Kartu satu pengajuan petshop -- lengkap: logo, galeri foto, no HP,
/// alamat, deskripsi, peta lokasi (read-only), jam operasional. Jam
/// operasional di-fetch sendiri (lazy) di sini biar list utama gak
/// nunggu N query sekaligus pas awal buka tab.
class _PetshopApprovalCard extends StatefulWidget {
  final Petshop petshop;
  final String filter;
  final bool isSuperAdmin;
  final Color statusColor;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onDelete;

  const _PetshopApprovalCard({
    required this.petshop,
    required this.filter,
    required this.isSuperAdmin,
    required this.statusColor,
    required this.onApprove,
    required this.onReject,
    required this.onDelete,
  });

  @override
  State<_PetshopApprovalCard> createState() => _PetshopApprovalCardState();
}

class _PetshopApprovalCardState extends State<_PetshopApprovalCard> {
  late Future<List<OperatingHour>> _hoursFuture;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _hoursFuture = AdminService().getOperatingHours(widget.petshop.id);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.petshop;
    final hasLocation = p.latitude != null && p.longitude != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border(
          left: BorderSide(color: widget.statusColor, width: 4),
        ),
        boxShadow: [
          BoxShadow(
            color: widget.statusColor.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppColors.petshopSoft,
                    borderRadius: BorderRadius.circular(14),
                    image: p.displayImageUrl != null
                        ? DecorationImage(
                            image: NetworkImage(p.displayImageUrl!),
                            fit: BoxFit.cover)
                        : null,
                  ),
                  child: p.displayImageUrl == null
                      ? const Icon(Icons.storefront_rounded,
                          color: AppColors.petshop, size: 24)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      if (p.phoneNumber != null) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(Icons.call_rounded,
                                size: 13, color: AppColors.textSecondary),
                            const SizedBox(width: 5),
                            Text(p.phoneNumber!,
                                style:
                                    Theme.of(context).textTheme.bodyMedium),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.isSuperAdmin)
                  IconButton(
                    icon: const Icon(Icons.delete_forever_rounded,
                        color: AppColors.danger, size: 20),
                    tooltip: 'Hapus Permanen (Super Admin)',
                    onPressed: widget.onDelete,
                  ),
              ],
            ),

            if (p.address != null) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on_rounded,
                      size: 15, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(p.address!,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ],
              ),
            ],
            if (p.description != null) ...[
              const SizedBox(height: 6),
              Text(p.description!,
                  style: Theme.of(context).textTheme.bodyMedium),
            ],

            // Galeri foto
            if (p.galleryPhotoUrls.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: p.galleryPhotoUrls.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      p.galleryPhotoUrls[i],
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 64,
                        height: 64,
                        color: AppColors.dotInactive.withValues(alpha: 0.3),
                        child: const Icon(Icons.broken_image_outlined,
                            size: 18, color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
            ],

            // Tombol buka detail (peta + jam operasional), biar list
            // gak berat/panjang banget kalau ada banyak pengajuan
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      _expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _expanded
                          ? 'Sembunyikan lokasi & jam buka'
                          : 'Lihat lokasi & jam buka',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_expanded) ...[
              const SizedBox(height: 8),
              if (hasLocation) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: LocationMapPicker(
                    readOnly: true,
                    height: 140,
                    initialLat: p.latitude,
                    initialLng: p.longitude,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              FutureBuilder<List<OperatingHour>>(
                future: _hoursFuture,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    );
                  }
                  final hours = snap.data ?? [];
                  if (hours.isEmpty) {
                    return Text('Jam operasional belum diisi',
                        style: Theme.of(context).textTheme.bodyMedium);
                  }
                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: hours.map((h) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: h.isClosed
                              ? AppColors.danger.withValues(alpha: 0.08)
                              : AppColors.weightAccentSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.dayName.substring(0, 3),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: h.isClosed
                                    ? AppColors.danger
                                    : AppColors.weightAccent,
                              ),
                            ),
                            Text(
                              h.label,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],

            if (widget.filter == 'pending') ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.success),
                      onPressed: widget.onApprove,
                      child: const Text('Setujui'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                      ),
                      child: const Text('Tolak'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.primary : Colors.white,
          ),
        ),
      ),
    );
  }
}