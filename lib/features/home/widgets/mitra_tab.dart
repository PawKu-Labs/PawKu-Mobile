import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/create_mitra_wizard_screen.dart';
import 'package:pawku/mitra/mitra_dashboard_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/pending_approval_screen.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/widgets/mitra_promo_card.dart';

/// Tab "Mitra": semua usaha milik akun ini di satu tempat.
/// Disetujui -> buka dashboard. Menunggu / ditolak -> layar status.
/// Belum punya -> ajakan mendaftar.
class MitraTab extends StatefulWidget {
  /// Dipanggil setiap data Mitra mungkin berubah (selesai daftar, kembali
  /// dari dashboard/status) supaya Beranda ikut menyegarkan banner-nya.
  final VoidCallback? onChanged;
  const MitraTab({super.key, this.onChanged});

  @override
  State<MitraTab> createState() => _MitraTabState();
}

class _MitraTabState extends State<MitraTab> {
  final _service = MitraService();
  late Future<List<Petshop>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyMitras();
    });
  }

  Future<void> _open(Petshop m) async {
    if (m.status == 'approved') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (ctx) => MitraDashboardScreen(
            petshop: m,
            onSwitchMitra: () => Navigator.of(ctx).pop(),
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => _PendingHost(initial: m)),
      );
    }
    if (!mounted) return;
    _load();
    widget.onChanged?.call();
  }

  Future<void> _register(List<Petshop> mitras) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => CreateMitraWizardScreen(
          prefillFrom: mitras.isEmpty ? null : mitras.first,
          onSubmitted: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
    if (!mounted) return;
    _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    // Jarak aman dari tombol navigasi HP (gesture bar / 3 tombol).
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return FutureBuilder<List<Petshop>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: PawLoader(size: 26));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Gagal memuat data Mitra:\n${snapshot.error}',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            ),
          );
        }

        final mitras = snapshot.data ?? const <Petshop>[];

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async => _load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Padding bawah = jarak nyaman + tinggi bar navigasi HP, supaya
            // tombol terakhir tidak menempel / tertutup.
            padding: EdgeInsets.fromLTRB(20, 8, 20, 32 + bottomInset),
            children: [
              Text(
                mitras.isEmpty
                    ? 'Kembangkan usahamu bersama PawKu'
                    : 'Kelola usaha dan pantau status pengajuanmu',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              if (mitras.isEmpty) ...[
                MitraPromoCard(onTap: () => _register(mitras)),
                const SizedBox(height: 22),
                const _HowItWorks(),
              ] else ...[
                _StatusSummary(mitras: mitras),
                const SizedBox(height: 16),
                for (final m in mitras)
                  _MitraCard(mitra: m, onTap: () => _open(m)),
                const SizedBox(height: 8),
                _AddMitraButton(onTap: () => _register(mitras)),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Tombol "Daftarkan usaha lain": penuh lebar, berwarna, dengan ikon di
/// kotak lembut supaya lebih jelas daripada tombol outline polos.
class _AddMitraButton extends StatelessWidget {
  final VoidCallback onTap;
  const _AddMitraButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.add_business_rounded,
                      color: Colors.white, size: 21),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daftarkan usaha lain',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Satu akun bisa punya banyak usaha',
                        style: TextStyle(color: Colors.white70, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Layar status pengajuan yang bisa menyegarkan dirinya sendiri; kalau
/// ternyata sudah disetujui, langsung diganti ke dashboard.
class _PendingHost extends StatefulWidget {
  final Petshop initial;
  const _PendingHost({required this.initial});

  @override
  State<_PendingHost> createState() => _PendingHostState();
}

class _PendingHostState extends State<_PendingHost> {
  final _service = MitraService();
  late Petshop _mitra = widget.initial;

  /// Buka form perbaikan (wizard mode edit). Kalau berhasil dikirim, muat
  /// ulang data supaya layar berganti ke tampilan "sedang ditinjau".
  Future<void> _resubmit() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (ctx) => CreateMitraWizardScreen(
          editing: _mitra,
          onSubmitted: () => Navigator.of(ctx).pop(true),
        ),
      ),
    );
    if (sent != true || !mounted) return;
    try {
      final list = await _service.getMyMitras();
      for (final m in list) {
        if (m.id == _mitra.id) {
          if (mounted) setState(() => _mitra = m);
          break;
        }
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Pengajuan ulang terkirim. Menunggu tinjauan Admin.')));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pendaftaran'),
        content: Text(
            'Hapus pendaftaran "${_mitra.name}"? Data dan foto yang kamu isi '
            'tidak bisa dikembalikan. Kamu tetap bisa mendaftar lagi dari awal.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _service.deleteMitra(_mitra.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger
          .showSnackBar(const SnackBar(content: Text('Pendaftaran dihapus')));
    } on PostgrestException catch (e) {
      messenger.showSnackBar(SnackBar(
          content: Text(e.code == '23503'
              ? 'Mitra ini punya riwayat booking, jadi tidak bisa dihapus.'
              : 'Gagal menghapus: ${e.message}')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
    }
  }

  Future<void> _refresh() async {
    try {
      final list = await _service.getMyMitras();
      Petshop? found;
      for (final m in list) {
        if (m.id == _mitra.id) found = m;
      }
      if (!mounted || found == null) return;
      final fresh = found;

      if (fresh.status == 'approved') {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (ctx) => MitraDashboardScreen(
              petshop: fresh,
              onSwitchMitra: () => Navigator.of(ctx).pop(),
            ),
          ),
        );
        return;
      }

      setState(() => _mitra = fresh);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(fresh.status == 'rejected'
              ? 'Pengajuan ini ditolak Admin.'
              : 'Masih menunggu persetujuan Admin.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal mengecek status: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PendingApprovalScreen(
      petshop: _mitra,
      onRefresh: () {
        _refresh();
      },
      onBack: () => Navigator.of(context).pop(),
      onResubmit: _resubmit,
      onDelete: _delete,
    );
  }
}

class _StatusSummary extends StatelessWidget {
  final List<Petshop> mitras;
  const _StatusSummary({required this.mitras});

  @override
  Widget build(BuildContext context) {
    final aktif = mitras.where((m) => m.status == 'approved').length;
    final menunggu = mitras.where((m) => m.status == 'pending').length;
    final ditolak = mitras.where((m) => m.status == 'rejected').length;

    Widget chip(String text, int n, Color color, IconData icon) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(height: 4),
                Text('$n',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: color)),
                const SizedBox(height: 2),
                Text(text,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color)),
              ],
            ),
          ),
        );

    return Row(
      children: [
        chip('Aktif', aktif, AppColors.success, Icons.check_circle_rounded),
        const SizedBox(width: 10),
        chip('Menunggu', menunggu, AppColors.warning,
            Icons.hourglass_top_rounded),
        const SizedBox(width: 10),
        chip('Ditolak', ditolak, AppColors.danger, Icons.cancel_rounded),
      ],
    );
  }
}

