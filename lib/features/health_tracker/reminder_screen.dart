import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

/// FR-12, FR-14, FR-15: pengingat makan, mandi, update berat
class ReminderScreen extends StatefulWidget {
  final Cat cat;
  const ReminderScreen({super.key, required this.cat});

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final _service = HealthService();
  late Future<List<Reminder>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getReminders(widget.cat.id!);
    });
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'feeding':
        return Icons.restaurant_rounded;
      case 'bathing':
        return Icons.bathtub_rounded;
      case 'weight_update':
        return Icons.monitor_weight_rounded;
      default:
        return Icons.notifications_rounded;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'feeding':
        return AppColors.feeding;
      case 'bathing':
        return AppColors.bathing;
      case 'weight_update':
        return AppColors.weightAccent;
      default:
        return AppColors.primary;
    }
  }

  Color _colorSoftFor(String type) {
    switch (type) {
      case 'feeding':
        return AppColors.feedingSoft;
      case 'bathing':
        return AppColors.bathingSoft;
      case 'weight_update':
        return AppColors.weightAccentSoft;
      default:
        return AppColors.primarySoft;
    }
  }

  Future<void> _openAddSheet() async {
    String type = 'feeding';
    String repeat = 'daily';
    TimeOfDay time = const TimeOfDay(hour: 8, minute: 0);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 22,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.dotInactive,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Pengingat Baru',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('Mau diingetin soal apa nih?',
                  style: Theme.of(ctx).textTheme.bodyMedium),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _ReminderTypeCard(
                      icon: Icons.restaurant_rounded,
                      label: 'Makan',
                      color: AppColors.feeding,
                      colorSoft: AppColors.feedingSoft,
                      selected: type == 'feeding',
                      onTap: () => setSheet(() => type = 'feeding'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ReminderTypeCard(
                      icon: Icons.bathtub_rounded,
                      label: 'Mandi',
                      color: AppColors.bathing,
                      colorSoft: AppColors.bathingSoft,
                      selected: type == 'bathing',
                      onTap: () => setSheet(() => type = 'bathing'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _ReminderTypeCard(
                      icon: Icons.monitor_weight_rounded,
                      label: 'Berat',
                      color: AppColors.weightAccent,
                      colorSoft: AppColors.weightAccentSoft,
                      selected: type == 'weight_update',
                      onTap: () => setSheet(() => type = 'weight_update'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final p =
                      await showTimePicker(context: ctx, initialTime: time);
                  if (p != null) setSheet(() => time = p);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.access_time_rounded,
                          size: 20, color: _colorFor(type)),
                      const SizedBox(width: 12),
                      Text('Jam',
                          style: Theme.of(ctx)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: AppColors.textPrimary)),
                      const Spacer(),
                      Text(
                        time.format(ctx),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _RepeatChip(
                      label: 'Setiap hari',
                      selected: repeat == 'daily',
                      color: _colorFor(type),
                      onTap: () => setSheet(() => repeat = 'daily'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _RepeatChip(
                      label: 'Setiap minggu',
                      selected: repeat == 'weekly',
                      color: _colorFor(type),
                      onTap: () => setSheet(() => repeat = 'weekly'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _colorFor(type),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Simpan Pengingat'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;

    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');

    try {
      await _service.addReminder(Reminder(
        catId: widget.cat.id!,
        reminderType: type,
        scheduledTime: '$hh:$mm:00',
        repeatInterval: repeat,
      ));
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Pengingat ${widget.cat.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah'),
      ),
      body: FutureBuilder<List<Reminder>>(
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
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppColors.feedingSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.alarm_add_rounded,
                          size: 44, color: AppColors.feeding),
                    ),
                    const SizedBox(height: 20),
                    Text('Belum ada pengingat',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Atur pengingat makan, mandi, atau\ntimbang berat badan',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        size: 20, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Notifikasi push belum aktif. Pengingat masih tersimpan '
                        'sebagai jadwal di aplikasi.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ...list.map(
                (r) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    leading: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: _colorSoftFor(r.reminderType),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_iconFor(r.reminderType),
                          color: _colorFor(r.reminderType), size: 22),
                    ),
                    title: Text(r.typeLabel,
                        style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${r.timeLabel} • ${r.repeatInterval == 'daily' ? 'Setiap hari' : 'Setiap minggu'}',
                    ),
                    trailing: Switch(
                      value: r.isActive,
                      activeThumbColor: _colorFor(r.reminderType),
                      onChanged: (v) async {
                        await _service.toggleReminder(r.id!, v);
                        _load();
                      },
                    ),
                    onLongPress: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Hapus Pengingat'),
                          content: Text('Hapus ${r.typeLabel} jam ${r.timeLabel}?'),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Batal')),
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Hapus',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await _service.deleteReminder(r.id!);
                        _load();
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tekan lama buat hapus pengingat',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}

/// Kartu pilihan kategori pengingat — lingkaran ikon berwarna + label,
/// dengan indikator terpilih (border + centang kecil).
class _ReminderTypeCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color colorSoft;
  final bool selected;
  final VoidCallback onTap;

  const _ReminderTypeCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.colorSoft,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? colorSoft : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : AppColors.divider,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : colorSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 24),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? color : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            if (selected)
              Positioned(
                top: -6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 11, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Chip pilihan pengulangan (harian/mingguan), warnanya ngikut
/// kategori pengingat yang lagi dipilih di atas.
class _RepeatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _RepeatChip({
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : AppColors.background,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: selected ? color : AppColors.divider,
          ),
        ),
        child: Text(
          label,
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