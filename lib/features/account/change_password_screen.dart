import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';

/// Ubah kata sandi. Sandi lama diverifikasi dulu lewat login ulang, supaya
/// orang yang cuma meminjam HP yang sedang terbuka tidak bisa mengganti
/// sandi akun.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _oldController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _showOld = false;
  bool _showNew = false;
  bool _showConfirm = false;
  bool _saving = false;
  String? _oldServerError;

  /// Akun yang masuk lewat penyedia lain (mis. Google) tidak punya sandi
  /// di PawKu, jadi form ini tidak berlaku untuk mereka.
  String? get _provider {
    final p = supabase.auth.currentUser?.appMetadata['provider'];
    return p is String ? p : null;
  }

  bool get _isEmailAccount => _provider == null || _provider == 'email';

  @override
  void dispose() {
    _oldController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  /// 0 = kosong, 1 = lemah, 2 = cukup, 3 = kuat
  int _strength(String p) {
    if (p.isEmpty) return 0;
    var score = 0;
    if (p.length >= 8) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(p) && RegExp(r'[0-9]').hasMatch(p)) {
      score++;
    }
    if (p.length >= 12 ||
        (RegExp(r'[a-z]').hasMatch(p) &&
            RegExp(r'[A-Z]').hasMatch(p) &&
            RegExp(r'[^A-Za-z0-9]').hasMatch(p))) {
      score++;
    }
    return score == 0 ? 1 : score;
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final email = supabase.auth.currentUser?.email;
    if (email == null) {
      _snack('Email akun tidak ditemukan. Coba masuk ulang.');
      return;
    }

    setState(() => _saving = true);
    try {
      // 1) Verifikasi sandi lama.
      try {
        await supabase.auth
            .signInWithPassword(email: email, password: _oldController.text);
      } on AuthException catch (e) {
        final m = e.message.toLowerCase();
        if (m.contains('invalid') || m.contains('credentials')) {
          setState(() => _oldServerError = 'Kata sandi lama salah');
          _formKey.currentState!.validate();
        } else {
          _snack('Gagal memverifikasi: ${e.message}');
        }
        return;
      }

      // 2) Ganti sandi.
      try {
        await supabase.auth
            .updateUser(UserAttributes(password: _newController.text));
      } on AuthException catch (e) {
        final m = e.message.toLowerCase();
        if (m.contains('different')) {
          _snack('Kata sandi baru harus berbeda dari yang lama');
        } else if (m.contains('weak') || m.contains('should be at least')) {
          _snack('Kata sandi baru terlalu lemah');
        } else {
          _snack('Gagal mengganti kata sandi: ${e.message}');
        }
        return;
      }

      if (!mounted) return;
      _snack('Kata sandi berhasil diubah');
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Terjadi kesalahan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Ubah Kata Sandi')),
      body: SafeArea(
        child: _isEmailAccount ? _buildForm(context) : _buildNotApplicable(),
      ),
    );
  }

  Widget _buildNotApplicable() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_outline_rounded,
                  size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(
              'Akunmu masuk lewat $_provider, jadi kata sandinya '
              'dikelola di sana, bukan di PawKu.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final strength = _strength(_newController.text);
    const labels = ['', 'Lemah', 'Cukup', 'Kuat'];
    final colors = [
      AppColors.dotInactive,
      AppColors.danger,
      AppColors.warning,
      AppColors.success,
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _oldController,
              obscureText: !_showOld,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Kata sandi lama',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_showOld
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showOld = !_showOld),
                ),
              ),
              onChanged: (_) => _oldServerError = null,
              validator: (v) {
                if (_oldServerError != null) return _oldServerError;
                if (v == null || v.isEmpty) return 'Kata sandi lama wajib diisi';
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _newController,
              obscureText: !_showNew,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: 'Kata sandi baru',
                helperText: 'Minimal 8 karakter, campur huruf dan angka',
                prefixIcon: const Icon(Icons.vpn_key_outlined),
                suffixIcon: IconButton(
                  icon: Icon(_showNew
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showNew = !_showNew),
                ),
              ),
              onChanged: (_) => setState(() {}),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Kata sandi baru wajib diisi';
                if (v.length < 8) return 'Minimal 8 karakter';
                if (v == _oldController.text) {
                  return 'Harus berbeda dari kata sandi lama';
                }
                return null;
              },
            ),
            if (_newController.text.isNotEmpty) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  for (int i = 1; i <= 3; i++)
                    Expanded(
                      child: Container(
                        height: 5,
                        margin: EdgeInsets.only(right: i < 3 ? 6 : 0),
                        decoration: BoxDecoration(
                          color: i <= strength
                              ? colors[strength]
                              : AppColors.dotInactive.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  const SizedBox(width: 10),
                  Text(
                    labels[strength],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors[strength],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            TextFormField(
              controller: _confirmController,
              obscureText: !_showConfirm,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Ulangi kata sandi baru',
                prefixIcon: const Icon(Icons.check_circle_outline_rounded),
                suffixIcon: IconButton(
                  icon: Icon(_showConfirm
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined),
                  onPressed: () => setState(() => _showConfirm = !_showConfirm),
                ),
              ),
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Ulangi kata sandi baru';
                if (v != _newController.text) return 'Kata sandi tidak sama';
                return null;
              },
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Ubah Kata Sandi'),
            ),
          ],
        ),
      ),
    );
  }
}