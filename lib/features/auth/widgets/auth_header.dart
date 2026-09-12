import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Header yang dipakai bareng di LoginScreen & RegisterScreen:
/// logo kecil PawKu, ilustrasi kucing (cat1), dan judul halaman.
class AuthHeader extends StatelessWidget {
  final String titlePrefix; // "Masuk ke akun " atau "Daftar ke akun "

  const AuthHeader({super.key, required this.titlePrefix});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Image.asset('assets/icon/Pawku.png', width: 56, height: 56),
        ),
        const SizedBox(height: 16),
        // Ganti path ini kalau nama/lokasi file ilustrasi kucingnya beda
        Image.asset('assets/illustrations/cat1.png', height: 160),
        const SizedBox(height: 20),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: titlePrefix),
              const TextSpan(
                text: 'PawKu',
                style: TextStyle(color: AppColors.primary),
              ),
              const TextSpan(text: ' anda'),
            ],
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}