import 'package:flutter/material.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/create_mitra_wizard_screen.dart';
import 'package:pawku/mitra/mitra_list_screen.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// Pintu masuk Mitra dari tab Profil dan kartu promo di Beranda.
/// (Nama class dipertahankan supaya import lama tidak perlu diubah.)
///
/// Satu akun boleh punya banyak Mitra, jadi:
/// 1. Belum punya Mitra  -> langsung ke wizard pendaftaran
/// 2. Sudah punya        -> daftar "Mitra Saya" (buka dashboard / lihat status,
///                          atau daftarkan Mitra baru)
class PetshopGate extends StatefulWidget {
  const PetshopGate({super.key});

  @override
  State<PetshopGate> createState() => _PetshopGateState();
}

class _PetshopGateState extends State<PetshopGate> {
  final _service = MitraService();
  late Future<List<Petshop>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyMitras();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Petshop>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Mitra')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Gagal memuat data Mitra:\n${snapshot.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final mitras = snapshot.data ?? const <Petshop>[];
        if (mitras.isEmpty) {
          return CreateMitraWizardScreen(onSubmitted: _load);
        }
        return MitraListScreen(mitras: mitras, onRefresh: _load);
      },
    );
  }
}