import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _fmtDate(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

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

  // ---------------------------------------------------------------
  // Tambah & hapus
  // ---------------------------------------------------------------
  Future<void> _openAddSheet() async {
    String? vaccineName;
    final customController = TextEditingController();
    final notesController = TextEditingController();
    DateTime dateGiven = DateTime.now();
    DateTime? nextDue;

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
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: AppColors.vaccineSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.vaccines_rounded,
                          color: AppColors.vaccine, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tambah Riwayat Vaksin',
                              style: Theme.of(ctx).textTheme.headlineSmall),
                          Text('Untuk ${widget.cat.name}',
                              style: Theme.of(ctx).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: vaccineName,
                  isExpanded: true,
                  decoration: _fieldDecoration('Jenis Vaksin'),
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
                    decoration: _fieldDecoration('Nama vaksin lainnya'),
                  ),
                ],
                const SizedBox(height: 12),
                _FieldTile(
                  icon: Icons.calendar_today_rounded,
                  label: 'Tanggal diberikan',
                  value: _fmtDate(dateGiven),
                  color: AppColors.vaccine,
                  onTap: () async {
                    final p = await showDatePicker(
                      context: ctx,
                      initialDate: dateGiven,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (p != null) {
                      setSheet(() {
                        dateGiven = p;
                        if (nextDue != null && nextDue!.isBefore(p)) {
                          nextDue = null;
                        }
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                _FieldTile(
                  icon: Icons.event_repeat_rounded,
                  label: 'Jadwal berikutnya',
                  value: nextDue == null ? 'Opsional' : _fmtDate(nextDue!),
                  muted: nextDue == null,
                  color: AppColors.vaccine,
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
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: _fieldDecoration('Catatan (opsional)'),
                ),
                const SizedBox(height: 22),
                _SheetButtons(
                  color: AppColors.vaccine,
                  saveLabel: 'Simpan',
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

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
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
            color: color, fontSize: 11.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _buildUpcomingCard(VaccineRecord v) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.vaccineSoft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.event_available_rounded,
                color: AppColors.vaccine, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Vaksin berikutnya',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 2),
                Text(
                  v.vaccineName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15),
                ),
                if (v.nextDueDate != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    _fmtDate(v.nextDueDate!),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.vaccine,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          _dueBadge(v),
        ],
      ),
    );
  }

  Widget _buildRecordCard(VaccineRecord v) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: AppColors.vaccineSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.vaccines_rounded,
                    size: 20, color: AppColors.vaccine),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        v.vaccineName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 14.5),
                      ),
                      const SizedBox(height: 4),
                      _InfoLine(
                        icon: Icons.check_circle_outline_rounded,
                        text: 'Diberikan ${_fmtDate(v.dateGiven)}',
                      ),
                      if (v.nextDueDate != null) ...[
                        const SizedBox(height: 3),
                        _InfoLine(
                          icon: Icons.event_repeat_rounded,
                          text: 'Berikutnya ${_fmtDate(v.nextDueDate!)}',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.textSecondary,
                onPressed: () => _delete(v),
              ),
            ],
          ),
          if (v.nextDueDate != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(left: 54, right: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _dueBadge(v),
              ),
            ),
          ],
          if (v.notes != null && v.notes!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                v.notes!,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(height: 1.35),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Vaksin ${widget.cat.name}')),
      bottomNavigationBar: _BottomActionBar(
        label: 'Tambah Riwayat Vaksin',
        icon: Icons.add_rounded,
        color: AppColors.vaccine,
        onPressed: _openAddSheet,
      ),
      body: FutureBuilder<List<VaccineRecord>>(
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
                      decoration: const BoxDecoration(
                        color: AppColors.vaccineSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.vaccines_rounded,
                          size: 44, color: AppColors.vaccine),
                    ),
                    const SizedBox(height: 20),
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
                ..sort((a, b) => a.nextDueDate!.compareTo(b.nextDueDate!));

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              if (upcoming.isNotEmpty) ...[
                _buildUpcomingCard(upcoming.first),
                const SizedBox(height: 26),
              ],
              Row(
                children: [
                  Expanded(
                    child: Text('Riwayat Vaksin',
                        style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.vaccineSoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${list.length} catatan',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.vaccine,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...list.map(_buildRecordCard),
            ],
          );
        },
      ),
    );
  }
}

InputDecoration _fieldDecoration(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.vaccine, width: 1.6),
      ),
    );

// ===================================================================
// Komponen bersama
// ===================================================================

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 14, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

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

/// Kotak pilihan (tanggal dll.) yang bisa diketuk.
class _FieldTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool muted;
  final VoidCallback onTap;

  const _FieldTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
    this.muted = false,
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
              Expanded(
                child: Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: AppColors.textPrimary)),
              ),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: muted ? AppColors.textSecondary : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}