import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/core/auth_gate.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  /// Lama animasi logo.
  static const Duration _animDuration = Duration(milliseconds: 900);

  /// Waktu tampil sebelum pindah layar: animasi selesai + jeda singkat.
  /// (Dulu 2000 ms; sekarang lebih cepat tanpa memotong animasi.)
  static const Duration _splashDuration = Duration(milliseconds: 1200);

  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    // Status bar transparan supaya seamless
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    _animController = AnimationController(vsync: this, duration: _animDuration);

    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeIn);

    _scaleAnim = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();

    // Navigate setelah animasi selesai + sedikit jeda.
    // Pakai Timer (bukan Future.delayed) supaya bisa dibatalkan di dispose.
    _navTimer = Timer(_splashDuration, _navigate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Siapkan logo di memori lebih awal supaya animasi tidak tersendat
    // karena menunggu gambar didecode.
    precacheImage(const AssetImage('assets/icon/pawku-nobg.png'), context);
  }

  void _navigate() {
    if (!mounted) return;
    final session = supabase.auth.currentSession;
    final Widget destination = session != null
        ? const AuthGate()
        : const LoginScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => destination,
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: ScaleTransition(
          scale: _scaleAnim,
          child: FadeTransition(
            opacity: _fadeAnim,
            child: Image.asset(
              'assets/icon/pawku-nobg.png',
              width: 130,
              height: 130,
            ),
          ),
        ),
      ),
    );
  }
}