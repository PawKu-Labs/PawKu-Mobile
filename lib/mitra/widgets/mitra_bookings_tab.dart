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
        return AppColors.feeding;
      case 'dilayani':
        return AppColors.booking;
      case 'selesai':
        return AppColors.weightAccent;
      default:
        return AppColors.danger;
    }
  }

  /// Dialog konfirmasi bulat & berwarna -- dipakai buat "Mulai Layani",
  /// "Tandai Selesai", dan "Batalkan" biar semua aksi penting di sini
  /// selalu minta konfirmasi dulu, bukan langsung nembak begitu diklik.
  Future<bool> _confirm({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: color),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result == true;
  }

  Future<void> _onAdvanceTap(Booking b) async {
    final isStart = b.status == 'menunggu';
    final ok = await _confirm(
      icon: isStart ? Icons.content_cut_rounded : Icons.celebration_rounded,
      color: isStart ? AppColors.booking : AppColors.weightAccent,
      title: isStart ? 'Mulai Layani?' : 'Tandai Selesai?',
      message: isStart
          ? '${b.serviceName ?? 'Layanan'} untuk ${b.catName ?? 'kucing'} (#${b.queueNumber ?? '-'}) akan mulai dilayani.'
          : '${b.serviceName ?? 'Layanan'} untuk ${b.catName ?? 'kucing'} (#${b.queueNumber ?? '-'}) akan ditandai selesai.',
      confirmLabel: isStart ? 'Ya, Mulai' : 'Ya, Selesai',
    );
    if (!ok) return;
    await _advanceStatus(b, isStart ? 'dilayani' : 'selesai');
  }

  Future<void> _advanceStatus(Booking b, String next) async {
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
    final ok = await _confirm(
      icon: Icons.cancel_rounded,
      color: AppColors.danger,
      title: 'Batalkan Booking?',
      message:
          'Antrian #${b.queueNumber ?? '-'} (${b.catName ?? 'kucing'}) akan dibatalkan dan tidak bisa dikembalikan.',
      confirmLabel: 'Ya, Batalkan',
    );
    if (!ok) return;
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _FilterChip(
                      label: 'Aktif',
                      icon: Icons.bolt_rounded,
                      selected: _filter == 'aktif',
                      onTap: () => setState(() => _filter = 'aktif'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FilterChip(
                      label: 'Selesai',
                      icon: Icons.check_circle_rounded,
                      selected: _filter == 'selesai',
                      onTap: () => setState(() => _filter = 'selesai'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _FilterChip(
                      label: 'Semua',
                      icon: Icons.apps_rounded,
                      selected: _filter == 'semua',
                      onTap: () => setState(() => _filter = 'semua'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Column(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: const BoxDecoration(
                            color: AppColors.bookingSoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.inbox_rounded,
                              size: 34, color: AppColors.booking),
                        ),
                        const SizedBox(height: 16),
                        Text('Tidak ada booking di kategori ini',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                )
              else
                ...list.map((b) {
                  final color = _statusColor(b.status);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                        Container(
                          width: 5,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.horizontal(
                                left: Radius.circular(20)),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: AppColors.booking,
                                        borderRadius:
                                            BorderRadius.circular(20),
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
                                        color: color.withValues(alpha: 0.14),
                                        borderRadius:
                                            BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        b.statusLabel,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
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
                                              size: 14,
                                              color: AppColors.primary)
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(b.catName ?? 'Kucing',
                                        style: const TextStyle(fontSize: 13)),
                                    const Spacer(),
                                    if (b.slotDate != null)
                                      Text(
                                        '${b.slotDate!.day} ${_months[b.slotDate!.month - 1]} • ${b.slotTime?.substring(0, 5) ?? ''}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                  ],
                                ),
                                if (b.notes != null &&
                                    b.notes!.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      b.notes!,
                                      style:
                                          Theme.of(context).textTheme.bodyMedium,
                                    ),
                                  ),
                                ],
                                if (b.status == 'menunggu' ||
                                    b.status == 'dilayani') ...[
                                  const SizedBox(height: 14),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                              backgroundColor: color),
                                          onPressed: () => _onAdvanceTap(b),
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
                                        icon: const Icon(Icons.close_rounded,
                                            color: AppColors.danger),
                                        tooltip: 'Batalkan',
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.booking : AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
              color: selected ? AppColors.booking : AppColors.dotInactive),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                size: 15,
                color: selected ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}