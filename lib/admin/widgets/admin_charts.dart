import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

String _fmt(DateTime d) => '${d.day}/${d.month}';

/// Pembungkus kartu putih untuk satu grafik.
class ChartCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const ChartCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!,
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary)),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Grafik batang per hari. Untuk <= 10 hari angka ditampilkan di atas
/// batang; untuk periode lebih panjang label tanggal ditampilkan berkala.
class BarTrendChart extends StatelessWidget {
  final List<DateTime> dates;
  final List<int> values;
  final Color color;
  const BarTrendChart({
    super.key,
    required this.dates,
    required this.values,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final n = values.length;
    final maxV = values.isEmpty ? 0 : values.reduce(math.max);
    final showValues = n <= 10;
    final labelStep = n <= 10 ? 1 : (n / 6).ceil();

    return SizedBox(
      height: 160,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(n, (i) {
          final frac = maxV == 0 ? 0.0 : values[i] / maxV;
          final showLabel = i % labelStep == 0 || i == n - 1;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: n > 10 ? 1 : 5),
              child: Column(
                children: [
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      final h = math.max((box.maxHeight - 14) * frac, 2.0);
                      return Align(
                        alignment: Alignment.bottomCenter,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              height: 14,
                              child: showValues
                                  ? Text('${values[i]}',
                                      style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSecondary))
                                  : null,
                            ),
                            Container(
                              height: h,
                              decoration: BoxDecoration(
                                color: values[i] == 0
                                    ? color.withValues(alpha: 0.18)
                                    : color,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 12,
                    child: showLabel
                        ? OverflowBox(
                            maxWidth: 44,
                            child: Text(_fmt(dates[i]),
                                softWrap: false,
                                style: const TextStyle(
                                    fontSize: 9,
                                    color: AppColors.textSecondary)),
                          )
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Grafik garis (dengan area di bawahnya) untuk tren per hari.
class LineTrendChart extends StatelessWidget {
  final List<DateTime> dates;
  final List<int> values;
  final Color color;
  const LineTrendChart({
    super.key,
    required this.dates,
    required this.values,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final maxV = values.isEmpty ? 0 : values.reduce(math.max);
    return Column(
      children: [
        SizedBox(
          height: 140,
          width: double.infinity,
          child: CustomPaint(
            painter: _LinePainter(values: values, color: color),
          ),
        ),
        const SizedBox(height: 6),
        if (dates.isNotEmpty)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _axisText(_fmt(dates.first)),
              _axisText('maks $maxV'),
              _axisText(_fmt(dates.last)),
            ],
          ),
      ],
    );
  }

  Widget _axisText(String t) => Text(t,
      style: const TextStyle(fontSize: 9.5, color: AppColors.textSecondary));
}

class _LinePainter extends CustomPainter {
  final List<int> values;
  final Color color;
  _LinePainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const padX = 6.0, padT = 8.0, padB = 4.0;
    final h = size.height - padT - padB;
    final w = size.width - padX * 2;
    final n = values.length;
    final maxV = math.max(values.isEmpty ? 0 : values.reduce(math.max), 1);

    final gridPaint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.15)
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = padT + h * i / 2;
      canvas.drawLine(Offset(padX, y), Offset(size.width - padX, y), gridPaint);
    }
    if (n == 0) return;

    final pts = List.generate(n, (i) {
      final x = n == 1 ? size.width / 2 : padX + w * i / (n - 1);
      final y = padT + h * (1 - values[i] / maxV);
      return Offset(x, y);
    });

    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      line.lineTo(p.dx, p.dy);
    }

    final area = Path.from(line)
      ..lineTo(pts.last.dx, padT + h)
      ..lineTo(pts.first.dx, padT + h)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.25), color.withValues(alpha: 0.0)],
        ).createShader(Rect.fromLTWH(0, padT, size.width, h)),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    if (n <= 10) {
      for (final p in pts) {
        canvas.drawCircle(p, 4, Paint()..color = Colors.white);
        canvas.drawCircle(p, 3, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.values != values || old.color != color;
}

class DonutSlice {
  final String label;
  final int value;
  final Color color;
  const DonutSlice(this.label, this.value, this.color);
}

/// Donut chart + legenda (komposisi).
class DonutChart extends StatelessWidget {
  final List<DonutSlice> slices;
  final String centerLabel;
  const DonutChart({
    super.key,
    required this.slices,
    required this.centerLabel,
  });

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<int>(0, (a, s) => a + s.value);
    if (total == 0) {
      return const SizedBox(
        height: 80,
        child: Center(
          child: Text('Belum ada data',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ),
      );
    }
    return Row(
      children: [
        SizedBox(
          width: 130,
          height: 130,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size.square(130),
                painter: _DonutPainter(slices: slices, total: total),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$total',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(centerLabel,
                      style: const TextStyle(
                          fontSize: 10, color: AppColors.textSecondary)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            children: [
              for (final s in slices)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                            color: s.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(s.label,
                            style: const TextStyle(fontSize: 12)),
                      ),
                      Text(
                        '${s.value} (${(s.value * 100 / total).round()}%)',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<DonutSlice> slices;
  final int total;
  _DonutPainter({required this.slices, required this.total});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 20.0;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    var start = -math.pi / 2;
    final nonZero = slices.where((s) => s.value > 0).length;
    final gap = nonZero > 1 ? 0.04 : 0.0;

    for (final s in slices) {
      if (s.value == 0) continue;
      final sweep = 2 * math.pi * s.value / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.001),
        false,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices || old.total != total;
}