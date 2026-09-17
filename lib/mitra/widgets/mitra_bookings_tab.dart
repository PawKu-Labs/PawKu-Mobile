import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-24, FR-25: lihat & kelola booking/antrian masuk, ubah status
class MitraBookingsTab extends StatefulWidget {
  final Petshop petshop;
  const MitraBookingsTab({super.key, required this.petshop});

  @override
  State<MitraBookingsTab> createState() => _MitraBookingsTabState();
}

class _MitraBookingsTabState extends State<MitraBookingsTab> {
  final _service = MitraService();
  late Future<List<Booking>> _future;
  String _filter = 'aktif'; // aktif / selesai / semua

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getIncomingBookings(widget.petshop.id);
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.warning;
      case 'dilayani':
        return AppColors.primary;
      case 'selesai':
        return AppColors.success;
      default:
        return AppColors.danger;
    }
  }

  Future<void> _advanceStatus(Booking b) async {
    late String next;
    if (b.status == 'menunggu') {
      next = 'dilayani';
    } else if (b.status == 'dilayani') {
      next = 'selesai';
    } else {
      return;
    }
    try {
      await _service.updateBookingStatus(b.id!, next);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal update: $e')));
      }
    }
  }

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Booking'),
        content: Text(
            'Batalkan booking antrian #${b.queueNumber} (${b.catName ?? 'kucing'})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tidak')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child:
                const Text('Batalkan', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _service.updateBookingStatus(b.id!, 'dibatalkan');
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Booking>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }
        var list = snapshot.data ?? [];
        if (_filter == 'aktif') {
          list = list
              .where((b) => b.status == 'menunggu' || b.status == 'dilayani')
              .toList();
        } else if (_filter == 'selesai') {
          list = list.where((b) => b.status == 'selesai').toList();
        }

        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _FilterChip(
                      label: 'Aktif',
                      selected: _filter == 'aktif',
                      onTap: () => setState(() => _filter = 'aktif'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Selesai',
                      selected: _filter == 'selesai',
                      onTap: () => setState(() => _filter = 'selesai'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterChip(
                      label: 'Semua',
                      selected: _filter == 'semua',
                      onTap: () => setState(() => _filter = 'semua'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_outlined,
                            size: 48, color: AppColors.dotInactive),
                        const SizedBox(height: 12),
                        Text('Tidak ada booking di kategori ini',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                )
              else
                ...list.map((b) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '#${b.queueNumber ?? '-'}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(b.serviceName ?? 'Layanan',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _statusColor(b.status)
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    b.statusLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: _statusColor(b.status),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: AppColors.primarySoft,
                                  backgroundImage: b.catPhotoUrl != null
                                      ? NetworkImage(b.catPhotoUrl!)
                                      : null,
                                  child: b.catPhotoUrl == null
                                      ? const Icon(Icons.pets,
                                          size: 14, color: AppColors.primary)
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Text(b.catName ?? 'Kucing',
                                    style: const TextStyle(fontSize: 13)),
                                const Spacer(),
                                if (b.slotDate != null)
                                  Text(
                                    '${b.slotDate!.day} ${_months[b.slotDate!.month - 1]} • ${b.slotTime?.substring(0, 5) ?? ''}',
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                              ],
                            ),
                            if (b.notes != null && b.notes!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  b.notes!,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                            ],
                            if (b.status == 'menunggu' ||
                                b.status == 'dilayani') ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () => _advanceStatus(b),
                                      child: Text(
                                        b.status == 'menunggu'
                                            ? 'Mulai Layani'
                                            : 'Tandai Selesai',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    onPressed: () => _cancel(b),
                                    icon: const Icon(Icons.close,
                                        color: AppColors.danger),
                                    tooltip: 'Batalkan',
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    )),
            ],
          ),
        );
      },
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
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.dotInactive),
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