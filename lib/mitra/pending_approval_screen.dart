import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

/// Ditampilkan kalau pengajuan mitra masih 'pending' atau ditolak Admin
/// ('rejected'). FR-27.
///
/// Hanya memakai petshop.name dan petshop.status supaya aman dengan model
/// Petshop yang sekarang. Setiap mitra punya approval sendiri, jadi layar
/// ini bicara soal satu mitra saja.
///
/// [onBack] opsional: kalau diisi, muncul tombol "Kembali ke Beranda"
/// (berguna karena akun yang sama tetap bisa dipakai sebagai pemilik kucing).
class PendingApprovalScreen extends StatefulWidget {
  final Petshop petshop;
  final VoidCallback onRefresh;
  final VoidCallback? onBack;
  const PendingApprovalScreen({
    super.key,
    required this.petshop,
    required this.onRefresh,
    this.onBack,
  });

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen> {
  bool _checking = false;

  bool get _isRejected => widget.petshop.status == 'rejected';

  Future<void> _refresh() async {
    if (_checking) return;
    setState(() => _checking = true);
    widget.onRefresh();
    // onRefresh bertipe VoidCallback, jadi kasih jeda singkat supaya
    // tombol terasa merespons.
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _logout() async {
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isRejected ? AppColors.danger : AppColors.warning;
    final accentSoft = _isRejected
        ? AppColors.danger.withValues(alpha: 0.12)
        : AppColors.feedingSoft;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            _TopBar(onBack: widget.onBack, onLogout: _logout),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  const SizedBox(height: 8),
                  Center(
                    child: _StatusBadge(
                      isRejected: _isRejected,
                      accent: accent,
                      accentSoft: accentSoft,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    _isRejected
                        ? 'Pengajuan belum disetujui'
                        : 'Pengajuan sedang ditinjau',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isRejected
                        ? 'Mitra ini belum bisa aktif. Hubungi Admin untuk '
                            'tahu alasannya, lalu ajukan ulang bila perlu.'
                        : 'Admin sedang memeriksa data usahamu. Begitu '
                            'disetujui, dashboard mitra langsung terbuka.',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  _ShopCard(name: widget.petshop.name, accent: accent),
                  if (_isRejected) ...[
                    const SizedBox(height: 16),
                    _ReasonCard(reason: widget.petshop.rejectionReason),
                  ],
                  const SizedBox(height: 16),
                  _ProgressCard(isRejected: _isRejected, accent: accent),
                  const SizedBox(height: 16),
                  _NextStepsCard(isRejected: _isRejected),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      style:
                          ElevatedButton.styleFrom(backgroundColor: accent),
                      onPressed: _checking ? null : _refresh,
                      icon: _checking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                      label: Text(
                          _checking ? 'Mengecek...' : 'Cek status terbaru'),
                    ),
                  ),
                  if (widget.onBack != null) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: widget.onBack,
                        child: const Text('Kembali ke Beranda'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final VoidCallback? onBack;
  final VoidCallback onLogout;
  const _TopBar({required this.onBack, required this.onLogout});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              tooltip: 'Kembali',
              icon: const Icon(Icons.arrow_back_rounded, size: 22),
              onPressed: onBack,
            ),
          const Spacer(),
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout, size: 20),
            onPressed: onLogout,
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final bool isRejected;
  final Color accent;
  final Color accentSoft;
  const _StatusBadge({
    required this.isRejected,
    required this.accent,
    required this.accentSoft,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 128,
          height: 128,
          decoration: BoxDecoration(color: accentSoft, shape: BoxShape.circle),
        ),
        Container(
          width: 92,
          height: 92,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(
            isRejected ? Icons.cancel_rounded : Icons.hourglass_top_rounded,
            size: 44,
            color: accent,
          ),
        ),
      ],
    );
  }
}

