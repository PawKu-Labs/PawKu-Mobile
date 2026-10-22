import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/utils/app_feedback.dart';
import 'package:pawku/core/auth_gate.dart';
import 'package:pawku/core/google_auth_service.dart';
import 'package:pawku/features/auth/register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  StreamSubscription<AuthState>? _authSub;
  bool _hasNavigated = false;

  /// True selama login manual (email / Google native) berjalan.
  /// Saat itu event signedIn diabaikan oleh listener, supaya navigasi baru
  /// terjadi SETELAH pengecekan is_active selesai.
  bool _isManualAuthInProgress = false;

  @override
  void initState() {
    super.initState();
    // Listener ini sekarang hanya untuk jalur web (OAuth redirect), di mana
    // app dimuat ulang dan login selesai di luar fungsi handler.
    _authSub = supabase.auth.onAuthStateChange.listen((data) {
      if (!mounted) return; // ← tambahkan baris iniif (!mounted) return; // ← tambahkan baris ini
      if (data.event == AuthChangeEvent.signedIn &&
          !_isManualAuthInProgress &&
          (ModalRoute.of(context)?.isCurrent ?? false)) {
        _goToAuthGate();
      }
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Pindah ke AuthGate satu kali saja (mencegah navigasi ganda).
  void _goToAuthGate() {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  }

  void _showDeactivatedSnackBar() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Akun kamu dinonaktifkan oleh Super Admin. '
          'Hubungi admin untuk info lebih lanjut.',
        ),
        backgroundColor: AppColors.danger,
        duration: Duration(seconds: 4),
      ),
    );
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) {
      AppFeedback.showWarning(
        context,
        message: 'Harap periksa dan lengkapi email serta kata sandi Anda.',
      );
      return;
    }

    setState(() => _isLoading = true);
    _isManualAuthInProgress = true;
    try {
      await supabase.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      // Kredensial benar, tapi cek dulu apakah akunnya dinonaktifkan.
      // Kalau iya, sign-out lagi dan TETAP di layar login.
      final userId = supabase.auth.currentUser?.id;
      if (userId != null) {
        final profile = await supabase
            .from('profiles')
            .select('is_active')
            .eq('id', userId)
            .maybeSingle();
        final isActive = profile?['is_active'] as bool? ?? true;

        if (!isActive) {
          await supabase.auth.signOut();
          _showDeactivatedSnackBar();
          return;
        }
      }

      _goToAuthGate();
    } on AuthException catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Masuk',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Masuk',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
      _isManualAuthInProgress = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _isLoading = true);
    _isManualAuthInProgress = true;
    try {
      final result = await GoogleAuthService.signIn();

      switch (result) {
        case GoogleAuthResult.success:
          _goToAuthGate();
          break;
        case GoogleAuthResult.deactivated:
          _showDeactivatedSnackBar();
          break;
        case GoogleAuthResult.cancelled:
        case GoogleAuthResult.redirected:
          // cancelled: tidak melakukan apa-apa.
          // redirected (web): ditangani listener setelah kembali dari Google.
          break;
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Masuk',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Masuk',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
      _isManualAuthInProgress = false;
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                // Ilustrasi & judul
                Center(
                  child: Image.asset(
                    'assets/illustrations/cat1.png',
                    height: 150,
                  ),
                ),
                const SizedBox(height: 20),
                RichText(
                  textAlign: TextAlign.left,
                  text: const TextSpan(
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                    children: [
                      TextSpan(text: 'Masuk ke akun '),
                      TextSpan(
                        text: 'PawKu',
                        style: TextStyle(color: AppColors.primary),
                      ),
                      TextSpan(text: ' anda'),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Field Email
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: _fieldTextStyle,
                  decoration: _inputDecoration('Email'),
                  validator: (value) {
                    final v = value?.trim() ?? '';
                    if (v.isEmpty) return 'Email wajib diisi';
                    // "+" ditambahkan di kelas karakter lokal supaya email
                    // seperti nama+promo@gmail.com tidak ditolak (WT-007).
                    final emailRegex = RegExp(
                      r'^[\w\.\-\+]+@([\w\-]+\.)+[\w\-]{2,4}$',
                    );
                    if (!emailRegex.hasMatch(v)) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Field Password
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: _fieldTextStyle,
                  decoration: _inputDecoration('Password').copyWith(
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.textSecondary,
                          size: 20,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Password wajib diisi';
                    }
                    if (value.length < 8) {
                      return 'Password minimal 8 karakter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                // Tombol Masuk
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _handleLogin,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Masuk'),
                  ),
                ),
                const SizedBox(height: 12),
                // Tombol Daftar
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _isLoading
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const RegisterScreen(),
                              ),
                            );
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(
                        color: AppColors.primary,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Daftar'),
                  ),
                ),
                const SizedBox(height: 18),
                // Divider atau
                Row(
                  children: [
                    const Expanded(
                      child: Divider(color: Color(0xFFE0E0E0), thickness: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'atau',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: Color(0xFFE0E0E0), thickness: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Tombol Google
                SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : _handleGoogleLogin,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: const BorderSide(
                        color: AppColors.primary,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Image.asset(
                          'assets/icons/google_logo.png',
                          width: 20,
                          height: 20,
                        ),
                        const SizedBox(width: 10),
                        const Flexible(
                          child: Text(
                            'Lanjutkan dengan Google',
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 14,
        color: AppColors.textSecondary.withValues(alpha: 0.6),
      ),
      filled: true,
      fillColor: const Color(0xFFF7F7FA),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.6),
      ),
      errorStyle: const TextStyle(
        fontFamily: 'Montserrat',
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: AppColors.danger,
      ),
    );
  }

  TextStyle get _fieldTextStyle => const TextStyle(
    fontFamily: 'Montserrat',
    fontSize: 14,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );
}
