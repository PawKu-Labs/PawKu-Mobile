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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Status Petshop'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await supabase.auth.signOut();
              if (context.mounted) {
                Navigator.of(context)
                    .pushNamedAndRemoveUntil('/login', (r) => false);
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isRejected ? Icons.cancel_outlined : Icons.hourglass_top,
                size: 64,
                color: isRejected ? AppColors.danger : AppColors.warning,
              ),
              const SizedBox(height: 20),
              Text(
                isRejected
                    ? 'Pengajuan Ditolak'
                    : 'Menunggu Persetujuan Admin',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                isRejected
                    ? '"${petshop.name}" belum bisa aktif. Hubungi Admin '
                        'untuk informasi lebih lanjut.'
                    : '"${petshop.name}" sedang ditinjau tim Admin. '
                        'Biasanya proses ini tidak lama.',
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Cek Status Terbaru'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}