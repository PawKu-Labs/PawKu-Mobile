import 'package:flutter/material.dart';
import 'package:pawku/admin/widgets/mitra_review_detail_screen.dart';
import 'package:pawku/admin/services/admin_service.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/models/mitra_type.dart';

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _fmtDay(DateTime? d) {
  if (d == null) return '-';
  final w = d.toUtc().add(const Duration(hours: 7));
  return '${w.day} ${_bulan[w.month - 1]} ${w.year}';
}

/// Satu baris pengajuan: data Mitra + waktu diajukan.
class _Row {
  final Petshop mitra;
  final DateTime? createdAt;
  _Row(this.mitra, this.createdAt);
}

/// FR-27: menyetujui/menolak pendaftaran Mitra baru.
/// Daftar ini ringkas; semua data lengkap (foto, pemilik, aturan, lokasi,
/// jam operasional) ada di MitraReviewDetailScreen, tempat keputusan dibuat.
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
  late Future<List<_Row>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  /// Dibaca langsung dari tabel mitras (bukan view lama) supaya jenis usaha
  /// dan aturan ikut terbaca. Antrian "Menunggu" diurutkan dari yang terlama.
  Future<List<_Row>> _fetch() async {
    final res = await supabase
        .from('mitras')
        .select()
        .eq('status', _filter)
        .order('created_at', ascending: _filter == 'pending');
    return (res as List).map((e) {
      final m = e as Map<String, dynamic>;
      return _Row(
        Petshop.fromJson(m),
        DateTime.tryParse(m['created_at'] as String? ?? ''),
      );
    }).toList();
  }

  Future<void> _open(Petshop p) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MitraReviewDetailScreen(mitraId: p.id),
      ),
    );
    if (changed == true) _load();
  }

  Future<void> _deletePermanent(Petshop p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Permanen'),
        content: Text(
          '"${p.name}" akan DIHAPUS PERMANEN beserta seluruh layanan dan '
          'slot-nya. Tindakan ini tidak bisa dibatalkan, dan akan ditolak '
          'database kalau Mitra ini masih punya riwayat booking.\n\n'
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

  void _setFilter(String f) {
    setState(() => _filter = f);
    _load();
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
                      'Persetujuan Mitra',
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
                      onTap: () => _setFilter('pending'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Disetujui',
                      selected: _filter == 'approved',
                      onTap: () => _setFilter('approved'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Ditolak',
                      selected: _filter == 'rejected',
                      onTap: () => _setFilter('rejected'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<_Row>>(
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
                        Text('Tidak ada pendaftaran di kategori ini',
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
                  // Bawah diberi ruang ekstra supaya kartu terakhir tidak
                  // tertutup bar navigasi yang melayang.
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final row = list[i];
                    return _ApprovalCard(
                      row: row,
                      filter: _filter,
                      isSuperAdmin: widget.isSuperAdmin,
                      statusColor: _statusColor(),
                      onOpen: () => _open(row.mitra),
                      onDelete: () => _deletePermanent(row.mitra),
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

/// Kartu ringkas satu pengajuan. Ketuk (atau tombol "Tinjau") untuk
/// membuka halaman detail lengkap.
class _ApprovalCard extends StatelessWidget {
  final _Row row;
  final String filter;
  final bool isSuperAdmin;
  final Color statusColor;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  const _ApprovalCard({
    required this.row,
    required this.filter,
    required this.isSuperAdmin,
    required this.statusColor,
    required this.onOpen,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = row.mitra;
    final type = MitraTypeX.fromCode(p.mitraType);
    final image = p.displayImageUrl;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border(left: BorderSide(color: statusColor, width: 4)),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: type.colorSoft,
                        borderRadius: BorderRadius.circular(16),
                        image: image != null
                            ? DecorationImage(
                                image: NetworkImage(image), fit: BoxFit.cover)
                            : null,
                      ),
                      child: image == null
                          ? Icon(type.icon, color: type.color, size: 26)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: type.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(type.icon, size: 12, color: type.color),
                                const SizedBox(width: 4),
                                Text(
                                  type.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: type.color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSuperAdmin)
                      IconButton(
                        icon: const Icon(Icons.delete_forever_rounded,
                            color: AppColors.danger, size: 20),
                        tooltip: 'Hapus Permanen (Super Admin)',
                        onPressed: onDelete,
                      ),
                  ],
                ),
                if (p.address != null && p.address!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.location_on_rounded,
                          size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          p.address!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.photo_library_outlined,
                        size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 5),
                    Text('${p.galleryPhotoUrls.length} foto',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(width: 14),
                    const Icon(Icons.event_note_rounded,
                        size: 14, color: AppColors.textSecondary),
                    const SizedBox(width: 5),
                    Text('Diajukan ${_fmtDay(row.createdAt)}',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: filter == 'pending'
                      ? ElevatedButton.icon(
                          onPressed: onOpen,
                          icon: const Icon(Icons.fact_check_rounded, size: 18),
                          label: const Text('Tinjau & Putuskan',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                          style: ElevatedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        )
                      : OutlinedButton.icon(
                          onPressed: onOpen,
                          icon: const Icon(Icons.visibility_outlined, size: 18),
                          label: const Text('Lihat Detail',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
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