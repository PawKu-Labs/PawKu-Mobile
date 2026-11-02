import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/premium/premium_upgrade_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';

/// Pembungkus untuk fitur yang butuh premium (tab Booking di dashboard Mitra).
///
/// - Premium aktif                    -> menampilkan [child] apa adanya.
/// - Belum premium, tidak ada booking aktif -> layar gembok + tombol penawaran.
/// - Belum premium, tapi MASIH ada booking aktif -> [child] tetap tampil
///   dengan banner di atasnya, supaya booking yang sudah masuk tetap bisa
///   diproses (pelanggan tidak menggantung).
///
/// Kalau status premium gagal dimuat, [child] ditampilkan: aturan sebenarnya
/// dijaga di database, jadi gangguan jaringan tidak boleh mengunci Mitra.
class PremiumGate extends StatefulWidget {
  final String mitraId;
  final Widget child;
  const PremiumGate({super.key, required this.mitraId, required this.child});

  @override
  State<PremiumGate> createState() => _PremiumGateState();
}

class _PremiumGateState extends State<PremiumGate> {
  static const _accent = AppColors.warning;
  static const _activeStatuses = ['menunggu', 'dikonfirmasi', 'dilayani'];

  final _service = PremiumService();
  late Future<_GateData> _future;
  int _interest = 0;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<_GateData> _fetch() async {
    final status = await _service.getMyStatus();
    var hasOpen = false;
    if (!status.active) {
      try {
        final res = await supabase
            .from('bookings')
            .select('id')
            .eq('mitra_id', widget.mitraId)
            .inFilter('status', _activeStatuses)
            .limit(1);
        hasOpen = (res as List).isNotEmpty;
      } catch (_) {
        hasOpen = true; // gagal cek -> jangan mengunci
      }
    }
    // Berapa pemilik kucing yang tertarik memesan (hanya relevan kalau terkunci).
    final interest = status.active
        ? 0
        : (await _service.getBookingInterestCount(widget.mitraId)) ?? 0;
    _interest = interest;
    return _GateData(
        status: status, hasOpenBookings: hasOpen, interest: interest);
  }

  Future<void> _openOffer() async {
    final changed = await showPremiumOffer(
      context,
      reason: _interest > 0
          ? '$_interest pemilik kucing tertarik memesan layananmu dalam 7 '
              'hari terakhir. Aktifkan booking online supaya mereka bisa '
              'langsung memesan.'
          : null,
    );
    if (changed == true && mounted) {
      setState(() => _future = _fetch());
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_GateData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError || snap.data == null) return widget.child;

        final data = snap.data!;
        if (data.status.active) return widget.child;

        if (data.hasOpenBookings) {
          return Column(
            children: [
              _LockBanner(onTap: _openOffer),
              Expanded(child: widget.child),
            ],
          );
        }
        return _LockedView(
          status: data.status,
          interest: data.interest,
          onTap: _openOffer,
        );
      },
    );
  }
}

class _GateData {
  final PremiumStatus status;
  final bool hasOpenBookings;

  /// Pemilik kucing berbeda yang mengetuk layananmu (7 hari terakhir).
  final int interest;
  _GateData({
    required this.status,
    required this.hasOpenBookings,
    this.interest = 0,
  });
}

/// Layar penuh saat booking online terkunci.
class _LockedView extends StatelessWidget {
  final PremiumStatus status;
  final VoidCallback onTap;
  final int interest;
  const _LockedView({
    required this.status,
    required this.onTap,
    this.interest = 0,
  });

  @override
  Widget build(BuildContext context) {
    final expired = status.expired;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 100),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock_rounded,
                  size: 44, color: AppColors.warning),
            ),
            const SizedBox(height: 20),
            Text('Booking online terkunci',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              expired
                  ? 'Premium kamu berakhir pada '
                      '${formatTanggalId(status.expiresAt!)}. Aktifkan lagi '
                      'supaya pemilik kucing bisa memesan layananmu.'
                  : 'Aktifkan Premium supaya pemilik kucing bisa memesan '
                      'layananmu langsung dari aplikasi. Layanan, jadwal, dan '
                      'profil usahamu tetap bisa dipakai seperti biasa.',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(height: 1.45),
            ),
            if (interest > 0) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.groups_rounded,
                        size: 22, color: AppColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$interest pemilik kucing tertarik memesan '
                        'layananmu dalam 7 hari terakhir.',
                        style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.warning,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: onTap,
              icon: const Icon(Icons.workspace_premium_rounded, size: 20),
              label: const Text('Lihat Penawaran Premium',
                  style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Banner di atas daftar booking saat belum premium tapi masih ada booking aktif.
class _LockBanner extends StatelessWidget {
  final VoidCallback onTap;
  const _LockBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_rounded, size: 20, color: AppColors.warning),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Booking online belum aktif',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                SizedBox(height: 2),
                Text(
                  'Pemilik kucing belum bisa memesan baru. Booking yang '
                  'sudah masuk tetap bisa kamu proses.',
                  style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onTap, child: const Text('Aktifkan')),
        ],
      ),
    );
  }
}