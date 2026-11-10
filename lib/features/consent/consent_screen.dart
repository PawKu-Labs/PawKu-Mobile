import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/utils/app_feedback.dart';

import 'consent_service.dart';
import 'legal_document_screen.dart';
import 'legal_texts.dart';

/// Layar persetujuan Syarat & Ketentuan / Kebijakan Privasi.
/// Tidak bisa dilewati: user harus mencentang lalu menekan "Setuju & Lanjut",
/// atau memilih keluar.
class ConsentScreen extends StatefulWidget {
  final VoidCallback onAccepted;

  const ConsentScreen({super.key, required this.onAccepted});

  @override
  State<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends State<ConsentScreen> {
  bool _checked = false;
  bool _saving = false;

  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()
      ..onTap = () => _openDoc(
            'Syarat & Ketentuan',
            ConsentService.termsVersion,
            LegalTexts.terms,
          );
    _privacyTap = TapGestureRecognizer()
      ..onTap = () => _openDoc(
            'Kebijakan Privasi',
            ConsentService.privacyVersion,
            LegalTexts.privacy,
          );
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _openDoc(String title, String version, List<LegalSection> sections) {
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

  Future<void> _accept() async {
    setState(() => _saving = true);
    try {
      await ConsentService.acceptLatest();
      if (!mounted) return;
      widget.onAccepted();
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Menyimpan',
          message: AppFeedback.getErrorMessage(e),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _decline() async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          title: 'Gagal Keluar',
          message: AppFeedback.getErrorMessage(e),
        );
      }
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

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 28, 28, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Image.asset(
                          'assets/icon/pawku-nobg.png',
                          height: 90,
                        ),
                      ),
                      const SizedBox(height: 24),
                      RichText(
                        text: const TextSpan(
                          style: TextStyle(
                            fontFamily: 'Montserrat',
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                          children: [
                            TextSpan(text: 'Selamat datang di '),
                            TextSpan(
                              text: 'PawKu',
                              style: TextStyle(color: AppColors.primary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Sebelum mulai, mohon baca ringkasan berikut dan '
                        'setujui Syarat & Ketentuan serta Kebijakan Privasi kami.',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const _Point(
                        icon: Icons.folder_shared_outlined,
                        title: 'Data yang kami simpan',
                        text: 'Data akun, data dan foto kucing, riwayat '
                            'booking, serta data usaha untuk Mitra.',
                      ),
                      const _Point(
                        icon: Icons.verified_user_outlined,
                        title: 'Untuk apa dipakai',
                        text: 'Menjalankan fitur perawatan kucing dan booking '
                            'nomor antrian. Data Anda tidak dijual.',
                      ),
                      const _Point(
                        icon: Icons.medical_information_outlined,
                        title: 'Informasi kesehatan',
                        text: 'Hasil fitur kesehatan hanya indikasi awal, '
                            'bukan pengganti dokter hewan.',
                      ),
                      const _Point(
                        icon: Icons.payments_outlined,
                        title: 'Pembayaran layanan',
                        text: 'Pembayaran layanan dilakukan langsung di toko '
                            'Mitra, tidak melalui aplikasi.',
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(28, 14, 28, 12),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xFFE0E0E0)),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: Checkbox(
                            value: _checked,
                            activeColor: AppColors.primary,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            onChanged: _saving
                                ? null
                                : (v) => setState(() => _checked = v ?? false),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              style: baseStyle,
                              children: [
                                const TextSpan(
                                  text: 'Saya telah membaca dan menyetujui ',
                                ),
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
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: (_checked && !_saving) ? _accept : null,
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
                        child: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Setuju & Lanjut'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _saving ? null : _decline,
                      child: const Text(
                        'Tidak setuju, keluar',
                        style: TextStyle(
                          fontFamily: 'Montserrat',
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Point extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _Point({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 22, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: const TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}