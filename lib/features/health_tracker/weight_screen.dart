import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';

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

  Future<void> _openAddDialog() async {
    final controller = TextEditingController();
    DateTime selectedDate = DateTime.now();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.weightAccentSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.monitor_weight_rounded,
                    color: AppColors.weightAccent, size: 20),
              ),
              const SizedBox(width: 10),
              const Text('Catat Berat Badan'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Berat (kg)',
                  hintText: 'contoh: 4.2',
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) {
                    setDialogState(() => selectedDate = picked);
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Tanggal'),
                  child: Text(
                    '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            TextButton(
              style: TextButton.styleFrom(
                  foregroundColor: AppColors.weightAccent),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Simpan'),
            ),
          ],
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
      _load();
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
        content: Text('Hapus catatan ${log.weightKg} kg?'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Berat ${widget.cat.name}')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.weightAccent,
        onPressed: _openAddDialog,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Catat Berat'),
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
          final logs = data.logs;
          final ob = data.obesity;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // --- Kartu status obesitas (FR-07) ---
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: _statusColor(ob.status)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              ob.label,
                              style: TextStyle(
                                color: _statusColor(ob.status),
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const Spacer(),
                          if (ob.currentWeight != null)
                            Text(
                              '${ob.currentWeight} kg',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AppColors.weightAccent,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(ob.message,
                          style: Theme.of(context).textTheme.bodyMedium),
                      if (ob.minIdeal != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Rentang ideal: ${ob.minIdeal} - ${ob.maxIdeal} kg',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // --- Grafik tren (FR-09) ---
              Text('Tren Berat Badan',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 20, 20, 12),
                  child: logs.length < 2
                      ? SizedBox(
                          height: 120,
                          child: Center(
                            child: Text(
                              logs.isEmpty
                                  ? 'Belum ada catatan berat'
                                  : 'Butuh minimal 2 catatan buat lihat tren',
                              style: Theme.of(context).textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : SizedBox(
                          height: 180,
                          child: CustomPaint(
                            painter: _WeightChartPainter(
                              logs: logs,
                              minIdeal: ob.minIdeal,
                              maxIdeal: ob.maxIdeal,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 20),

              // --- Riwayat ---
              Text('Riwayat',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (logs.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: Text('Belum ada catatan',
                          style: Theme.of(context).textTheme.bodyMedium),
                    ),
                  ),
                )
              else
                ...logs.reversed.map((log) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppColors.weightAccentSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.monitor_weight_rounded,
                            color: AppColors.weightAccent, size: 20),
                      ),
                      title: Text('${log.weightKg} kg',
                          style:
                              const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        '${log.recordedAt.day}/${log.recordedAt.month}/${log.recordedAt.year}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () => _delete(log),
                      ),
                    ),
                  );
                }),
              const SizedBox(height: 80),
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

/// Grafik garis sederhana, digambar manual pakai CustomPaint
/// biar gak perlu nambah package chart dari luar.
class _WeightChartPainter extends CustomPainter {
  final List<WeightLog> logs;
  final double? minIdeal;
  final double? maxIdeal;

  _WeightChartPainter({required this.logs, this.minIdeal, this.maxIdeal});

  @override
  void paint(Canvas canvas, Size size) {
    if (logs.length < 2) return;

    const leftPad = 34.0;
    const bottomPad = 22.0;
    final chartW = size.width - leftPad;
    final chartH = size.height - bottomPad;

    final weights = logs.map((e) => e.weightKg).toList();
    double minY = weights.reduce((a, b) => a < b ? a : b);
    double maxY = weights.reduce((a, b) => a > b ? a : b);
    if (minIdeal != null && minIdeal! < minY) minY = minIdeal!;
    if (maxIdeal != null && maxIdeal! > maxY) maxY = maxIdeal!;
    final range = (maxY - minY).abs() < 0.1 ? 1.0 : (maxY - minY);
    minY -= range * 0.15;
    maxY += range * 0.15;

    double yPos(double v) =>
        chartH - ((v - minY) / (maxY - minY)) * chartH;
    double xPos(int i) => leftPad + (i / (logs.length - 1)) * chartW;

    // Area rentang ideal
    if (minIdeal != null && maxIdeal != null) {
      final bandPaint = Paint()
        ..color = AppColors.weightAccent.withValues(alpha: 0.10);
      canvas.drawRect(
        Rect.fromLTRB(leftPad, yPos(maxIdeal!), size.width, yPos(minIdeal!)),
        bandPaint,
      );
    }

    // Garis bantu horizontal + label sumbu Y
    final gridPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1;
    for (int i = 0; i <= 3; i++) {
      final v = minY + (maxY - minY) * (i / 3);
      final y = yPos(v);
      canvas.drawLine(Offset(leftPad, y), Offset(size.width, y), gridPaint);
      final tp = TextPainter(
        text: TextSpan(
          text: v.toStringAsFixed(1),
          style: const TextStyle(
              fontSize: 9, color: AppColors.textSecondary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - 5));
    }

    // Garis tren
    final path = Path();
    for (int i = 0; i < logs.length; i++) {
      final p = Offset(xPos(i), yPos(logs[i].weightKg));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.weightAccent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );

    // Titik data
    for (int i = 0; i < logs.length; i++) {
      final p = Offset(xPos(i), yPos(logs[i].weightKg));
      canvas.drawCircle(p, 4, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        4,
        Paint()
          ..color = AppColors.weightAccent
          ..strokeWidth = 2
          ..style = PaintingStyle.stroke,
      );
    }

    // Label tanggal pertama & terakhir
    void drawDateLabel(int i, {required bool alignRight}) {
      final d = logs[i].recordedAt;
      final tp = TextPainter(
        text: TextSpan(
          text: '${d.day}/${d.month}',
          style: const TextStyle(
              fontSize: 9, color: AppColors.textSecondary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = alignRight ? size.width - tp.width : leftPad;
      tp.paint(canvas, Offset(x, chartH + 6));
    }

    drawDateLabel(0, alignRight: false);
    drawDateLabel(logs.length - 1, alignRight: true);
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter old) =>
      old.logs != logs;
}