class _MitraCard extends StatelessWidget {
  final Petshop mitra;
  final VoidCallback onTap;
  const _MitraCard({required this.mitra, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(mitra.mitraType);
    final img = mitra.displayImageUrl;

    final (statusText, statusColor) = switch (mitra.status) {
      'approved' => ('Aktif', AppColors.success),
      'rejected' => ('Ditolak', AppColors.danger),
      _ => ('Menunggu', AppColors.warning),
    };
    final hint = switch (mitra.status) {
      'approved' => 'Ketuk untuk membuka dashboard',
      'rejected' => mitra.rejectionReason?.trim().isNotEmpty == true
          ? 'Alasan: ${mitra.rejectionReason!.trim()}'
          : 'Ketuk untuk melihat detail',
      _ => 'Menunggu persetujuan Admin',
    };

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: info.color.withValues(alpha: 0.28)),
        boxShadow: [
          BoxShadow(
            color: info.color.withValues(alpha: 0.14),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // Bingkai foto berwarna sesuai jenis usaha
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    gradient: info.strongGradient,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: img != null
                          ? Image.network(
                              img,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _fallback(info),
                            )
                          : _fallback(info),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              mitra.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: info.soft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(info.icon, size: 12, color: info.deep),
                            const SizedBox(width: 4),
                            Text(
                              info.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: info.deep,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(hint,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right_rounded, color: info.color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fallback(MitraTypeInfo info) => Container(
        color: info.soft,
        alignment: Alignment.center,
        child: Icon(info.icon, size: 26, color: info.color),
      );
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const steps = [
      (
        Icons.edit_note_rounded,
        'Daftar',
        'Isi data usaha, alamat, dan jam operasional.'
      ),
      (
        Icons.fact_check_outlined,
        'Ditinjau Admin',
        'Pengajuanmu diperiksa sebelum tampil di pencarian.'
      ),
      (
        Icons.dashboard_customize_outlined,
        'Kelola',
        'Atur layanan, jadwal, dan terima booking.'
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Cara kerjanya',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        for (int i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(steps[i].$1, color: AppColors.primary, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${i + 1}. ${steps[i].$2}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(steps[i].$3,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}