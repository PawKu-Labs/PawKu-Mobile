import 'package:flutter/material.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/create_petshop_screen.dart';
import 'package:pawku/mitra/pending_approval_screen.dart';
import 'package:pawku/mitra/mitra_dashboard_screen.dart';

/// Gerbang khusus akun ber-role petshop. Mengarahkan ke 1 dari 3 kondisi:
/// 1. Belum punya profil toko  -> CreatePetshopScreen
/// 2. Sudah kirim tapi belum/gagal disetujui Admin -> PendingApprovalScreen
/// 3. Sudah disetujui -> MitraDashboardScreen (dashboard penuh)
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
        final petshop = snapshot.data;

        if (petshop == null) {
          return CreatePetshopScreen(onCreated: _load);
        }
        if (petshop.status != 'approved') {
          return PendingApprovalScreen(petshop: petshop, onRefresh: _load);
        }
        return MitraDashboardScreen(petshop: petshop);
      },
    );
  }
}