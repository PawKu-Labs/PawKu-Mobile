import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/app_network_image.dart';
import 'package:pawku/core/error_view.dart';
import 'package:pawku/core/reconnect_refresh.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';
import 'package:pawku/features/health_tracker/cat_picker.dart';
import 'package:pawku/features/health_tracker/reminder_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_screen.dart';
import 'package:pawku/features/health_tracker/weight_screen.dart';
import 'package:pawku/features/health_tracker/pregnancy_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_calculator_screen.dart';

/// Tab Jadwal — menampilkan semua pengingat aktif dari seluruh kucing
/// milik user (tabel reminders), plus pintu masuk buat bikin jadwal baru.
///
/// Warna kategori memakai palet tema yang sama dengan dashboard mitra:
///  - Makan & Mandi  -> primary (oranye)
///  - Vaksin         -> success (hijau)
///  - Berat badan    -> info (biru)
///  - Kehamilan      -> warning (amber)
/// Warna di daftar jadwal aktif mengikuti warna kartu kategorinya.
class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key});

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> with ReconnectRefresh {
  final _healthService = HealthService();
  final _catService = CatService();
  int _segment = 0;
  late Future<_ScheduleData> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Dipanggil otomatis saat koneksi pulih (offline -> online):
  /// muat ulang jadwal supaya error lama saat offline hilang.
  @override
  void onReconnected() => _load();

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  /// Dipakai PawRefresh: muat ulang lalu tunggu selesai, jadi jejak kaki
  /// tetap muncul sampai datanya benar-benar sudah datang.
  Future<void> _refresh() async {
    _load();
    try {
      await _future;
    } catch (_) {
      // Error-nya sudah ditampilkan oleh FutureBuilder.
    }
  }

  Future<_ScheduleData> _fetch() async {
    final reminders = await _healthService.getAllActiveReminders();
    final cats = await _catService.getMyCats();
    return _ScheduleData(reminders: reminders, cats: cats);
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'feeding':
        return Icons.restaurant_outlined;
      case 'bathing':
        return Icons.shower_outlined;
      case 'weight_update':
        return Icons.monitor_weight_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'weight_update':
        return AppColors.info;
      case 'feeding':
      case 'bathing':
      default:
        return AppColors.primary;
    }
  }

  String _labelFor(String type) {
    switch (type) {
      case 'feeding':
        return 'Jadwal Makan';
      case 'bathing':
        return 'Jadwal Mandi';
      case 'weight_update':
        return 'Update Berat Badan';
      default:
        return type;
    }
  }

  Future<void> _goWithCatPicker(
    List<Cat> cats,
    Widget Function(Cat) builder,
  ) async {
    if (cats.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambah profil kucing dulu ya')),
      );
      return;
    }
    final cat = await showCatPicker(context, cats);
    if (cat == null || !mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => builder(cat)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ScheduleData>(
      future: _future,
      builder: (context, snapshot) {
        // Loader layar penuh cuma untuk muat pertama kali. Saat refresh,
        // data lama tetap tampil dan jejak kaki muncul dari PawRefresh.
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: PawLoader());
        }
        if (snapshot.hasError && !snapshot.hasData) {
          debugPrint('SCHEDULE LOAD ERROR: ${snapshot.error}');
          return ErrorRetryView(
            error: snapshot.error!,
            title: 'Gagal memuat jadwal',
            onRetry: _load,
          );
        }
        final data = snapshot.data!;

        return PawRefresh(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Center(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _SegmentButton(
                        label: 'Jadwal Aktif',
                        selected: _segment == 0,
                        onTap: () => setState(() => _segment = 0),
                      ),
                      _SegmentButton(
                        label: 'Buat Jadwal',
                        selected: _segment == 1,
                        onTap: () => setState(() => _segment = 1),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              if (_segment == 0)
                ..._buildAktif(data)
              else
                ..._buildBuatJadwal(data.cats),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildAktif(_ScheduleData data) {
    if (data.reminders.isEmpty) {
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Icon(
                  Icons.event_busy,
                  size: 48,
                  color: AppColors.dotInactive,
                ),
                const SizedBox(height: 14),
                Text(
                  'Belum ada jadwal aktif',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Buat jadwal makan, mandi, atau timbang\nlewat tab "Buat Jadwal"',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ];
    }

    return data.reminders.map((row) {
      final r = Reminder.fromJson(row);
      final catData = row['cats'] as Map<String, dynamic>?;
      final catName = catData?['name'] as String? ?? 'Kucing';
      final catPhoto = catData?['photo_url'] as String?;
      final typeColor = _colorFor(r.reminderType);

      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: catPhoto != null
                    ? AppColors.primarySoft
                    : typeColor.withValues(alpha: 0.15),
                backgroundImage: catPhoto != null
                    ? cachedImageProvider(catPhoto, width: 150)
                    : null,
                child: catPhoto == null
                    ? Icon(_iconFor(r.reminderType), color: typeColor)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.timeLabel,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      _labelFor(r.reminderType),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      catName,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Icon(_iconFor(r.reminderType), color: typeColor, size: 22),
            ],
          ),
        ),
      );
    }).toList();
  }

  List<Widget> _buildBuatJadwal(List<Cat> cats) {
    return [
      Text(
        'Pilih jenis jadwal',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 0.95,
        children: [
          _ScheduleTypeCard(
            icon: Icons.restaurant_rounded,
            color: AppColors.primary,
            colorSoft: AppColors.primarySoft,
            title: 'Jadwal Makan & Mandi',
            onTap: () => _goWithCatPicker(cats, (c) => ReminderScreen(cat: c)),
          ),
          _ScheduleTypeCard(
            icon: Icons.vaccines_rounded,
            color: AppColors.success,
            colorSoft: AppColors.successSoft,
            title: 'Jadwal Vaksin',
            onTap: () => _goWithCatPicker(cats, (c) => VaccineScreen(cat: c)),
          ),
          _ScheduleTypeCard(
            icon: Icons.calculate_rounded,
            color: AppColors.success,
            colorSoft: AppColors.successSoft,
            title: 'Kalkulator Vaksin',
            onTap: () =>
                _goWithCatPicker(cats, (c) => VaccineCalculatorScreen(cat: c)),
          ),
          _ScheduleTypeCard(
            icon: Icons.monitor_weight_rounded,
            color: AppColors.info,
            colorSoft: AppColors.infoSoft,
            title: 'Catat Berat Badan',
            onTap: () => _goWithCatPicker(cats, (c) => WeightScreen(cat: c)),
          ),
          _ScheduleTypeCard(
            icon: Icons.child_care_rounded,
            color: AppColors.warning,
            colorSoft: AppColors.warningSoft,
            title: 'Kalkulator Kehamilan',
            onTap: () => _goWithCatPicker(cats, (c) => PregnancyScreen(cat: c)),
          ),
        ],
      ),
    ];
  }
}

class _ScheduleData {
  final List<Map<String, dynamic>> reminders;
  final List<Cat> cats;
  _ScheduleData({required this.reminders, required this.cats});
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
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
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Kartu grid gaya "pilih kategori" -- ikon bulat warna di atas,
/// label di bawah, tanpa subtitle/chevron. Gantinya list menu memanjang.
class _ScheduleTypeCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color colorSoft;
  final String title;
  final VoidCallback onTap;

  const _ScheduleTypeCard({
    required this.icon,
    required this.color,
    required this.colorSoft,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: colorSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                  height: 1.2,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}