import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _fmtDate(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

/// 4.20 -> "4.2", 4.25 -> "4.25", 4.0 -> "4"
String _kg(double v) {
  var s = v.toStringAsFixed(2);
  s = s.replaceFirst(RegExp(r'0+$'), '');
  s = s.replaceFirst(RegExp(r'\.$'), '');
  return s;
}

const _disclaimer =
    'Menampilkan indikasi status berat badan kucing berdasarkan data yang '
    'tersedia, seperti berat badan, usia, dan karakteristik kucing. Hasilnya '
    'merupakan informasi awal, bukan pengganti diagnosis dokter hewan.';

// ===================================================================
// Helper status & saran
// ===================================================================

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

IconData _statusIcon(ObesityStatus s) {
  switch (s) {
    case ObesityStatus.normal:
      return Icons.check_circle_rounded;
    case ObesityStatus.overweight:
      return Icons.warning_amber_rounded;
    case ObesityStatus.underweight:
      return Icons.info_rounded;
    case ObesityStatus.unknown:
      return Icons.help_outline_rounded;
  }
}

class _AdviceItem {
  final IconData icon;
  final String text;
  const _AdviceItem(this.icon, this.text);
}

List<_AdviceItem> _adviceFor(ObesityStatus s) {
  switch (s) {
    case ObesityStatus.overweight:
      return const [
        _AdviceItem(Icons.restaurant_rounded,
            'Kurangi porsi makan secara bertahap, jangan langsung drastis. Pengurangan makan yang terlalu tiba-tiba bisa membuat kucing sakit.'),
        _AdviceItem(Icons.no_food_rounded,
            'Batasi camilan dan makanan manusia. Pilih pakan diet atau rendah kalori.'),
        _AdviceItem(Icons.sports_esports_rounded,
            'Ajak bermain 10-15 menit, 2 kali sehari (bola, pancingan bulu, laser) supaya lebih aktif bergerak.'),
        _AdviceItem(Icons.scale_rounded,
            'Timbang rutin, misalnya tiap 2 minggu, lalu catat di sini untuk memantau tren.'),
        _AdviceItem(Icons.local_hospital_rounded,
            'Konsultasikan program diet dengan dokter hewan, terutama kalau berat tidak turun.'),
      ];
    case ObesityStatus.underweight:
      return const [
        _AdviceItem(Icons.restaurant_rounded,
            'Beri makan porsi kecil tapi lebih sering, dengan pakan berkalori dan bernutrisi tinggi.'),
        _AdviceItem(Icons.water_drop_rounded,
            'Pastikan air bersih selalu tersedia dan perhatikan nafsu makannya.'),
        _AdviceItem(Icons.medical_services_rounded,
            'Waspadai cacingan atau masalah gigi dan pencernaan yang bisa membuat kucing sulit makan.'),
        _AdviceItem(Icons.scale_rounded,
            'Timbang tiap minggu untuk memantau kenaikan berat badan.'),
        _AdviceItem(Icons.local_hospital_rounded,
            'Segera periksa ke dokter hewan kalau berat terus turun atau kucing tampak lesu.'),
      ];
    case ObesityStatus.normal:
      return const [
        _AdviceItem(Icons.restaurant_rounded,
            'Pertahankan porsi makan dan jenis pakan yang sekarang.'),
        _AdviceItem(Icons.sports_esports_rounded,
            'Tetap ajak bermain setiap hari supaya kucing aktif.'),
        _AdviceItem(Icons.scale_rounded,
            'Timbang rutin sebulan sekali untuk menjaga berat tetap stabil.'),
        _AdviceItem(Icons.local_hospital_rounded,
            'Tetap lakukan pemeriksaan dan vaksin sesuai jadwal ke dokter hewan.'),
      ];
    case ObesityStatus.unknown:
      return const [
        _AdviceItem(Icons.edit_note_rounded,
            'Lengkapi data umur dan berat badan kucing di profil supaya status bisa dihitung.'),
        _AdviceItem(Icons.scale_rounded,
            'Catat berat badan terbaru dengan tombol di bawah.'),
      ];
  }
}

/// FR-07, FR-08, FR-09: input berat, grafik tren, status obesitas
class WeightScreen extends StatefulWidget {
  final Cat cat;
  const WeightScreen({super.key, required this.cat});

  @override
  State<WeightScreen> createState() => _WeightScreenState();
}

class _WeightScreenState extends State<WeightScreen> {
  final _service = HealthService();
  late Future<_WeightData> _future;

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

  Future<_WeightData> _fetch() async {
    final logs = await _service.getWeightLogs(widget.cat.id!);
    final obesity = await _service.calculateObesity(widget.cat);
    return _WeightData(logs: logs, obesity: obesity);
  }

  // ---------------------------------------------------------------
  // Tambah & hapus
  // ---------------------------------------------------------------
  Future<void> _openAddSheet() async {
    final controller = TextEditingController();
    DateTime selectedDate = DateTime.now();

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
                        color: AppColors.weightAccentSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.monitor_weight_rounded,
                          color: AppColors.weightAccent, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Catat Berat Badan',
                              style: Theme.of(ctx).textTheme.headlineSmall),
                          Text('Untuk ${widget.cat.name}',
                              style: Theme.of(ctx).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800),
                  decoration: InputDecoration(
                    hintText: '0.0',
                    suffixText: 'kg',
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 16),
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
                      borderSide: const BorderSide(
                          color: AppColors.weightAccent, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _FieldTile(
                  icon: Icons.calendar_today_rounded,
                  label: 'Tanggal',
                  value: _fmtDate(selectedDate),
                  color: AppColors.weightAccent,
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setSheet(() => selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 22),
                _SheetButtons(
                  color: AppColors.weightAccent,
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
    final weight = double.tryParse(controller.text.replaceAll(',', '.'));
    if (weight == null || weight <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berat tidak valid')),
        );
      }
      return;
    }

    try {
      await _service.addWeightLog(WeightLog(
        catId: widget.cat.id!,
        weightKg: weight,
        recordedAt: selectedDate,
      ));

      // Ambil data terbaru, perbarui layar, lalu tampilkan hasil status.
      final data = await _fetch();
      if (!mounted) return;
      setState(() {
        _future = Future.value(data);
      });
      await _showResultSheet(data.obesity);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    }
  }

  Future<void> _delete(WeightLog log) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Catatan'),
        content: Text('Hapus catatan ${_kg(log.weightKg)} kg?'),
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
    await _service.deleteWeightLog(log.id!);
    _load();
  }

  // ---------------------------------------------------------------
  // Hasil status setelah input berat
  // ---------------------------------------------------------------
  Future<void> _showResultSheet(ObesityResult ob) {
    final color = _statusColor(ob.status);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(ctx).padding.bottom + 20,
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
            const SizedBox(height: 22),
            Center(
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(_statusIcon(ob.status), color: color, size: 38),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Hasil Cek Status Obesitas',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.cat.name}: ${ob.label}',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            if (ob.currentWeight != null) ...[
              const SizedBox(height: 4),
              Text(
                'Berat ${ob.currentWeight} kg'
                '${ob.minIdeal != null ? '  •  Ideal ${ob.minIdeal} - ${ob.maxIdeal} kg' : ''}',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 14),
            Text(
              ob.message,
              textAlign: TextAlign.center,
              style:
                  Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 20),
            Text('Saran',
                style: Theme.of(ctx)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontSize: 16)),
            const SizedBox(height: 10),
            _AdviceList(status: ob.status),
            const SizedBox(height: 8),
            const _DisclaimerNote(),
            const SizedBox(height: 18),
            SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.weightAccent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text('Mengerti',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  Widget _card({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
      ),
      child: child,
    );
  }

  /// Kartu status utama: label besar berwarna, berat saat ini,
  /// posisi berat pada rentang ideal, dan kesimpulan singkat.
  Widget _buildStatusCard(ObesityResult ob) {
    final color = _statusColor(ob.status);
    final hasRange = ob.currentWeight != null &&
        ob.minIdeal != null &&
        ob.maxIdeal != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(_statusIcon(ob.status), color: color, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status berat badan',
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(
                      ob.label,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Berat saat ini',
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 2),
                  Text(
                    ob.currentWeight != null ? '${ob.currentWeight} kg' : '-',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (hasRange) ...[
            const SizedBox(height: 18),
            _RangeMeter(
              current: ob.currentWeight!.toDouble(),
              minIdeal: ob.minIdeal!.toDouble(),
              maxIdeal: ob.maxIdeal!.toDouble(),
              markerColor: color,
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(
                'Rentang ideal: ${ob.minIdeal} - ${ob.maxIdeal} kg',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.weightAccent,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            ob.message,
            style:
                Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }

  Widget _buildAdviceCard(ObesityResult ob) {
    return _card(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.weightAccentSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lightbulb_rounded,
                    color: AppColors.weightAccent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Saran untuk ${widget.cat.name}',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _AdviceList(status: ob.status),
          const SizedBox(height: 6),
          const _DisclaimerNote(),
        ],
      ),
    );
  }

  Widget _buildLogTile(List<WeightLog> logs, int i) {
    final log = logs[i];
    final diff = i > 0 ? log.weightKg - logs[i - 1].weightKg : null;

    Widget? diffChip;
    if (diff != null) {
      final same = diff.abs() < 0.005;
      final text = same
          ? 'Tetap'
          : '${diff > 0 ? '+' : '-'}${_kg(diff.abs())} kg';
      diffChip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!same)
              Icon(
                diff > 0
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 12,
                color: AppColors.textSecondary,
              ),
            if (!same) const SizedBox(width: 2),
            Text(
              text,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: AppColors.weightAccentSoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.monitor_weight_rounded,
                color: AppColors.weightAccent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_kg(log.weightKg)} kg',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(_fmtDate(log.recordedAt),
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          if (diffChip != null) diffChip,
          IconButton(
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            color: AppColors.textSecondary,
            onPressed: () => _delete(log),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text('Berat ${widget.cat.name}')),
      bottomNavigationBar: _BottomActionBar(
        label: 'Catat Berat Badan',
        icon: Icons.add_rounded,
        color: AppColors.weightAccent,
        onPressed: _openAddSheet,
      ),
      body: FutureBuilder<_WeightData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final data = snapshot.data!;
          final logs = [...data.logs]
            ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
          final ob = data.obesity;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              // --- Cek Status Obesitas (FR-07) ---
              Text('Cek Status Obesitas',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              _buildStatusCard(ob),
              const SizedBox(height: 14),
              _buildAdviceCard(ob),
              const SizedBox(height: 26),

              // --- Grafik tren (FR-09) ---
              Text('Tren Berat Badan',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Ketuk atau geser grafik untuk melihat angkanya',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              _card(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                child: logs.isEmpty
                    ? SizedBox(
                        height: 150,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.show_chart_rounded,
                                  size: 40, color: AppColors.dotInactive),
                              const SizedBox(height: 10),
                              Text('Belum ada catatan berat',
                                  style:
                                      Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
                        ),
                      )
                    : _WeightChart(
                        logs: logs,
                        minIdeal: ob.minIdeal,
                        maxIdeal: ob.maxIdeal,
                      ),
              ),
              const SizedBox(height: 26),

              // --- Riwayat ---
              Row(
                children: [
                  Expanded(
                    child: Text('Riwayat',
                        style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  if (logs.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.weightAccentSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${logs.length} catatan',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.weightAccent,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (logs.isEmpty)
                _card(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text('Belum ada catatan',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                )
              else
                for (var i = logs.length - 1; i >= 0; i--)
                  _buildLogTile(logs, i),
            ],
          );
        },
      ),
    );
  }
}

class _WeightData {
  final List<WeightLog> logs;
  final ObesityResult obesity;
  _WeightData({required this.logs, required this.obesity});
}

// ===================================================================
// Komponen status & saran
// ===================================================================

/// Daftar saran sesuai status (kurus / normal / gemuk).
class _AdviceList extends StatelessWidget {
  final ObesityStatus status;
  const _AdviceList({required this.status});

  @override
  Widget build(BuildContext context) {
    final items = _adviceFor(status);
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.weightAccentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(item.icon,
                      size: 17, color: AppColors.weightAccent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      item.text,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(
                              height: 1.4, color: AppColors.textPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DisclaimerNote extends StatelessWidget {
  const _DisclaimerNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 16, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _disclaimer,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bar posisi berat badan: zona kurus (kuning), ideal (hijau), gemuk
/// (merah). Penanda bulat menunjukkan berat saat ini.
class _RangeMeter extends StatelessWidget {
  final double current;
  final double minIdeal;
  final double maxIdeal;
  final Color markerColor;

  const _RangeMeter({
    required this.current,
    required this.minIdeal,
    required this.maxIdeal,
    required this.markerColor,
  });

  @override
  Widget build(BuildContext context) {
    final span = maxIdeal - minIdeal;
    final pad = span <= 0 ? 1.0 : span * 0.8;
    final lo = minIdeal - pad;
    final hi = maxIdeal + pad;

    double frac(double v) =>
        ((v - lo) / (hi - lo)).clamp(0.0, 1.0).toDouble();

    final idealStart = frac(minIdeal);
    final idealEnd = frac(maxIdeal);
    final pos = frac(current);

    const barH = 10.0;
    const markerR = 9.0;

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            return SizedBox(
              height: markerR * 2,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    top: markerR - barH / 2,
                    width: w * idealStart,
                    height: barH,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.55),
                        borderRadius: const BorderRadius.horizontal(
                            left: Radius.circular(8)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * idealStart,
                    top: markerR - barH / 2,
                    width: w * (idealEnd - idealStart),
                    height: barH,
                    child: Container(color: AppColors.success),
                  ),
                  Positioned(
                    left: w * idealEnd,
                    top: markerR - barH / 2,
                    width: w * (1 - idealEnd),
                    height: barH,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.55),
                        borderRadius: const BorderRadius.horizontal(
                            right: Radius.circular(8)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: w * pos - markerR,
                    top: 0,
                    child: Container(
                      width: markerR * 2,
                      height: markerR * 2,
                      decoration: BoxDecoration(
                        color: markerColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 6),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Kurus',
                style: TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
            Text('Ideal',
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary)),
            Text('Gemuk',
                style: TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
      ],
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

/// Kotak pilihan (tanggal dll.) yang bisa diketuk.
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
                      fontWeight: FontWeight.w700, fontSize: 14.5)),
            ],
          ),
        ),
      ),
    );
  }
}

// ===================================================================
// Grafik interaktif
// ===================================================================

/// Grafik garis berat badan. Ketuk atau geser di grafik untuk
/// memunculkan angka berat dan tanggal pada titik terdekat.
class _WeightChart extends StatefulWidget {
  final List<WeightLog> logs;
  final double? minIdeal;
  final double? maxIdeal;

  const _WeightChart({
    required this.logs,
    this.minIdeal,
    this.maxIdeal,
  });

  @override
  State<_WeightChart> createState() => _WeightChartState();
}

class _WeightChartState extends State<_WeightChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant _WeightChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selected != null && _selected! >= widget.logs.length) {
      _selected = null;
    }
  }

  void _select(double dx, double width) {
    final i = _WeightChartPainter.indexAt(dx, width, widget.logs.length);
    if (i != _selected) setState(() => _selected = i);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _select(d.localPosition.dx, width),
          onHorizontalDragStart: (d) => _select(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _select(d.localPosition.dx, width),
          child: SizedBox(
            height: 230,
            width: double.infinity,
            child: CustomPaint(
              painter: _WeightChartPainter(
                logs: widget.logs,
                minIdeal: widget.minIdeal,
                maxIdeal: widget.maxIdeal,
                selected: _selected,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  final List<WeightLog> logs;
  final double? minIdeal;
  final double? maxIdeal;
  final int? selected;

  _WeightChartPainter({
    required this.logs,
    this.minIdeal,
    this.maxIdeal,
    this.selected,
  });

  static const leftPad = 38.0;
  static const rightPad = 14.0;
  static const topPad = 16.0;
  static const bottomPad = 28.0;

  /// Indeks titik terdekat dari posisi sentuh horizontal.
  static int indexAt(double dx, double width, int n) {
    if (n <= 1) return 0;
    final chartW = width - leftPad - rightPad;
    final double t = ((dx - leftPad) / chartW).clamp(0.0, 1.0).toDouble();
    return (t * (n - 1)).round();
  }

  static TextPainter _text(String s, double size, Color c,
      {FontWeight? weight}) {
    return TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, color: c, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = logs.length;
    if (n == 0) return;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    final bottomY = topPad + chartH;

    final weights = logs.map((e) => e.weightKg).toList();
    double minY = weights.reduce((a, b) => a < b ? a : b);
    double maxY = weights.reduce((a, b) => a > b ? a : b);
    if (minIdeal != null && minIdeal! < minY) minY = minIdeal!;
    if (maxIdeal != null && maxIdeal! > maxY) maxY = maxIdeal!;
    final range = (maxY - minY).abs() < 0.1 ? 1.0 : (maxY - minY);
    minY -= range * 0.2;
    maxY += range * 0.2;

    double yPos(double v) =>
        topPad + chartH - ((v - minY) / (maxY - minY)) * chartH;
    double xPos(int i) =>
        n == 1 ? leftPad + chartW / 2 : leftPad + (i / (n - 1)) * chartW;

    // Area rentang ideal
    if (minIdeal != null && maxIdeal != null) {
      final top = yPos(maxIdeal!);
      final bottom = yPos(minIdeal!);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(leftPad, top, leftPad + chartW, bottom),
          const Radius.circular(6),
        ),
        Paint()..color = AppColors.weightAccent.withValues(alpha: 0.10),
      );
      final label = _text('ideal', 9, AppColors.weightAccent);
      label.paint(canvas, Offset(leftPad + 6, top + 3));
    }

    // Garis bantu horizontal + label sumbu Y
    final gridPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final v = minY + (maxY - minY) * (i / 3);
      final y = yPos(v);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);
      final tp = _text(v.toStringAsFixed(1), 9.5, AppColors.textSecondary);
      tp.paint(canvas, Offset(leftPad - 6 - tp.width, y - tp.height / 2));
    }

    // Garis tren + area gradien
    if (n >= 2) {
      final line = Path();
      for (int i = 0; i < n; i++) {
        final p = Offset(xPos(i), yPos(logs[i].weightKg));
        if (i == 0) {
          line.moveTo(p.dx, p.dy);
        } else {
          line.lineTo(p.dx, p.dy);
        }
      }

      final area = Path.from(line)
        ..lineTo(xPos(n - 1), bottomY)
        ..lineTo(xPos(0), bottomY)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.weightAccent.withValues(alpha: 0.22),
              AppColors.weightAccent.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH)),
      );

      canvas.drawPath(
        line,
        Paint()
          ..color = AppColors.weightAccent
          ..strokeWidth = 2.8
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final sel = (selected != null && selected! < n) ? selected : null;

    // Garis penunjuk titik terpilih
    if (sel != null) {
      final p = Offset(xPos(sel), yPos(logs[sel].weightKg));
      canvas.drawLine(
        Offset(p.dx, p.dy),
        Offset(p.dx, bottomY),
        Paint()
          ..color = AppColors.weightAccent.withValues(alpha: 0.35)
          ..strokeWidth = 1.5,
      );
    }

    // Titik data
    for (int i = 0; i < n; i++) {
      if (i == sel) continue;
      final p = Offset(xPos(i), yPos(logs[i].weightKg));
      canvas.drawCircle(p, 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        4.5,
        Paint()
          ..color = AppColors.weightAccent
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke,
      );
    }

    // Label tanggal sumbu X (maksimal 4)
    final count = n < 4 ? n : 4;
    final indices = <int>{
      for (var k = 0; k < count; k++)
        count == 1 ? 0 : ((k * (n - 1)) / (count - 1)).round(),
    };
    for (final i in indices) {
      final d = logs[i].recordedAt;
      final tp = _text('${d.day}/${d.month}', 9.5, AppColors.textSecondary);
      double x = xPos(i) - tp.width / 2;
      if (x < 0) x = 0;
      if (x + tp.width > size.width) x = size.width - tp.width;
      tp.paint(canvas, Offset(x, bottomY + 9));
    }

    // Titik terpilih + tooltip angka
    if (sel != null) {
      final log = logs[sel];
      final p = Offset(xPos(sel), yPos(log.weightKg));

      canvas.drawCircle(
          p, 11, Paint()..color = AppColors.weightAccent.withValues(alpha: 0.18));
      canvas.drawCircle(p, 7, Paint()..color = Colors.white);
      canvas.drawCircle(p, 5, Paint()..color = AppColors.weightAccent);

      final t1 = _text('${_kg(log.weightKg)} kg', 13, Colors.white,
          weight: FontWeight.w800);
      final t2 = _text(_fmtDate(log.recordedAt), 10, Colors.white70);
      final w = (t1.width > t2.width ? t1.width : t2.width) + 24;
      final h = t1.height + t2.height + 14;

      double left = p.dx - w / 2;
      if (left < 0) left = 0;
      if (left + w > size.width) left = size.width - w;

      final above = p.dy - h - 18 >= 0;
      final top = above ? p.dy - h - 18 : p.dy + 18;

      final bubblePaint = Paint()..color = AppColors.textPrimary;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, w, h),
          const Radius.circular(10),
        ),
        bubblePaint,
      );

      final cx = p.dx.clamp(left + 12, left + w - 12).toDouble();
      final caret = Path();
      if (above) {
        caret.moveTo(cx - 6, top + h);
        caret.lineTo(cx + 6, top + h);
        caret.lineTo(cx, top + h + 6);
      } else {
        caret.moveTo(cx - 6, top);
        caret.lineTo(cx + 6, top);
        caret.lineTo(cx, top - 6);
      }
      caret.close();
      canvas.drawPath(caret, bubblePaint);

      t1.paint(canvas, Offset(left + (w - t1.width) / 2, top + 6));
      t2.paint(
          canvas, Offset(left + (w - t2.width) / 2, top + 6 + t1.height + 2));
    }
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter old) =>
      old.logs != logs ||
      old.selected != selected ||
      old.minIdeal != minIdeal ||
      old.maxIdeal != maxIdeal;
}