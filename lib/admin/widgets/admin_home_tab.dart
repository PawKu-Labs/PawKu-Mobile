import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/admin/services/admin_service.dart';

/// FR-28: memonitor aktivitas keseluruhan sistem
class AdminHomeTab extends StatefulWidget {
  const AdminHomeTab({super.key});

  @override
  State<AdminHomeTab> createState() => _AdminHomeTabState();
}

class _AdminHomeTabState extends State<AdminHomeTab> {
  final _service = AdminService();
  late Future<AdminStats> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getStats();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminStats>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }
        final s = snapshot.data!;

        return RefreshIndicator(
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text('Monitoring Sistem',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('Ringkasan aktivitas seluruh aplikasi',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 20),

              Text('Pengguna', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                        label: 'Pemilik Kucing',
                        value: '${s.totalOwners}',
                        icon: Icons.pets,
                        color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                        label: 'Mitra Petshop',
                        value: '${s.totalMitra}',
                        icon: Icons.storefront_outlined,
                        color: AppColors.success),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                        label: 'Admin',
                        value: '${s.totalAdmins}',
                        icon: Icons.admin_panel_settings_outlined,
                        color: AppColors.warning),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Text('Status Petshop', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                        label: 'Disetujui',
                        value: '${s.petshopApproved}',
                        icon: Icons.check_circle_outline,
                        color: AppColors.success),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                        label: 'Menunggu',
                        value: '${s.petshopPending}',
                        icon: Icons.hourglass_top_outlined,
                        color: AppColors.warning),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                        label: 'Ditolak',
                        value: '${s.petshopRejected}',
                        icon: Icons.cancel_outlined,
                        color: AppColors.danger),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              Text('Aktivitas', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                        label: 'Total Booking',
                        value: '${s.totalBookings}',
                        icon: Icons.receipt_long_outlined,
                        color: AppColors.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                        label: 'Profil Kucing',
                        value: '${s.totalCats}',
                        icon: Icons.pets_outlined,
                        color: AppColors.primary),
                  ),
                ],
              ),

              if (s.petshopPending > 0) ...[
                const SizedBox(height: 20),
                Card(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.notifications_active_outlined,
                            color: AppColors.warning, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${s.petshopPending} petshop menunggu persetujuan kamu di tab Persetujuan',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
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
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold, color: color)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(
                    fontSize: 10, color: AppColors.textSecondary),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}