import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/auth/login_screen.dart';
import 'package:pawku/features/auth/pet_setup_screen.dart';
import 'package:pawku/features/consent/consent_gate.dart';
import 'package:pawku/features/home/home_screen.dart';
import 'package:pawku/admin/admin_dashboard_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _loading = true;
  User? _user;

  @override
  void initState() {
    super.initState();

    _initializeAuth();

    supabase.auth.onAuthStateChange.listen((data) {
      debugPrint('AUTH EVENT: ${data.event}');

      debugPrint('AUTH USER: ${data.session?.user.id}');

      if (!mounted) return;

      setState(() {
        _user = data.session?.user;
        _loading = false;
      });
    });
  }

  Future<void> _initializeAuth() async {
    debugPrint('========== AUTH INIT ==========');

    final session = supabase.auth.currentSession;

    debugPrint('SESSION: ${session != null}');
    debugPrint('USER: ${session?.user.id}');
    debugPrint('EMAIL: ${session?.user.email}');

    if (!mounted) return;

    setState(() {
      _user = session?.user;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const _GateLoading();
    }

    if (_user == null) {
      debugPrint('AUTH GATE: USER NULL');

      return const LoginScreen();
    }

    debugPrint('AUTH GATE: USER FOUND');

    return _UserRouter(key: ValueKey(_user!.id), user: _user!);
  }
}

class _UserRouter extends StatefulWidget {
  final User user;

  const _UserRouter({super.key, required this.user});

  @override
  State<_UserRouter> createState() => _UserRouterState();
}

class _UserRouterState extends State<_UserRouter> {
  late Future<_UserProfile?> _profileFuture;

  @override
  void initState() {
    super.initState();

    _profileFuture = _fetchUserProfile();
  }

  Future<_UserProfile?> _fetchUserProfile() async {
    debugPrint('========== FETCH PROFILE ==========');
    debugPrint('USER ID: ${widget.user.id}');
    debugPrint('EMAIL: ${widget.user.email}');

    try {
      final row = await supabase
          .from('profiles')
          .select('id, full_name, role, is_active, onboarding_completed')
          .eq('id', widget.user.id)
          .maybeSingle();

      debugPrint('PROFILE RESULT: $row');

      if (row == null) {
        debugPrint('PROFILE TIDAK ADA');

        final metadata = widget.user.userMetadata;

        final googleName =
            metadata?['full_name']?.toString() ??
            metadata?['name']?.toString() ??
            widget.user.email?.split('@').first ??
            'Pengguna PawKu';

        return _UserProfile(
          id: widget.user.id,
          fullName: googleName,
          role: 'pemilik_kucing',
          isActive: true,
          onboardingCompleted: false,
        );
      }

      if (row['is_active'] == false) {
        debugPrint('USER NONAKTIF');

        await supabase.auth.signOut();

        return null;
      }

      return _UserProfile(
        id: row['id'] as String,
        fullName: row['full_name'] as String?,
        role: row['role'] as String?,
        isActive: row['is_active'] as bool? ?? true,
        onboardingCompleted: row['onboarding_completed'] as bool? ?? false,
      );
    } catch (e) {
      debugPrint('PROFILE ERROR: $e');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_UserProfile?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        debugPrint('PROFILE STATE: ${snapshot.connectionState}');

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _GateLoading();
        }

        if (snapshot.hasError) {
          debugPrint('PROFILE SNAPSHOT ERROR: ${snapshot.error}');

          return Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded, size: 48),
                    const SizedBox(height: 16),
                    const Text(
                      'Tidak dapat memuat data akun',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('${snapshot.error}', textAlign: TextAlign.center),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          _profileFuture = _fetchUserProfile();
                        });
                      },
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final profile = snapshot.data;

        if (profile == null) {
          return const LoginScreen();
        }

        // Tujuan setelah login: setup kucing (user baru) atau Beranda/Admin.
        final Widget destination = !profile.onboardingCompleted
            ? PetSetupScreen(ownerName: profile.fullName ?? 'Pengguna PawKu')
            : _routeByRole(profile.role);

        // Semua user (email, Google, sesi lama) wajib sudah menyetujui
        // Syarat & Ketentuan + Kebijakan Privasi versi terbaru SEBELUM
        // masuk ke setup kucing / Beranda. Persetujuan dicatat ke tabel
        // user_consents di Supabase.
        return ConsentGate(key: ValueKey(profile.id), child: destination);
      },
    );
  }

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

class _UserProfile {
  final String id;
  final String? fullName;
  final String? role;
  final bool isActive;
  final bool onboardingCompleted;

  const _UserProfile({
    required this.id,
    required this.fullName,
    required this.role,
    required this.isActive,
    required this.onboardingCompleted,
  });
}

/// Layar tunggu pengganti CircularProgressIndicator:
/// latar putih + PawLoader (tiga jejak kaki memantul).
class _GateLoading extends StatelessWidget {
  const _GateLoading();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: PawLoader(size: 28),
      ),
    );
  }
}