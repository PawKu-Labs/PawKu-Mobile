import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/admin/services/admin_service.dart';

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
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.fact_check_rounded,
                      color: AppColors.primary, size: 18),
                ),
                const SizedBox(width: 12),
                Text('Persetujuan Petshop',
                    style: Theme.of(context).textTheme.headlineSmall),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: _FilterChip(
                    label: 'Menunggu',
                    selected: _filter == 'pending',
                    color: AppColors.warning,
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
                    color: AppColors.success,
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
                    color: AppColors.danger,
                    onTap: () {
                      setState(() => _filter = 'rejected');
                      _load();
                    },
                  ),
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
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final p = list[i];
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border(
                            left: BorderSide(color: _statusColor(), width: 4),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.04),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.petshopSoft,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.storefront_rounded,
                                        color: AppColors.petshop, size: 18),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(p.name,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15)),
                                  ),
                                  if (widget.isSuperAdmin)
                                    IconButton(
                                      icon: const Icon(Icons.delete_forever_rounded,
                                          color: AppColors.danger, size: 20),
                                      tooltip: 'Hapus Permanen (Super Admin)',
                                      onPressed: () => _deletePermanent(p),
                                    ),
                                ],
                              ),
                              if (p.address != null) ...[
                                const SizedBox(height: 8),
                                Text(p.address!,
                                    style: Theme.of(context).textTheme.bodyMedium),
                              ],
                              if (p.description != null) ...[
                                const SizedBox(height: 6),
                                Text(p.description!,
                                    style: Theme.of(context).textTheme.bodyMedium),
                              ],
                              if (_filter == 'pending') ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.success),
                                        onPressed: () => _approve(p),
                                        child: const Text('Setujui'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _reject(p),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.danger,
                                          side: const BorderSide(
                                              color: AppColors.danger),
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
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.color,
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
          color: selected ? color : AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
              color: selected ? color : AppColors.dotInactive),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}