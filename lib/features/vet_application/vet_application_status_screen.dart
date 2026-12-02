import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/utils/app_feedback.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/vet_application/models/vet_application.dart';
import 'package:pawku/features/vet_application/services/vet_application_service.dart';
import 'package:pawku/features/vet_application/vet_application_form_screen.dart';

/// Status pengajuan praktik dokter hewan: belum diajukan, draf, menunggu
/// verifikasi, disetujui, ditolak, atau ditangguhkan.
class VetApplicationStatusScreen extends StatefulWidget {
  const VetApplicationStatusScreen({super.key});

  @override
  State<VetApplicationStatusScreen> createState() =>
      _VetApplicationStatusScreenState();
}

class _VetApplicationStatusScreenState
    extends State<VetApplicationStatusScreen> {
  final _service = VetApplicationService();

  VetApplication? _app;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final app = await _service.getMine();
      if (!mounted) return;
      setState(() {
        _app = app;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = AppFeedback.getErrorMessage(e);
        _loading = false;
      });
    }
  }

  Future<void> _openForm() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => VetApplicationFormScreen(existing: _app),
      ),
    );
    if (changed == true) _load(silent: true);
  }

  Future<void> _openDocument(String path) async {
    try {
      final url = await _service.signedUrl(path);
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && mounted) {
        AppFeedback.showError(context, message: 'Dokumen tidak dapat dibuka.');
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(
          context,
          message: AppFeedback.getErrorMessage(e),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pengajuan Dokter Hewan'),
        scrolledUnderElevation: 0,
      ),
      body: _loading
          ? const Center(child: PawLoader(size: 28))
          : _error != null
              ? _ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: () => _load(silent: true),
                  child: _buildBody(context),
                ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final app = _app;
    final status = app?.status;

    late final Color accent;
    late final Color accentSoft;
    late final IconData icon;
    late final String title;
    late final String subtitle;

    if (app == null) {
      accent = AppColors.primary;
      accentSoft = AppColors.primarySoft;
      icon = Icons.medical_services_rounded;
      title = 'Jadi dokter hewan di PawKu';
      subtitle = 'Ajukan diri untuk berpraktik. Data dan dokumenmu akan '
          'ditinjau admin PawKu sebelum aktif.';
    } else {
      switch (status) {
        case VetStatus.pending:
          accent = AppColors.warning;
          accentSoft = AppColors.warningSoft;
          icon = Icons.hourglass_top_rounded;
          title = 'Pengajuan sedang ditinjau';
          subtitle = 'Admin sedang memeriksa data dan dokumenmu. Data tidak '
              'bisa diubah selama peninjauan.';
        case VetStatus.approved:
          accent = AppColors.success;
          accentSoft = AppColors.successSoft;
          icon = Icons.verified_rounded;
          title = 'Pengajuan disetujui';
          subtitle = 'Kamu terverifikasi sebagai dokter hewan PawKu.';
        case VetStatus.rejected:
          accent = AppColors.danger;
          accentSoft = AppColors.dangerSoft;
          icon = Icons.cancel_rounded;
          title = 'Pengajuan belum disetujui';
          subtitle = 'Perbaiki data sesuai alasan dari admin, lalu kirim '
              'ulang.';
        case VetStatus.suspended:
          accent = AppColors.danger;
          accentSoft = AppColors.dangerSoft;
          icon = Icons.block_rounded;
          title = 'Izin praktik ditangguhkan';
          subtitle = 'Hubungi admin PawKu untuk informasi lebih lanjut.';
        default:
          accent = AppColors.primary;
          accentSoft = AppColors.primarySoft;
          icon = Icons.edit_note_rounded;
          title = 'Pengajuan belum dikirim';
          subtitle = 'Lengkapi data dan dokumen, lalu kirim agar bisa '
              'ditinjau admin.';
      }
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      children: [
        const SizedBox(height: 8),
        Center(child: _StatusBadge(icon: icon, accent: accent, soft: accentSoft)),
        const SizedBox(height: 22),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        if (app != null && app.isRejected) ...[
          _ReasonCard(reason: app.rejectionReason),
          const SizedBox(height: 16),
        ],
        if (app != null && !app.isDraft) ...[
          _SummaryCard(app: app, onOpenDoc: _openDocument),
          const SizedBox(height: 16),
        ],
        if (app == null || app.isDraft) _RequirementsCard(),
        if (app != null && app.isPending) _ProgressCard(accent: accent),
        if (app != null && app.isApproved) _ApprovedCard(),
        const SizedBox(height: 24),
        ..._actions(app, accent),
      ],
    );
  }

  List<Widget> _actions(VetApplication? app, Color accent) {
    Widget primary(String label, IconData icon, VoidCallback onTap) {
      return SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(backgroundColor: accent),
          onPressed: onTap,
          icon: Icon(icon, size: 20),
          label: Text(label),
        ),
      );
    }

    if (app == null) {
      return [primary('Mulai pengajuan', Icons.arrow_forward_rounded, _openForm)];
    }
    if (app.isDraft) {
      return [primary('Lanjutkan pengisian', Icons.edit_note_rounded, _openForm)];
    }
    if (app.isRejected) {
      return [
        primary('Perbaiki & kirim ulang', Icons.edit_note_rounded, _openForm),
      ];
    }
    if (app.isApproved) {
      return [
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton.icon(
            onPressed: _openForm,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Ubah data profil praktik'),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Mengubah nomor STR/SIP, masa berlaku, atau dokumen membuat '
          'pengajuan diverifikasi ulang.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
      ];
    }
    if (app.isPending) {
      return [
        primary('Cek status terbaru', Icons.refresh_rounded, () async {
          await _load(silent: true);
        }),
      ];
    }
    return const [];
  }
}

