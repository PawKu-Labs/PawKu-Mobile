import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Progress bar 4-step untuk flow registrasi:
/// Step 1 = Form Daftar (sudah selesai masuk sini)
/// Step 2 = OTP
/// Step 3 = Nama Pengguna
/// Step 4 = Data Peliharaan
class AuthProgressBar extends StatelessWidget {
  final int totalSteps;
  final int currentStep; // 1-indexed

  const AuthProgressBar({
    super.key,
    this.totalSteps = 4,
    required this.currentStep,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(totalSteps, (index) {
        final filled = index < currentStep;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: index < totalSteps - 1 ? 4 : 0),
            height: 4,
            decoration: BoxDecoration(
              color: filled ? AppColors.primary : const Color(0xFFE0E0E0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}
