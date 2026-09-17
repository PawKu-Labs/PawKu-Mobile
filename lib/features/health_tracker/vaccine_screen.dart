import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

/// FR-10, FR-11: riwayat vaksin + jadwal berikutnya
class VaccineScreen extends StatefulWidget {
  final Cat cat;
  const VaccineScreen({super.key, required this.cat});

  @override
  State<VaccineScreen> createState() => _VaccineScreenState();
}

class _VaccineScreenState extends State<VaccineScreen> {
  final _service = HealthService();
  late Future<List<VaccineRecord>> _future;

  // Vaksin yang umum buat kucing, biar user gak perlu ngetik manual
  static const _commonVaccines = [
    'Tricat / F3 (Panleukopenia, Calici, Rhino)',
    'Tetracat / F4',
    'Rabies',
    'Feline Leukemia (FeLV)',
    'Obat Cacing',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getVaccines(widget.cat.id!);
    });
  }

  Future<void> _openAddSheet() async {
    String? vaccineName;
    final customController = TextEditingController();
    final notesController = TextEditingController();
    DateTime dateGiven = DateTime.now();
    DateTime? nextDue;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tambah Riwayat Vaksin',
                    style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: vaccineName,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Jenis Vaksin'),
                  items: [
                    ..._commonVaccines.map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(v, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const DropdownMenuItem(
                      value: '__lainnya__',
                      child: Text('Lainnya (isi sendiri)'),
                    ),
                  ],
                  onChanged: (v) => setSheet(() => vaccineName = v),
                ),
                if (vaccineName == '__lainnya__') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: customController,
                    decoration: const InputDecoration(
                        labelText: 'Nama vaksin lainnya'),
                  ),
                ],
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: dateGiven,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (p != null) setSheet(() => dateGiven = p);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                        labelText: 'Tanggal Pemberian'),
                    child: Text(
                        '${dateGiven.day}/${dateGiven.month}/${dateGiven.year}'),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: nextDue ??
                          dateGiven.add(const Duration(days: 365)),
                      firstDate: dateGiven,
                      lastDate: DateTime(2100),
                    );
                    if (p != null) setSheet(() => nextDue = p);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Jadwal Berikutnya (opsional)',
                    ),
                    child: Text(
                      nextDue == null
                          ? 'Pilih tanggal'
                          : '${nextDue!.day}/${nextDue!.month}/${nextDue!.year}',
                      style: TextStyle(
                        color: nextDue == null
                            ? AppColors.textSecondary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Catatan (opsional)'),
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
      ),
    );

    if (saved != true) return;

    final finalName = vaccineName == '__lainnya__'
        ? customController.text.trim()
        : vaccineName;
    if (finalName == null || finalName.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Jenis vaksin wajib diisi')),
        );
      }
      return;
    }

    try {
      await _service.addVaccine(VaccineRecord(
        catId: widget.cat.id!,
        vaccineName: finalName,
        dateGiven: dateGiven,
        nextDueDate: nextDue,
        notes: notesController.text.trim().isEmpty
            ? null
            : notesController.text.trim(),
      ));
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }

  Future<void> _delete(VaccineRecord v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Riwayat'),
        content: Text('Hapus catatan vaksin ${v.vaccineName}?'),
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
    await _service.deleteVaccine(v.id!);
    _load();
  }

  Widget _dueBadge(VaccineRecord v) {
    final days = v.daysUntilDue;
    if (days == null) return const SizedBox.shrink();

    late Color color;
    late String text;
    if (days < 0) {
      color = AppColors.danger;
      text = 'Telat ${-days} hari';
    } else if (days == 0) {
      color = AppColors.danger;
      text = 'Hari ini';
    } else if (days <= 30) {
      color = AppColors.warning;
      text = '$days hari lagi';
    } else {
      color = AppColors.success;
      text = '$days hari lagi';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Vaksin ${widget.cat.name}')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: FutureBuilder<List<VaccineRecord>>(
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
                    const Icon(Icons.vaccines_outlined,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
                    Text('Belum ada riwayat vaksin',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Catat vaksin yang sudah diberikan supaya\njadwal berikutnya bisa diingatkan',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final upcoming =
              list.where((v) => (v.daysUntilDue ?? -1) >= 0).toList()
                ..sort((a, b) =>
                    a.nextDueDate!.compareTo(b.nextDueDate!));

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (upcoming.isNotEmpty) ...[
                Card(
                  color: AppColors.primarySoft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.event_available,
                            color: AppColors.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Vaksin berikutnya',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium),
                              Text(
                                upcoming.first.vaccineName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        _dueBadge(upcoming.first),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
              Text('Riwayat Vaksin',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              ...list.map(
                (v) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.primarySoft,
                              child: Icon(Icons.vaccines_outlined,
                                  size: 18, color: AppColors.primary),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                v.vaccineName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () => _delete(v),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.calendar_today_outlined,
                                size: 14,
                                color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              'Diberikan ${v.dateGiven.day}/${v.dateGiven.month}/${v.dateGiven.year}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const Spacer(),
                            _dueBadge(v),
                          ],
                        ),
                        if (v.notes != null && v.notes!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(v.notes!,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}