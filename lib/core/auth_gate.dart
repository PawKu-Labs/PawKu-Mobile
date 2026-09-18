import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/onboarding/onboarding_screen.dart';
import 'package:pawku/features/home/home_screen.dart';
import 'package:pawku/admin/admin_dashboard_screen.dart';

/// Gerbang masuk aplikasi. Tugasnya:
/// 1. Cek apakah user udah punya sesi login aktif (Supabase nyimpen sesi
///    di storage HP, jadi gak perlu login ulang tiap buka app).
/// 2. Ambil role user, lalu arahkan ke dashboard yang sesuai.
///
/// Struktur ini sengaja dipisah biar pas modul Petshop/Admin dibangun,
/// cukup tambah case baru di _routeByRole() tanpa ngubah main.dart.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = supabase.auth.currentSession;

        if (session == null) {
          return const OnboardingScreen();
        }
        return const _RoleRouter();
      },
    );
  }
}

class _RoleRouter extends StatefulWidget {
  const _RoleRouter();

  @override
  State<_RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<_RoleRouter> {
  late Future<String?> _roleFuture;

  @override
  void initState() {
    super.initState();
    _roleFuture = _fetchRole();
  }

  Future<String?> _fetchRole() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;
    final row = await supabase
        .from('profiles')
        .select('role, is_active')
        .eq('id', userId)
        .maybeSingle();

    // Akun yang dinonaktifkan Admin (FR-29) langsung dikeluarkan
    if (row != null && row['is_active'] == false) {
      await supabase.auth.signOut();
      return null;
    }
    return row?['role'] as String?;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: _roleFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _routeByRole(snapshot.data);
      },
    );
  }

  // Mitra BUKAN lagi role terpisah -- semua akun non-admin masuk ke
  // HomeScreen yang sama. Status "sudah mitra atau belum" dicek dari
  // ada-tidaknya row petshops, ditangani di dalam ProfileTab.
  Widget _routeByRole(String? role) {
    switch (role) {
      case 'admin':
        return const AdminDashboardScreen(role: 'admin');
      case 'super_admin':
        return const AdminDashboardScreen(role: 'super_admin');
      case 'pemilik_kucing':
      default:
        return const HomeScreen();
    }
  }
}