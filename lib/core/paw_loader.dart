import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Pengganti CircularProgressIndicator: tiga jejak kaki yang memantul
/// bergantian. Tanpa package tambahan.
///
/// Contoh:
///   const Center(child: PawLoader())
///   ElevatedButton(onPressed: ..., child: loading ? const PawLoader(size: 12, color: Colors.white) : Text('Masuk'))
class PawLoader extends StatefulWidget {
  final double size;
  final Color color;

  const PawLoader({
    super.key,
    this.size = 20,
    this.color = AppColors.primary,
  });

  @override
  State<PawLoader> createState() => _PawLoaderState();
}

class _PawLoaderState extends State<PawLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            // Tiap jejak telat 0.18 dari sebelumnya -> efek berjalan.
            final t = (_c.value - i * 0.18) % 1.0;
            final w = math.sin(t * math.pi); // 0..1
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.size * 0.2),
              child: Transform.translate(
                offset: Offset(0, -widget.size * 0.4 * w),
                child: Opacity(
                  opacity: 0.35 + 0.65 * w,
                  child: Icon(Icons.pets_rounded,
                      size: widget.size, color: widget.color),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}