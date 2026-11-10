import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/theme.dart';

import 'consent_screen.dart';
import 'consent_service.dart';

/// Bungkus halaman tujuan (setelah login) dengan widget ini.
/// Dipasang di AuthGate (_UserRouter), jadi user pasti sudah punya sesi.
///
/// Alur: cek persetujuan -> belum / versi lama => tampil ConsentScreen,
/// sudah => tampil [child].
class ConsentGate extends StatefulWidget {
  final Widget child;

  const ConsentGate({super.key, required this.child});

  @override
  State<ConsentGate> createState() => _ConsentGateState();
}

class _ConsentGateState extends State<ConsentGate> {
  late Future<bool> _future;
  bool _accepted = false;

  @override
  void initState() {
    super.initState();
    _future = ConsentService.hasAcceptedLatest();
  }

  void _retry() {
    setState(() {
      _future = ConsentService.hasAcceptedLatest();
    });
  }

  Future<void> _signOut() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_accepted) return widget.child;

    return FutureBuilder<bool>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(child: PawLoader(size: 28)),
          );
        }

        if (snap.hasError) {
          debugPrint('CONSENT CHECK ERROR: ${snap.error}');
          return Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_rounded, size: 48),
                      const SizedBox(height: 16),
                      const Text(
                        'Gagal memeriksa persetujuan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Periksa koneksi internet Anda lalu coba lagi.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: _retry,
                        child: const Text('Coba Lagi'),
                      ),
                      TextButton(
                        onPressed: _signOut,
                        child: const Text('Keluar'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        if (snap.data == true) return widget.child;

        return ConsentScreen(
          onAccepted: () => setState(() => _accepted = true),
        );
      },
    );
  }
}