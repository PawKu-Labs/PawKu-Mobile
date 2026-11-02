import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Pengganti CircularProgressIndicator: tiga jejak kaki yang memantul
/// bergantian. Tanpa package tambahan.
///
/// Contoh:
///   const Center(child: PawLoader())
///   ElevatedButton(onPressed: ..., child: loading ? const PawLoader(size: 12, color: Colors.white) : Text('Masuk'))
///
/// Untuk tarik-untuk-memuat-ulang (pull to refresh) dengan jejak kaki ini,
/// bungkus ListView dengan [PawRefresh] (ada di bawah file ini).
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

/// Pengganti RefreshIndicator: tarik daftar ke bawah, muncul [PawLoader],
/// lepas untuk memuat ulang.
///
/// [child] harus widget yang bisa di-scroll (ListView / SingleChildScrollView)
/// dengan `physics: AlwaysScrollableScrollPhysics()` supaya tetap bisa
/// ditarik walau isinya sedikit.
///
/// Contoh:
///   PawRefresh(
///     onRefresh: _load,
///     child: ListView(
///       physics: const AlwaysScrollableScrollPhysics(),
///       children: [...],
///     ),
///   )
class PawRefresh extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final Widget child;
  final Color color;

  /// Jarak tarik (dalam piksel) yang dibutuhkan sebelum dilepas.
  final double trigger;

  /// Tinggi area yang tertutup status bar (isi `MediaQuery.padding.top`)
  /// kalau halaman memakai header yang menyatu dengan status bar, supaya
  /// jejak kaki muncul di bawah status bar, bukan di belakangnya.
  final double topInset;

  const PawRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.color = AppColors.primary,
    this.trigger = 90,
    this.topInset = 0,
  });

  @override
  State<PawRefresh> createState() => _PawRefreshState();
}

class _PawRefreshState extends State<PawRefresh> {
  static const _holdHeight = 64.0;

  double _pull = 0;
  bool _refreshing = false;

  void _setPull(double v) {
    final next = v < 0 ? 0.0 : v;
    if (next == _pull) return;
    setState(() => _pull = next);
  }

  bool _onScroll(ScrollNotification n) {
    // Hanya scroll utama milik child, bukan scroll di dalam-dalamnya.
    if (n.depth != 0 || _refreshing) return false;

    if (n is OverscrollNotification && n.dragDetails != null) {
      // Android (ClampingScrollPhysics): overscroll di tepi atas bernilai negatif.
      if (n.overscroll < 0) _setPull(_pull - n.overscroll);
    } else if (n is ScrollUpdateNotification) {
      if (n.metrics.pixels < 0) {
        // iOS (BouncingScrollPhysics): konten benar-benar bergeser ke bawah.
        _setPull(-n.metrics.pixels);
      } else if (n.metrics.pixels > 0 && _pull > 0) {
        _setPull(0);
      }
    } else if (n is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  Future<void> _release() async {
    if (_pull < widget.trigger) {
      _setPull(0);
      return;
    }
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          _refreshing = false;
          _pull = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_pull / widget.trigger).clamp(0.0, 1.0).toDouble();
    final height = _refreshing ? _holdHeight : (_pull * 0.6).clamp(0.0, _holdHeight).toDouble();
    final dragging = !_refreshing && _pull > 0;

    return Column(
      children: [
        AnimatedContainer(
          // Saat ditarik mengikuti jari tanpa jeda; saat lepas/selesai menutup halus.
          duration: dragging ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          height: height > 0 ? height + widget.topInset : 0,
          width: double.infinity,
          clipBehavior: Clip.hardEdge,
          decoration: const BoxDecoration(),
          padding: EdgeInsets.only(top: widget.topInset),
          alignment: Alignment.center,
          child: Opacity(
            opacity: _refreshing ? 1 : progress,
            child: Transform.scale(
              scale: _refreshing ? 1 : 0.6 + 0.4 * progress,
              child: PawLoader(size: 22, color: widget.color),
            ),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}