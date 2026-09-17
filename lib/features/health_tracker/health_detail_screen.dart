import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';
import 'package:pawku/features/health_tracker/weight_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_screen.dart';
import 'package:pawku/features/health_tracker/reminder_screen.dart';
import 'package:pawku/features/health_tracker/pregnancy_screen.dart';

/// Halaman pusat kesehatan per kucing — ringkasan + pintu masuk
/// ke semua submodul kesehatan.
class HealthDetailScreen extends StatefulWidget {
  final Cat cat;
  const HealthDetailScreen({super.key, required this.cat});

  @override
  State<HealthDetailScreen> createState() => _HealthDetailScreenState();
}

class _HealthDetailScreenState extends State<HealthDetailScreen> {
  final _service = HealthService();
  late Future<_Summary> _future;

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

  Future<_Summary> _fetch() async {
    final obesity = await _service.calculateObesity(widget.cat);
    final upcoming = await _service.getUpcomingVaccine(widget.cat.id!);
    final reminders = await _service.getReminders(widget.cat.id!);
    return _Summary(
      obesity: obesity,
      upcomingVaccine: upcoming,
      activeReminders: reminders.where((r) => r.isActive).length,
    );
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    _load(); // refresh ringkasan setelah balik
  }

  Color _statusColor(ObesityStatus s) {
    switch (s) {
      case ObesityStatus.normal:
        return AppColors.success;
      case ObesityStatus.overweight:
        return AppColors.danger;
      case ObesityStatus.underweight:
        return AppColors.warning;
      case ObesityStatus.unknown:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Kesehatan ${widget.cat.name}')),
      body: FutureBuilder<_Summary>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final s = snapshot.data!;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Header kucing
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: AppColors.primarySoft,
                        backgroundImage: widget.cat.photoUrl != null
                            ? NetworkImage(widget.cat.photoUrl!)
                            : null,
                        child: widget.cat.photoUrl == null
                            ? const Icon(Icons.pets,
                                color: AppColors.primary)
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.cat.name,
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold)),
                            Text(
                              '${widget.cat.breed ?? 'Ras tidak diketahui'} • ${widget.cat.ageLabel}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _statusColor(s.obesity.status)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          s.obesity.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _statusColor(s.obesity.status),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Text('Pantau Kesehatan',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),

              _MenuCard(
                icon: Icons.monitor_weight_outlined,
                title: 'Berat Badan & Obesitas',
                subtitle: s.obesity.currentWeight != null
                    ? 'Terakhir ${s.obesity.currentWeight} kg • ${s.obesity.label}'
                    : 'Belum ada catatan berat',
                onTap: () => _go(WeightScreen(cat: widget.cat)),
              ),
              _MenuCard(
                icon: Icons.vaccines_outlined,
                title: 'Riwayat Vaksin',
                subtitle: s.upcomingVaccine != null
                    ? 'Berikutnya: ${s.upcomingVaccine!.vaccineName}'
                    : 'Belum ada jadwal vaksin',
                onTap: () => _go(VaccineScreen(cat: widget.cat)),
              ),
              _MenuCard(
                icon: Icons.alarm_outlined,
                title: 'Pengingat Harian',
                subtitle: s.activeReminders > 0
                    ? '${s.activeReminders} pengingat aktif'
                    : 'Belum ada pengingat',
                onTap: () => _go(ReminderScreen(cat: widget.cat)),
              ),
              if (widget.cat.gender == 'betina')
                _MenuCard(
                  icon: Icons.child_care_outlined,
                  title: 'Kalkulator Kehamilan',
                  subtitle: 'Hitung perkiraan tanggal lahir',
                  onTap: () => _go(PregnancyScreen(cat: widget.cat)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Summary {
  final ObesityResult obesity;
  final VaccineRecord? upcomingVaccine;
  final int activeReminders;
  _Summary({
    required this.obesity,
    this.upcomingVaccine,
    required this.activeReminders,
  });
}

class _MenuCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        leading: CircleAvatar(
          backgroundColor: AppColors.primarySoft,
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}