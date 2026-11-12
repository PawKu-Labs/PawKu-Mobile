import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Tampilan standar saat sebuah layar gagal memuat data: pesan ramah
/// (bukan teks error mentah) + tombol Coba Lagi. Kalau penyebabnya
/// jaringan, pesannya menyebut koneksi; selain itu memakai [title].
class ErrorRetryView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;

  /// Judul untuk error yang BUKAN masalah jaringan.
  final String title;

  const ErrorRetryView({
    super.key,
    required this.error,
    required this.onRetry,
    this.title = 'Gagal memuat data',
  });

  /// Mengenali error jaringan dari teksnya (termasuk yang dibungkus
  /// ParallelWaitError).
  static bool isNetworkError(Object e) {
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException') ||
        s.contains('Connection closed') ||
        s.contains('Network is unreachable');
  }

  @override
  Widget build(BuildContext context) {
    final network = isNetworkError(error);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                network ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              network ? 'Tidak dapat terhubung' : title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              network
                  ? 'Periksa koneksi internet Anda lalu coba lagi.'
                  : 'Terjadi kendala saat memuat data. Silakan coba lagi.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onRetry, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }
}