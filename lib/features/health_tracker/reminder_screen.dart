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
        return Icons.restaurant_outlined;
      case 'bathing':
        return Icons.shower_outlined;
      case 'weight_update':
        return Icons.monitor_weight_outlined;
      default:
        return Icons.notifications_outlined;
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tambah Pengingat',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Jenis'),
                items: const [
                  DropdownMenuItem(
                      value: 'feeding', child: Text('Jadwal Makan')),
                  DropdownMenuItem(
                      value: 'bathing', child: Text('Jadwal Mandi')),
                  DropdownMenuItem(
                      value: 'weight_update',
                      child: Text('Update Berat Badan')),
                ],
                onChanged: (v) => setSheet(() => type = v!),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () async {
                  final p =
                      await showTimePicker(context: ctx, initialTime: time);
                  if (p != null) setSheet(() => time = p);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Jam'),
                  child: Text(time.format(ctx)),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: repeat,
                decoration: const InputDecoration(labelText: 'Pengulangan'),
                items: const [
                  DropdownMenuItem(value: 'daily', child: Text('Setiap hari')),
                  DropdownMenuItem(
                      value: 'weekly', child: Text('Setiap minggu')),
                ],
                onChanged: (v) => setSheet(() => repeat = v!),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan'),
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
        icon: const Icon(Icons.add),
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
                    const Icon(Icons.alarm_outlined,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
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
              Card(
                color: AppColors.primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline,
                          size: 18, color: AppColors.primary),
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
              ),
              const SizedBox(height: 16),
              ...list.map(
                (r) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primarySoft,
                      child: Icon(_iconFor(r.reminderType),
                          color: AppColors.primary, size: 20),
                    ),
                    title: Text(r.typeLabel,
                        style:
                            const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${r.timeLabel} • ${r.repeatInterval == 'daily' ? 'Setiap hari' : 'Setiap minggu'}',
                    ),
                    trailing: Switch(
                      value: r.isActive,
                      activeThumbColor: AppColors.primary,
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