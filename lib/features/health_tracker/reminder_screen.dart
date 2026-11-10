import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/reminder_alarm_service.dart'; // ← baru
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

  static const _groupOrder = ['feeding', 'bathing', 'weight_update'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Ambil pengingat, lalu jadwalkan ulang alarm di Android (← diubah)
  void _load() {
    setState(() {
      _future = _service.getReminders(widget.cat.id!).then((list) async {
        try {
          await ReminderAlarmService.syncAll(
              list, widget.cat.id.toString(), widget.cat.name);
        } catch (e) {
          debugPrint('Gagal menjadwalkan alarm: $e');
        }
        return list;
      });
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

  String _groupTitle(String type) {
    switch (type) {
      case 'feeding':
        return 'Jadwal Makan';
      case 'bathing':
        return 'Jadwal Mandi';
      case 'weight_update':
        return 'Timbang Berat';
      default:
        return 'Lainnya';
    }
  }

  // ---------------------------------------------------------------
  // Tambah & hapus
  // ---------------------------------------------------------------
  Future<void> _openAddSheet() async {
    String type = 'feeding';
    String repeat = 'daily';
    TimeOfDay time = const TimeOfDay(hour: 8, minute: 0);

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom +
                MediaQuery.of(ctx).padding.bottom +
                16,
          ),
          child: SingleChildScrollView(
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
                _FieldTile(
                  icon: Icons.access_time_rounded,
                  label: 'Jam',
                  value: time.format(ctx),
                  color: _colorFor(type),
                  onTap: () async {
                    final p = await showTimePicker(
                        context: ctx, initialTime: time);
                    if (p != null) setSheet(() => time = p);
                  },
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
                _SheetButtons(
                  color: _colorFor(type),
                  saveLabel: 'Simpan Pengingat',
                  onCancel: () => Navigator.pop(ctx, false),
                  onSave: () => Navigator.pop(ctx, true),
                ),
              ],
            ),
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

  Future<void> _confirmDelete(Reminder r) async {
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
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _service.deleteReminder(r.id!);
      _load();
    }
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  Widget _buildReminderCard(Reminder r) {
    final color = _colorFor(r.reminderType);
    final soft = _colorSoftFor(r.reminderType);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: Opacity(
              opacity: r.isActive ? 1 : 0.5,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: soft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_iconFor(r.reminderType),
                        color: color, size: 23),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.timeLabel,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 20),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${r.typeLabel} • ${r.repeatInterval == 'daily' ? 'Setiap hari' : 'Setiap minggu'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Switch(
            value: r.isActive,
            activeThumbColor: color,
            onChanged: (v) async {
              await _service.toggleReminder(r.id!, v);
              _load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppColors.textSecondary,
            onPressed: () => _confirmDelete(r),
          ),
        ],
      ),
    );
  }

  Widget _buildGroup(String type, List<Reminder> items) {
    final color = _colorFor(type);
    final soft = _colorSoftFor(type);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10, top: 6),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
                child: Icon(_iconFor(type), size: 15, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _groupTitle(type),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: soft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${items.length}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
        ...items.map(_buildReminderCard),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Pengingat ${widget.cat.name}')),
      bottomNavigationBar: _BottomActionBar(
        label: 'Tambah Pengingat',
        icon: Icons.add_alarm_rounded,
        color: AppColors.feeding,
        onPressed: _openAddSheet,
      ),
      body: FutureBuilder<List<Reminder>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: PawLoader());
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

          final others = list
              .where((r) => !_groupOrder.contains(r.reminderType))
              .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_rounded,
                        size: 20, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        // ← diubah: teks tips
                        'Alarm akan berbunyi sampai kamu menekan Matikan '
                        '(maksimal 5 menit) 🔔 '
                        'Pastikan izin notifikasi dan alarm sudah diaktifkan.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (final type in _groupOrder)
                if (list.any((r) => r.reminderType == type))
                  _buildGroup(
                    type,
                    list.where((r) => r.reminderType == type).toList(),
                  ),
              if (others.isNotEmpty) _buildGroup('other', others),
            ],
          );
        },
      ),
    );
  }
}

// ===================================================================
// Komponen bersama
// ===================================================================

/// Bar tombol bawah: aman dari tombol navigasi HP (SafeArea) dan diberi
/// jarak supaya tidak menempel ke tepi layar.
class _BottomActionBar extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onPressed;

  const _BottomActionBar({
    required this.label,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon, size: 22),
              label: Text(
                label,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol Batal + Simpan berdampingan di bottom sheet.
class _SheetButtons extends StatelessWidget {
  final Color color;
  final String saveLabel;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  const _SheetButtons({
    required this.color,
    required this.saveLabel,
    required this.onCancel,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 50,
            child: OutlinedButton(
              onPressed: onCancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                side: BorderSide(color: AppColors.divider),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text('Batal',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: onSave,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Text(saveLabel,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Kotak pilihan (jam dll.) yang bisa diketuk.
class _FieldTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _FieldTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.divider),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 12),
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: AppColors.textPrimary)),
              const Spacer(),
              Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ],
          ),
        ),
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
            SizedBox(
              width: double.infinity,
              child: Column(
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
        height: 44,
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