// ---------------------------------------------------------------------------
// Komponen tampilan
// ---------------------------------------------------------------------------

class _StatusBadge extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final Color soft;
  const _StatusBadge({
    required this.icon,
    required this.accent,
    required this.soft,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 128,
          height: 128,
          decoration: BoxDecoration(color: soft, shape: BoxShape.circle),
        ),
        Container(
          width: 92,
          height: 92,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 44, color: accent),
        ),
      ],
    );
  }
}

class _CardShell extends StatelessWidget {
  final Widget child;
  final Color? color;
  final Color? borderColor;
  const _CardShell({required this.child, this.color, this.borderColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor ?? AppColors.divider),
      ),
      child: child,
    );
  }
}

class _ReasonCard extends StatelessWidget {
  final String? reason;
  const _ReasonCard({required this.reason});

  @override
  Widget build(BuildContext context) {
    final has = reason != null && reason!.trim().isNotEmpty;
    return _CardShell(
      color: AppColors.danger.withValues(alpha: 0.08),
      borderColor: AppColors.danger.withValues(alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.feedback_outlined,
                  size: 18, color: AppColors.danger),
              const SizedBox(width: 8),
              Text(
                has ? 'Alasan dari Admin' : 'Alasan belum dicatat',
                style: const TextStyle(
                    fontWeight: FontWeight.w800, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            has
                ? reason!.trim()
                : 'Admin belum mencantumkan alasan untuk pengajuan ini.',
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final VetApplication app;
  final Future<void> Function(String path) onOpenDoc;
  const _SummaryCard({required this.app, required this.onOpenDoc});

  String _date(DateTime? d) {
    if (d == null) return '-';
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  label,
                  style: const TextStyle(
                      fontSize: 12.5, color: AppColors.textSecondary),
                ),
              ),
              Expanded(
                child: Text(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        );

    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ringkasan pengajuan',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(height: 12),
          row('Nama', app.titleName ?? ''),
          row('Nomor STR', app.strNumber ?? ''),
          row('Nomor SIP', app.sipNumber ?? ''),
          row('Berlaku s.d.', _date(app.licenseExpiresAt)),
          row('Spesialisasi', app.specialization ?? ''),
          if (app.submittedAt != null) row('Dikirim', _date(app.submittedAt)),
          if (app.documentPaths.isNotEmpty) ...[
            const SizedBox(height: 4),
            const Text('Dokumen',
                style: TextStyle(
                    fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            for (final p in app.documentPaths)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onOpenDoc(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.description_outlined,
                          size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          VetApplicationService.displayName(p),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, color: AppColors.primary),
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded,
                          size: 15, color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RequirementsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.badge_outlined, 'Nomor STR dan SIP yang masih berlaku'),
      (Icons.upload_file_outlined,
          'Dokumen pendukung (JPG, PNG, atau PDF, maksimal 5 MB per file)'),
      (Icons.school_outlined, 'Pendidikan, spesialisasi, dan pengalaman'),
    ];
    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Yang perlu disiapkan',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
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
                    child: Text(item.$2,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final Color accent;
  const _ProgressCard({required this.accent});

  @override
  Widget build(BuildContext context) {
    Widget step(String title, String sub, bool done, bool current) {
      final color = done
          ? AppColors.success
          : current
              ? accent
              : AppColors.divider;
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: done || current ? color : Colors.transparent,
                shape: BoxShape.circle,
                border: Border.all(color: color, width: 2),
              ),
              child: done
                  ? const Icon(Icons.check_rounded,
                      size: 14, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight:
                              done || current ? FontWeight.w700 : FontWeight.w500,
                          color: done || current
                              ? AppColors.textPrimary
                              : AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return _CardShell(
      child: Column(
        children: [
          step('Pengajuan terkirim', 'Data dan dokumen sudah diterima', true,
              false),
          step('Ditinjau admin', 'Admin memeriksa STR, SIP, dan dokumenmu',
              false, true),
          step('Disetujui', 'Kamu terverifikasi sebagai dokter hewan', false,
              false),
        ],
      ),
    );
  }
}

class _ApprovedCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.local_hospital_outlined,
          'Ajukan dirimu ke klinik PawKu, atau tunggu undangan dari klinik'),
      (Icons.schedule_outlined,
          'Atur jadwal praktik setelah klinik menerimamu'),
      (Icons.language_rounded,
          'Portal dokter saat ini tersedia lewat web PawKu'),
    ];
    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Langkah berikutnya',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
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
                    child: Text(item.$2,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          const Text(
            'Kamu baru muncul di katalog dokter setelah aktif di minimal '
            'satu klinik.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 44),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Coba lagi')),
          ],
        ),
      ),
    );
  }
}