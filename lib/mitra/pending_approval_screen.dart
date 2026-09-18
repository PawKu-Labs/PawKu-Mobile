import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

/// Ditampilkan kalau profil petshop sudah dikirim tapi status masih
/// 'pending' atau ditolak Admin ('rejected'). FR-27.
class PendingApprovalScreen extends StatelessWidget {
  final Petshop petshop;
  final VoidCallback onRefresh;
  const PendingApprovalScreen({
    super.key,
    required this.petshop,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final isRejected = petshop.status == 'rejected';
    final accent = isRejected ? AppColors.danger : AppColors.warning;
    final accentSoft = isRejected
        ? AppColors.danger.withValues(alpha: 0.12)
        : AppColors.feedingSoft;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, top: 4),
                child: IconButton(
                  icon: const Icon(Icons.logout, size: 20),
                  onPressed: () async {
                    await supabase.auth.signOut();
                    if (context.mounted) {
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil('/login', (r) => false);
                    }
                  },
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 130,
                            height: 130,
                            decoration: BoxDecoration(
                              color: accentSoft,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Container(
                            width: 92,
                            height: 92,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              isRejected
                                  ? Icons.cancel_rounded
                                  : Icons.hourglass_top_rounded,
                              size: 44,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 26),
                      Text(
                        isRejected
                            ? 'Pengajuan Ditolak'
                            : 'Menunggu Persetujuan Admin',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Icon(Icons.storefront_rounded,
                                    size: 18, color: accent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    petshop.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isRejected
                                  ? 'Belum bisa aktif. Hubungi Admin untuk '
                                      'informasi lebih lanjut.'
                                  : 'Sedang ditinjau tim Admin. Biasanya '
                                      'proses ini tidak lama.',
                              style: Theme.of(context).textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                              backgroundColor: accent),
                          onPressed: onRefresh,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Cek Status Terbaru'),
                        ),
                      ),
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
}