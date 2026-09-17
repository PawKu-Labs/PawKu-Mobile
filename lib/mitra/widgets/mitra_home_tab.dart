import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-26: laporan sederhana (jumlah booking, layanan terlaris)
class MitraHomeTab extends StatefulWidget {
  final Petshop petshop;
  const MitraHomeTab({super.key, required this.petshop});

  @override
  State<MitraHomeTab> createState() => _MitraHomeTabState();
}

class _MitraHomeTabState extends State<MitraHomeTab> {
  final _service = MitraService();
  late Future<MitraReport> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getReport(widget.petshop.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MitraReport>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }
        final r = snapshot.data!;

        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text('Halo, ${widget.petshop.name}!',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('Ringkasan aktivitas tokomu',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 20),

              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      label: 'Total Booking',
                      value: '${r.totalBooking}',
                      icon: Icons.receipt_long_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Menunggu',
                      value: '${r.menunggu}',
                      icon: Icons.hourglass_top_outlined,
                      color: AppColors.warning,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      label: 'Selesai',
                      value: '${r.selesai}',
                      icon: Icons.check_circle_outline,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              Text('Layanan Terlaris',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (r.rincianPerLayanan.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text('Belum ada data booking',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: r.rincianPerLayanan.map((entry) {
                        final isTop = entry.key == r.layananTerlaris;
                        final pct = r.totalBooking == 0
                            ? 0.0
                            : entry.value / r.totalBooking;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (isTop)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 6),
                                      child: Icon(Icons.star,
                                          size: 14,
                                          color: AppColors.warning),
                                    ),
                                  Expanded(
                                    child: Text(entry.key,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13)),
                                  ),
                                  Text('${entry.value} booking',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: pct,
                                  minHeight: 6,
                                  backgroundColor: AppColors.dotInactive,
                                  valueColor: AlwaysStoppedAnimation(
                                    isTop
                                        ? AppColors.primary
                                        : AppColors.dotInactive
                                            .withValues(alpha: 0.9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

              const SizedBox(height: 24),
              if (widget.petshop.status == 'approved')
                Card(
                  color: AppColors.success.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle,
                            size: 18, color: AppColors.success),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Tokomu aktif dan sudah tampil di pencarian pemilik kucing',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}