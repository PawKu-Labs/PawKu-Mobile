import 'package:flutter/material.dart';
import 'package:pawku/core/connectivity_service.dart';
import 'package:pawku/core/theme.dart';

/// Halaman penuh yang tampil saat koneksi ke server terputus.
/// Ditampilkan oleh [ConnectionGuard] sebagai lapisan di atas seluruh app,
/// jadi posisi/halaman user tidak hilang dan kembali otomatis saat online.
class NoConnectionScreen extends StatelessWidget {
  const NoConnectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ConnectivityService.instance;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Image.asset(
                    'assets/illustrations/cat1.png',
                    height: 150,
                  ),
                ),
                const SizedBox(height: 24),
                RichText(
                  textAlign: TextAlign.center,
                  text: const TextSpan(
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.35,
                    ),
                    children: [
                      TextSpan(text: 'Tidak ada '),
                      TextSpan(
                        text: 'koneksi',
                        style: TextStyle(color: AppColors.primary),
                      ),
                      TextSpan(text: ' internet'),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Periksa Wi-Fi atau data seluler Anda. PawKu akan '
                  'tersambung kembali otomatis begitu internet tersedia.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 28),
                ValueListenableBuilder<bool>(
                  valueListenable: service.isChecking,
                  builder: (context, checking, _) {
                    return SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: checking
                            ? null
                            : () => service.checkNow(userInitiated: true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          disabledBackgroundColor: AppColors.primary,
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
                        child: checking
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Coba Lagi'),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                const Text(
                  'Mencoba menyambung kembali otomatis…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Montserrat',
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}