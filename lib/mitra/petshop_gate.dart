import 'package:flutter/material.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/create_petshop_wizard_screen.dart';
import 'package:pawku/mitra/pending_approval_screen.dart';
import 'package:pawku/mitra/mitra_dashboard_screen.dart';

/// Dipanggil dari tab Profil (bukan dari AuthGate) -- karena sekarang
/// mitra itu kemampuan tambahan buat akun yang udah ada, bukan jalur
/// login terpisah. Mengarahkan ke 1 dari 3 kondisi:
/// 1. Belum pernah daftar toko  -> CreatePetshopWizardScreen
/// 2. Udah kirim tapi belum/gagal disetujui Admin -> PendingApprovalScreen
/// 3. Udah disetujui -> MitraDashboardScreen (dashboard penuh)
class PetshopGate extends StatefulWidget {
  const PetshopGate({super.key});

  @override
  State<PetshopGate> createState() => _PetshopGateState();
}

class _PetshopGateState extends State<PetshopGate> {
  final _service = MitraService();
  late Future<Petshop?> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyPetshop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Petshop?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Status Toko')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: Colors.red),
                    const SizedBox(height: 16),
                    Text('Gagal memuat data toko:\n${snapshot.error}',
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
        final petshop = snapshot.data;

        if (petshop == null) {
          return CreatePetshopWizardScreen(onSubmitted: _load);
        }
        if (petshop.status != 'approved') {
          return PendingApprovalScreen(petshop: petshop, onRefresh: _load);
        }
        return MitraDashboardScreen(petshop: petshop);
      },
    );
  }
}