class _ShopCard extends StatelessWidget {
  final String name;
  final Color accent;
  const _ShopCard({required this.name, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.storefront_rounded, color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  'Pengajuan mitra',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Alasan penolakan dari Admin. Pengajuan lama yang ditolak sebelum alasan
/// dicatat tidak punya alasan, jadi ada teks cadangan.
class _ReasonCard extends StatelessWidget {
  final String? reason;
  const _ReasonCard({required this.reason});

  @override
  Widget build(BuildContext context) {
    final hasReason = reason != null && reason!.trim().isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.feedback_outlined,
                  size: 18, color: AppColors.danger),
              const SizedBox(width: 8),
              Text(
                hasReason ? 'Alasan dari Admin' : 'Alasan belum dicatat',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasReason
                ? reason!.trim()
                : 'Admin belum mencantumkan alasan untuk pengajuan ini. '
                    'Hubungi Admin untuk informasi lebih lanjut.',
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

/// Timeline 3 tahap: Terkirim -> Ditinjau -> Hasil.
class _ProgressCard extends StatelessWidget {
  final bool isRejected;
  final Color accent;
  const _ProgressCard({required this.isRejected, required this.accent});

  @override
  Widget build(BuildContext context) {
    final steps = <_StepData>[
      const _StepData(
        title: 'Pengajuan terkirim',
        subtitle: 'Data usaha sudah diterima',
        state: _StepState.done,
      ),
      _StepData(
        title: 'Ditinjau Admin',
        subtitle: isRejected
            ? 'Peninjauan selesai'
            : 'Admin memeriksa data usahamu',
        state: isRejected ? _StepState.done : _StepState.current,
      ),
      _StepData(
        title: isRejected ? 'Ditolak' : 'Mitra aktif',
        subtitle: isRejected
            ? 'Lihat alasan di atas'
            : 'Dashboard mitra terbuka setelah disetujui',
        state: isRejected ? _StepState.failed : _StepState.upcoming,
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: List.generate(steps.length, (i) {
          return _StepRow(
            data: steps[i],
            accent: accent,
            isLast: i == steps.length - 1,
          );
        }),
      ),
    );
  }
}

enum _StepState { done, current, upcoming, failed }

class _StepData {
  final String title;
  final String subtitle;
  final _StepState state;
  const _StepData({
    required this.title,
    required this.subtitle,
    required this.state,
  });
}

class _StepRow extends StatelessWidget {
  final _StepData data;
  final Color accent;
  final bool isLast;
  const _StepRow({
    required this.data,
    required this.accent,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final reached = data.state != _StepState.upcoming;
    final Color dotColor = switch (data.state) {
      _StepState.done => AppColors.petshop,
      _StepState.current => accent,
      _StepState.failed => AppColors.danger,
      _StepState.upcoming => AppColors.divider,
    };
    final IconData? dotIcon = switch (data.state) {
      _StepState.done => Icons.check_rounded,
      _StepState.failed => Icons.close_rounded,
      _ => null,
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: reached ? dotColor : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                  child: dotIcon != null
                      ? Icon(dotIcon, size: 14, color: Colors.white)
                      : data.state == _StepState.current
                          ? const Padding(
                              padding: EdgeInsets.all(6),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            )
                          : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: data.state == _StepState.done
                          ? AppColors.petshop
                          : AppColors.divider,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 10 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.title,
                    style: TextStyle(
                      fontWeight:
                          reached ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 14,
                      color: reached
                          ? null
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.subtitle,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NextStepsCard extends StatelessWidget {
  final bool isRejected;
  const _NextStepsCard({required this.isRejected});

  @override
  Widget build(BuildContext context) {
    final items = isRejected
        ? const [
            (Icons.support_agent_rounded, 'Tanya Admin soal alasan penolakan'),
            (Icons.edit_note_rounded, 'Perbaiki data usaha, lalu ajukan ulang'),
          ]
        : const [
            (Icons.notifications_active_outlined,
                'Tekan "Cek status terbaru" untuk melihat hasilnya'),
            (Icons.pets_rounded,
                'Sambil menunggu, akunmu tetap bisa dipakai seperti biasa'),
          ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Langkah berikutnya',
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.$1, size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.$2,
                      style: Theme.of(context).textTheme.bodyMedium,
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