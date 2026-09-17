import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-23: bagian slot waktu dari pengelolaan layanan
class ManageSlotsScreen extends StatefulWidget {
  final PetshopService service;
  const ManageSlotsScreen({super.key, required this.service});

  @override
  State<ManageSlotsScreen> createState() => _ManageSlotsScreenState();
}

class _ManageSlotsScreenState extends State<ManageSlotsScreen> {
  final _service = MitraService();
  late Future<List<ServiceSlot>> _future;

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
      _future = _service.getSlots(widget.service.id);
    });
  }

  Future<void> _openAddDialog() async {
    DateTime date = DateTime.now().add(const Duration(days: 1));
    TimeOfDay time = const TimeOfDay(hour: 9, minute: 0);
    int capacity = 1;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Tambah Slot'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () async {
                  final p = await showDatePicker(
                    context: ctx,
                    initialDate: date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 90)),
                  );
                  if (p != null) setDialog(() => date = p);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Tanggal'),
                  child: Text('${date.day}/${date.month}/${date.year}'),
                ),
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () async {
                  final p =
                      await showTimePicker(context: ctx, initialTime: time);
                  if (p != null) setDialog(() => time = p);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Jam'),
                  child: Text(time.format(ctx)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('Kapasitas'),
                  const Spacer(),
                  IconButton(
                    onPressed: capacity > 1
                        ? () => setDialog(() => capacity--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  Text('$capacity',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(
                    onPressed: () => setDialog(() => capacity++),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Simpan')),
          ],
        ),
      ),
    );

    if (saved != true) return;
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');

    try {
      await _service.addSlot(
        serviceId: widget.service.id,
        date: date,
        startTime: '$hh:$mm:00',
        maxCapacity: capacity,
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }

  Future<void> _delete(ServiceSlot s) async {
    if (s.bookedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Slot ini sudah ada yang booking, tidak bisa dihapus')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Slot'),
        content: Text('Hapus slot ${s.timeLabel} tanggal ${s.date.day}/${s.date.month}?'),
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
    if (ok != true) return;
    await _service.deleteSlot(s.id);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Slot — ${widget.service.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddDialog,
        icon: const Icon(Icons.add),
        label: const Text('Slot'),
      ),
      body: FutureBuilder<List<ServiceSlot>>(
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
                    const Icon(Icons.event_available,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
                    Text('Belum ada slot jadwal',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Buka slot waktu supaya pemilik kucing\nbisa memesan layanan ini',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final grouped = <String, List<ServiceSlot>>{};
          for (final s in list) {
            final key = '${s.date.year}-${s.date.month}-${s.date.day}';
            grouped.putIfAbsent(key, () => []).add(s);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
            children: grouped.entries.map((entry) {
              final d = entry.value.first.date;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 6),
                    child: Text(
                      '${d.day} ${_months[d.month - 1]} ${d.year}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                  ...entry.value.map((s) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          dense: true,
                          leading: Icon(
                            s.isFull
                                ? Icons.event_busy
                                : Icons.event_available,
                            color: s.isFull
                                ? AppColors.danger
                                : AppColors.success,
                            size: 20,
                          ),
                          title: Text(s.timeLabel,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(
                            s.isFull
                                ? 'Penuh (${s.bookedCount}/${s.maxCapacity})'
                                : 'Terisi ${s.bookedCount}/${s.maxCapacity}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, size: 20),
                            onPressed: () => _delete(s),
                          ),
                        ),
                      )),
                  const SizedBox(height: 6),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }
}