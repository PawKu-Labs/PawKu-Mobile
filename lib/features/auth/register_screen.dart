import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/utils/app_feedback.dart';
import 'package:pawku/core/auth_gate.dart';
import 'package:pawku/core/google_auth_service.dart';
import 'package:pawku/features/auth/otp_screen.dart';
import 'package:pawku/features/consent/consent_service.dart';
import 'package:pawku/features/consent/legal_document_screen.dart';
import 'package:pawku/features/consent/legal_texts.dart';

/// Satu aturan password beserta cara mengeceknya.
class _PasswordRule {
  final String label;
  final bool Function(String password) isMet;

  const _PasswordRule(this.label, this.isMet);
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  /// Persetujuan Syarat & Ketentuan + Kebijakan Privasi (wajib untuk daftar,
  /// baik lewat email maupun Google).
  bool _agreed = false;
  bool _showAgreeError = false;
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  /// Daftar aturan password (urutan sama seperti yang ditampilkan).
  static final List<_PasswordRule> _passwordRules = [
    _PasswordRule('Minimal 8 karakter', (p) => p.length >= 8),
    _PasswordRule(
      'Minimal 1 huruf kecil (a…z)',
      (p) => p.contains(RegExp(r'[a-z]')),
    ),
    _PasswordRule(
      'Minimal 1 huruf besar (A…Z)',
      (p) => p.contains(RegExp(r'[A-Z]')),
    ),
    _PasswordRule(
      'Minimal 1 simbol khusus (!…\$)',
      (p) => p.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>\-_+=\[\]\\\/~`]')),
    ),
  ];

  @override
  void initState() {
    super.initState();
    // Rebuild saat fokus berubah supaya checklist muncul/hilang.
    _passwordFocus.addListener(() => setState(() {}));

    _termsTap = TapGestureRecognizer()
      ..onTap = () => _openLegal(
            'Syarat & Ketentuan',
            ConsentService.termsVersion,
            LegalTexts.terms,
          );
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _openLegal(
            'Kebijakan Privasi',
            ConsentService.privacyVersion,
            LegalTexts.privacy,
          );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocus.dispose();
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _openLegal(String title, String version, List<LegalSection> sections) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LegalDocumentScreen(
          title: title,
          version: version,
          sections: sections,
        ),
      ),
    );
  }

  /// Validasi password (hanya dipakai di halaman daftar).
  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password wajib diisi';
    }
    if (!_passwordRules.every((rule) => rule.isMet(value))) {
      return 'Password belum memenuhi semua syarat';
    }
    return null;
  }

  /// Cek ceklis persetujuan. Mengembalikan true jika sudah dicentang.
  bool _ensureAgreed() {
    if (_agreed) return true;
    setState(() => _showAgreeError = true);
    AppFeedback.showWarning(
      context,
      message:
          'Centang persetujuan Syarat & Ketentuan dan Kebijakan Privasi terlebih dahulu.',
    );
    return false;
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) {
      AppFeedback.showWarning(
        context,
        message: 'Harap periksa dan lengkapi seluruh formulir pendaftaran.',
      );
      return;
    }
    if (!_ensureAgreed()) return;

    setState(() => _isLoading = true);
    try {
      await supabase.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
        data: {'username': _usernameController.text.trim()},
      );
      if (mounted) {
        // Setelah daftar → ke OTP screen
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) =>
                OtpScreen(email: _emailController.text.trim()),
            transitionsBuilder: (_, animation, __, child) {
              final tween = Tween(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).chain(CurveTween(curve: Curves.easeOutCubic));
              return SlideTransition(
                position: animation.drive(tween),
                child: child,
              );
            },
            transitionDuration: const Duration(milliseconds: 350),
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Mendaftar',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Mendaftar',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleGoogleRegister() async {
    if (!_ensureAgreed()) return;

    setState(() => _isLoading = true);
    try {
      // Bagi Supabase, daftar & login lewat Google itu sama:
      // akun baru otomatis dibuat kalau belum ada.
      final result = await GoogleAuthService.signIn();

      if (!mounted) return;

      switch (result) {
        case GoogleAuthResult.success:
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const AuthGate()),
            (route) => false,
          );
          break;
        case GoogleAuthResult.deactivated:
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
          break;
        case GoogleAuthResult.cancelled:
        case GoogleAuthResult.redirected:
          break;
      }
    } on AuthException catch (e) {
      debugPrint('Google OAuth AuthException: ${e.message}');
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Mendaftar dengan Google',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } catch (e) {
      debugPrint('Google OAuth Error: $e');
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Mendaftar dengan Google',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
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
        child: Column(
          children: [
            // App bar custom
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 8,
                ),
                child: Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Judul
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
                            TextSpan(text: 'Daftar ke akun '),
                            TextSpan(
                              text: 'PawKu',
                              style: TextStyle(color: AppColors.primary),
                            ),
                            TextSpan(text: ' anda'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Username
                      TextFormField(
                        controller: _usernameController,
                        style: _fieldTextStyle,
                        decoration: _inputDecoration('Username'),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Username wajib diisi';
                          }
                          if (value.trim().length < 3) {
                            return 'Username minimal 3 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      // Email
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: _fieldTextStyle,
                        decoration: _inputDecoration('Email'),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return 'Email wajib diisi';
                          // Samakan dengan login: izinkan "+" di bagian lokal.
                          final emailRegex = RegExp(
                            r'^[\w\.\-\+]+@([\w\-]+\.)+[\w\-]{2,4}$',
                          );
                          if (!emailRegex.hasMatch(v)) {
                            return 'Format email tidak valid';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      // Password
                      TextFormField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        obscureText: _obscurePassword,
                        style: _fieldTextStyle,
                        onChanged: (_) => setState(() {}),
                        decoration: _inputDecoration('Password').copyWith(
                          suffixIcon: IconButton(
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
                        validator: _validatePassword,
                      ),
                      // Checklist syarat password
                      _buildPasswordChecklist(),
                      const SizedBox(height: 12),
                      // Konfirmasi Password
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirmPassword,
                        style: _fieldTextStyle,
                        decoration: _inputDecoration('Konfirmasi Password')
                            .copyWith(
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  color: AppColors.textSecondary,
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                  () => _obscureConfirmPassword =
                                      !_obscureConfirmPassword,
                                ),
                              ),
                            ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Konfirmasi password wajib diisi';
                          }
                          if (value != _passwordController.text) {
                            return 'Password tidak sama';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      // Ceklis persetujuan Syarat & Ketentuan + Kebijakan Privasi
                      _buildAgreement(),
                      const SizedBox(height: 20),
                      // Tombol Daftar
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _handleRegister,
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
                              : const Text('Daftar'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Divider atau
                      Row(
                        children: [
                          const Expanded(
                            child: Divider(
                              color: Color(0xFFE0E0E0),
                              thickness: 1,
                            ),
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
                            child: Divider(
                              color: Color(0xFFE0E0E0),
                              thickness: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // Tombol Google
                      SizedBox(
                        height: 52,
                        child: OutlinedButton(
                          onPressed: _isLoading ? null : _handleGoogleRegister,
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
                                  'Daftar dengan Google',
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ceklis persetujuan Syarat & Ketentuan dan Kebijakan Privasi.
  Widget _buildAgreement() {
    const baseStyle = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary,
      height: 1.45,
    );
    const linkStyle = TextStyle(
      fontFamily: 'Montserrat',
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      color: AppColors.primary,
      height: 1.45,
      decoration: TextDecoration.underline,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: _agreed,
                activeColor: AppColors.primary,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onChanged: _isLoading
                    ? null
                    : (v) => setState(() {
                        _agreed = v ?? false;
                        if (_agreed) _showAgreeError = false;
                      }),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: baseStyle,
                  children: [
                    const TextSpan(text: 'Saya telah membaca dan menyetujui '),
                    TextSpan(
                      text: 'Syarat & Ketentuan',
                      style: linkStyle,
                      recognizer: _termsTap,
                    ),
                    const TextSpan(text: ' serta '),
                    TextSpan(
                      text: 'Kebijakan Privasi',
                      style: linkStyle,
                      recognizer: _privacyTap,
                    ),
                    const TextSpan(text: ' PawKu.'),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_showAgreeError && !_agreed)
          const Padding(
            padding: EdgeInsets.only(top: 6, left: 34),
            child: Text(
              'Persetujuan wajib dicentang untuk mendaftar',
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.danger,
              ),
            ),
          ),
      ],
    );
  }

  /// Kartu checklist syarat password.
  /// Muncul saat field password difokuskan, atau saat sudah terisi
  /// tetapi belum memenuhi semua syarat.
  Widget _buildPasswordChecklist() {
    final password = _passwordController.text;
    final allMet = _passwordRules.every((rule) => rule.isMet(password));
    final visible = _passwordFocus.hasFocus || (password.isNotEmpty && !allMet);

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: visible
          ? Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Password harus mengandung',
                      style: TextStyle(
                        fontFamily: 'Montserrat',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (final rule in _passwordRules)
                      _buildRuleItem(rule.label, rule.isMet(password)),
                  ],
                ),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _buildRuleItem(String label, bool met) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_rounded : Icons.close_rounded,
            size: 18,
            color: met ? const Color(0xFF2E9E5B) : AppColors.danger,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Montserrat',
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: met ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ],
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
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