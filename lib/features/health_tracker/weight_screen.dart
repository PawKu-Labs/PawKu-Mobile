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
String _fmtShort(DateTime d) => '${d.day} ${_bulan[d.month - 1]}';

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
// Warna & ikon per status
// ===================================================================

/// Warna utama status: hijau (normal), merah (gemuk), kuning (kurus).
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

/// Latar lembut untuk kotak ikon dan chip.
Color _statusSoft(ObesityStatus s) {
  switch (s) {
    case ObesityStatus.normal:
      return AppColors.successSoft;
    case ObesityStatus.overweight:
      return AppColors.dangerSoft;
    case ObesityStatus.underweight:
      return AppColors.warningSoft;
    case ObesityStatus.unknown:
      return AppColors.divider;
  }
}

/// Gradasi kartu utama sesuai status.
LinearGradient _statusGradient(ObesityStatus s) {
  late final List<Color> colors;
  switch (s) {
    case ObesityStatus.normal:
      colors = const [Color(0xFF57C785), Color(0xFF2E9E6B)];
      break;
    case ObesityStatus.overweight:
      colors = const [Color(0xFFEE7B77), Color(0xFFD9534F)];
      break;
    case ObesityStatus.underweight:
      colors = const [Color(0xFFF2B65C), Color(0xFFD98A1F)];
      break;
    case ObesityStatus.unknown:
      colors = const [Color(0xFFB59A8C), Color(0xFF8C6B5D)];
      break;
  }
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: colors,
  );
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.weightAccentSoft,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(Icons.monitor_weight_rounded,
                          color: AppColors.weightAccent, size: 23),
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
                const SizedBox(height: 22),
                TextField(
                  controller: controller,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                  decoration: InputDecoration(
                    hintText: '0.0',
                    hintStyle: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                          fontSize: 32,
                          fontWeight: FontWeight.w800,
                          color: AppColors.dotInactive,
                        ),
                    suffixText: 'kg',
                    suffixStyle: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(
                          color: AppColors.weightAccent, width: 1.8),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  gradient: _statusGradient(ob.status),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Icon(_statusIcon(ob.status),
                    color: Colors.white, size: 40),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Hasil Cek Status Obesitas',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.cat.name}: ${ob.label}',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
            ),
            if (ob.currentWeight != null) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(
                    icon: Icons.monitor_weight_rounded,
                    text: 'Berat ${ob.currentWeight} kg',
                    color: color,
                    background: _statusSoft(ob.status),
                  ),
                  if (ob.minIdeal != null)
                    _Pill(
                      icon: Icons.flag_rounded,
                      text: 'Ideal ${ob.minIdeal} - ${ob.maxIdeal} kg',
                      color: AppColors.success,
                      background: AppColors.successSoft,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              ob.message,
              textAlign: TextAlign.center,
              style:
                  Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            const SizedBox(height: 22),
            Text('Saran',
                style: Theme.of(ctx)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontSize: 16)),
            const SizedBox(height: 12),
            _AdviceList(status: ob.status),
            const SizedBox(height: 8),
            const _DisclaimerNote(),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: color,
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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, {String? subtitle, Widget? trailing}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.weightAccent,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null)
                Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  /// Kartu utama berwarna sesuai status: berat saat ini, label status,
  /// dan kesimpulan singkat.
  Widget _buildHero(ObesityResult ob) {
    final color = _statusColor(ob.status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: _statusGradient(ob.status),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.32),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Hiasan lingkaran lembut
          Positioned(
            right: -30,
            top: -34,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.13),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.95),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_statusIcon(ob.status), size: 16, color: color),
                        const SizedBox(width: 6),
                        Text(
                          ob.label,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: color,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.pets_rounded,
                      size: 20, color: Colors.white.withValues(alpha: 0.8)),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Berat ${widget.cat.name} saat ini',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    ob.currentWeight != null ? '${ob.currentWeight}' : '-',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.05,
                        ),
                  ),
                  if (ob.currentWeight != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 7),
                      child: Text(
                        'kg',
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontSize: 17,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  ob.message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Colors.white,
                        height: 1.45,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Posisi berat pada rentang ideal + selisih terhadap batas terdekat.
  Widget _buildRangeCard(ObesityResult ob) {
    final hasRange = ob.currentWeight != null &&
        ob.minIdeal != null &&
        ob.maxIdeal != null;
    if (!hasRange) return const SizedBox.shrink();

    final cur = ob.currentWeight!.toDouble();
    final lo = ob.minIdeal!.toDouble();
    final hi = ob.maxIdeal!.toDouble();
    final color = _statusColor(ob.status);

    String gap;
    if (cur > hi) {
      gap = '${_kg(cur - hi)} kg di atas rentang ideal';
    } else if (cur < lo) {
      gap = '${_kg(lo - cur)} kg di bawah rentang ideal';
    } else {
      gap = 'Berat ada di dalam rentang ideal';
    }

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
                decoration: BoxDecoration(
                  color: AppColors.weightAccentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.straighten_rounded,
                    color: AppColors.weightAccent, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Posisi di rentang ideal',
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(fontSize: 16)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _RangeMeter(
            current: cur,
            minIdeal: lo,
            maxIdeal: hi,
            markerColor: color,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Batas bawah',
                  value: '${_kg(lo)} kg',
                  color: AppColors.warning,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniStat(
                  label: 'Batas atas',
                  value: '${_kg(hi)} kg',
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _statusSoft(ob.status),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(_statusIcon(ob.status), size: 17, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    gap,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tiga ringkasan cepat: jumlah catatan, tanggal terakhir, perubahan.
  Widget _buildQuickStats(List<WeightLog> logs) {
    if (logs.isEmpty) return const SizedBox.shrink();

    final last = logs.last;
    final diff = logs.length > 1 ? last.weightKg - logs[logs.length - 2].weightKg : null;

    String diffText;
    Color diffColor;
    IconData diffIcon;
    if (diff == null) {
      diffText = '-';
      diffColor = AppColors.textSecondary;
      diffIcon = Icons.remove_rounded;
    } else if (diff.abs() < 0.005) {
      diffText = 'Tetap';
      diffColor = AppColors.textSecondary;
      diffIcon = Icons.remove_rounded;
    } else if (diff > 0) {
      diffText = '+${_kg(diff)} kg';
      diffColor = AppColors.warning;
      diffIcon = Icons.trending_up_rounded;
    } else {
      diffText = '-${_kg(diff.abs())} kg';
      diffColor = AppColors.info;
      diffIcon = Icons.trending_down_rounded;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickStat(
              icon: Icons.event_note_rounded,
              value: '${logs.length}',
              label: 'Catatan',
              color: AppColors.weightAccent,
              soft: AppColors.weightAccentSoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _QuickStat(
              icon: Icons.calendar_today_rounded,
              value: _fmtShort(last.recordedAt),
              label: 'Terakhir',
              color: AppColors.booking,
              soft: AppColors.bookingSoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _QuickStat(
              icon: diffIcon,
              value: diffText,
              label: 'Perubahan',
              color: diffColor,
              soft: diffColor.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdviceCard(ObesityResult ob) {
    final color = _statusColor(ob.status);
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
                decoration: BoxDecoration(
                  color: _statusSoft(ob.status),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(Icons.lightbulb_rounded, color: color, size: 20),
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
          const SizedBox(height: 16),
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
      final Color c = same
          ? AppColors.textSecondary
          : (diff > 0 ? AppColors.warning : AppColors.info);
      final text = same
          ? 'Tetap'
          : '${diff > 0 ? '+' : '-'}${_kg(diff.abs())} kg';
      diffChip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.12),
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
                color: c,
              ),
            if (!same) const SizedBox(width: 2),
            Text(
              text,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: c,
              ),
            ),
          ],
        ),
      );
    }

    final isLatest = i == logs.length - 1;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isLatest
              ? AppColors.weightAccent.withValues(alpha: 0.45)
              : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.weightAccentSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.monitor_weight_rounded,
                color: AppColors.weightAccent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${_kg(log.weightKg)} kg',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            )),
                    if (isLatest) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.weightAccent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('Terbaru',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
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
            return const Center(
                child: PawLoader(size: 26, color: AppColors.weightAccent));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final data = snapshot.data!;
          final logs = [...data.logs]
            ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
          final ob = data.obesity;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              // --- Kartu utama status ---
              _buildHero(ob),
              const SizedBox(height: 14),
              _buildQuickStats(logs),
              if (logs.isNotEmpty) const SizedBox(height: 14),
              _buildRangeCard(ob),
              const SizedBox(height: 14),
              _buildAdviceCard(ob),
              const SizedBox(height: 28),

              // --- Grafik tren (FR-09) ---
              _sectionTitle(
                'Tren Berat Badan',
                subtitle: 'Ketuk atau geser grafik untuk melihat angkanya',
              ),
              const SizedBox(height: 14),
              _card(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                child: logs.isEmpty
                    ? SizedBox(
                        height: 150,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 60,
                                height: 60,
                                decoration: const BoxDecoration(
                                  color: AppColors.weightAccentSoft,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.show_chart_rounded,
                                    size: 28, color: AppColors.weightAccent),
                              ),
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
              const SizedBox(height: 28),

              // --- Riwayat ---
              _sectionTitle(
                'Riwayat',
                trailing: logs.isEmpty
                    ? null
                    : Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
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
              ),
              const SizedBox(height: 14),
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

/// Chip kecil berikon (dipakai di sheet hasil).
class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final Color background;
  const _Pill({
    required this.icon,
    required this.text,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}

/// Kotak kecil nilai + label (batas bawah / batas atas).
class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 11)),
                const SizedBox(height: 1),
                Text(value,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu ringkasan cepat (ikon, nilai, label).
class _QuickStat extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final Color soft;
  const _QuickStat({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.soft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: color == AppColors.textSecondary
                        ? AppColors.textPrimary
                        : color,
                  ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontSize: 11)),
        ],
      ),
    );
  }
}

/// Daftar saran sesuai status (kurus / normal / gemuk), warnanya
/// mengikuti status.
class _AdviceList extends StatelessWidget {
  final ObesityStatus status;
  const _AdviceList({required this.status});

  @override
  Widget build(BuildContext context) {
    final items = _adviceFor(status);
    final color = _statusColor(status);
    final soft = _statusSoft(status);
    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: soft,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(item.icon, size: 18, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      item.text,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                            color: AppColors.textPrimary,
                          ),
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
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontSize: 11.5,
                    height: 1.4,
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

    const barH = 12.0;
    const markerR = 10.0;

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
                        color: AppColors.warning.withValues(alpha: 0.6),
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
                        color: AppColors.danger.withValues(alpha: 0.6),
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
                            color: Colors.black.withValues(alpha: 0.2),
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
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Kurus',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontSize: 11)),
            Text('Ideal',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.success,
                    )),
            Text('Gemuk',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontSize: 11)),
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
            height: 54,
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
                  borderRadius: BorderRadius.circular(18),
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
            height: 52,
            child: OutlinedButton(
              onPressed: onCancel,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                side: const BorderSide(color: AppColors.divider),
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
            height: 52,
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
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.divider),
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
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      )),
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
    final hasIdeal = widget.minIdeal != null && widget.maxIdeal != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              const _LegendDot(
                  color: AppColors.weightAccent, label: 'Berat badan'),
              if (hasIdeal)
                _LegendDot(
                  color: AppColors.weightAccent.withValues(alpha: 0.25),
                  label: 'Rentang ideal',
                ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _select(d.localPosition.dx, width),
              onHorizontalDragStart: (d) => _select(d.localPosition.dx, width),
              onHorizontalDragUpdate: (d) =>
                  _select(d.localPosition.dx, width),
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
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(fontSize: 11.5)),
      ],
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
          const Radius.circular(8),
        ),
        Paint()..color = AppColors.weightAccent.withValues(alpha: 0.12),
      );
      final label = _text('ideal', 9, AppColors.weightAccent,
          weight: FontWeight.w700);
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
              AppColors.weightAccent.withValues(alpha: 0.26),
              AppColors.weightAccent.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, topPad, size.width, chartH)),
      );

      canvas.drawPath(
        line,
        Paint()
          ..color = AppColors.weightAccent
          ..strokeWidth = 3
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
      canvas.drawCircle(p, 4.8, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        4.8,
        Paint()
          ..color = AppColors.weightAccent
          ..strokeWidth = 2.6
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
          p, 12, Paint()..color = AppColors.weightAccent.withValues(alpha: 0.18));
      canvas.drawCircle(p, 7.5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 5.5, Paint()..color = AppColors.weightAccent);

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
          const Radius.circular(12),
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