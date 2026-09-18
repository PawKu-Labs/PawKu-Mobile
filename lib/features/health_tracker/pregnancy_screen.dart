import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

/// FR-13: kalkulator kehamilan / perkiraan tanggal lahir (HPL)
class PregnancyScreen extends StatefulWidget {
  final Cat cat;
  const PregnancyScreen({super.key, required this.cat});

  @override
  State<PregnancyScreen> createState() => _PregnancyScreenState();
}

class _PregnancyScreenState extends State<PregnancyScreen> {
  final _service = HealthService();
  late Future<List<PregnancyRecord>> _future;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  String _fmt(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getPregnancies(widget.cat.id!);
    });
  }

  Future<void> _openAddSheet() async {
    DateTime matingDate = DateTime.now();
    final notesController = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final preview = PregnancyRecord(
            catId: widget.cat.id!,
            matingDate: matingDate,
          );
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 22,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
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
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: AppColors.pregnancySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.child_care_rounded,
                          color: AppColors.pregnancy, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Text('Catat Kehamilan',
                        style: Theme.of(ctx).textTheme.headlineSmall),
                  ],
                ),
                const SizedBox(height: 18),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: matingDate,
                      firstDate: DateTime.now()
                          .subtract(const Duration(days: 100)),
                      lastDate: DateTime.now(),
                    );
                    if (p != null) setSheet(() => matingDate = p);
                  },
                  child: InputDecorator(
                    decoration:
                        const InputDecoration(labelText: 'Tanggal Kawin'),
                    child: Text(_fmt(matingDate)),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.pregnancySoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      Text('Perkiraan Lahir (HPL)',
                          style: Theme.of(ctx).textTheme.bodyMedium),
                      const SizedBox(height: 4),
                      Text(
                        _fmt(preview.estimatedDueDate),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.pregnancy,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rentang: ${_fmt(preview.dueDateEarliest)} - ${_fmt(preview.dueDateLatest)}',
                        style: Theme.of(ctx).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'Catatan (opsional)'),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.pregnancy),
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Simpan'),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Batal'),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (saved != true) return;
    try {
      await _service.addPregnancy(PregnancyRecord(
        catId: widget.cat.id!,
        matingDate: matingDate,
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

  @override
  Widget build(BuildContext context) {
    final isFemale = widget.cat.gender == 'betina';

    return Scaffold(
      appBar: AppBar(title: Text('Kehamilan ${widget.cat.name}')),
      floatingActionButton: isFemale
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.pregnancy,
              onPressed: _openAddSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Catat'),
            )
          : null,
      body: !isFemale
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.info_outline,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
                    Text(
                      'Fitur ini hanya untuk kucing betina',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${widget.cat.name} terdaftar sebagai jantan. '
                      'Ubah jenis kelamin di profil kalau ini keliru.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : FutureBuilder<List<PregnancyRecord>>(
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
                            decoration: const BoxDecoration(
                              color: AppColors.pregnancySoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.child_care_rounded,
                                size: 44, color: AppColors.pregnancy),
                          ),
                          const SizedBox(height: 20),
                          Text('Belum ada catatan kehamilan',
                              style:
                                  Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Text(
                            'Masukkan tanggal kawin buat menghitung\nperkiraan tanggal lahir',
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
                    ...list.asMap().entries.map((entry) {
                      final p = entry.value;
                      final isActive =
                          p.daysRemaining >= -7 && p.daysPregnant >= 0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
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
                                      color: isActive
                                          ? AppColors.success
                                              .withValues(alpha: 0.12)
                                          : AppColors.dotInactive
                                              .withValues(alpha: 0.5),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      isActive ? 'Berjalan' : 'Selesai',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: isActive
                                            ? AppColors.success
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20),
                                    onPressed: () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text('Hapus Catatan'),
                                          content: const Text(
                                              'Hapus catatan kehamilan ini?'),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Batal')),
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx, true),
                                              child: const Text('Hapus',
                                                  style: TextStyle(
                                                      color: Colors.red)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok == true) {
                                        await _service.deletePregnancy(p.id!);
                                        _load();
                                      }
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text('Perkiraan Lahir',
                                  style:
                                      Theme.of(context).textTheme.bodyMedium),
                              Text(
                                _fmt(p.estimatedDueDate),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.pregnancy,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (isActive) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: LinearProgressIndicator(
                                    value: p.progress,
                                    minHeight: 8,
                                    backgroundColor: AppColors.dotInactive,
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                            AppColors.pregnancy),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Hari ke-${p.daysPregnant}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium),
                                    Text(
                                      p.daysRemaining >= 0
                                          ? '${p.daysRemaining} hari lagi'
                                          : 'Lewat ${-p.daysRemaining} hari',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                              ],
                              const Divider(),
                              const SizedBox(height: 8),
                              _InfoRow(
                                  label: 'Tanggal kawin',
                                  value: _fmt(p.matingDate)),
                              _InfoRow(
                                label: 'Rentang lahir',
                                value:
                                    '${_fmt(p.dueDateEarliest)} - ${_fmt(p.dueDateLatest)}',
                              ),
                              if (p.notes != null && p.notes!.isNotEmpty)
                                _InfoRow(label: 'Catatan', value: p.notes!),
                            ],
                          ),
                        ),
                      );
                    }),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.pregnancySoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline,
                              size: 18, color: AppColors.pregnancy),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Perkiraan pakai rata-rata masa kehamilan kucing '
                              '63 hari (normal 61-67 hari). Tetap konsultasi '
                              'ke dokter hewan ya.',
                              style:
                                  Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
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

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: Theme.of(context).textTheme.bodyMedium),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}