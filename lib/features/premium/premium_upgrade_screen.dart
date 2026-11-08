import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/premium/owner_premium_payment_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Buka layar penawaran premium. Mengembalikan true kalau status premium
/// berubah (misalnya percobaan gratis dimulai atau pembayaran berhasil),
/// supaya pemanggil memuat ulang.
Future<bool?> showPremiumOffer(BuildContext context, {String? reason}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => PremiumUpgradeScreen(reason: reason)),
  );
}

/// Layar penawaran premium Mitra: manfaat, paket, tombol coba gratis, dan
/// tombol berlangganan (pembayaran QRIS lewat OwnerPremiumPaymentScreen).
class PremiumUpgradeScreen extends StatefulWidget {
  /// Kalimat pembuka khusus sesuai asal pembukaan layar (opsional).
  final String? reason;
  const PremiumUpgradeScreen({super.key, this.reason});

  @override
  State<PremiumUpgradeScreen> createState() => _PremiumUpgradeScreenState();
}

class _PremiumUpgradeScreenState extends State<PremiumUpgradeScreen> {
  static const _accent = AppColors.warning;

  final _service = PremiumService();
  late Future<_UpgradeData> _future;
  String? _selectedPlanId;
  bool _busy = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  Future<_UpgradeData> _fetch() async {
    final (status, plans) = await (
      _service.getMyStatus(),
      _service.getPlans(),
    ).wait;
    // Urut dari yang paling singkat; paket terpanjang (promo) dipilih awal.
    plans.sort((a, b) => a.durationDays.compareTo(b.durationDays));
    _selectedPlanId ??= plans.isNotEmpty ? plans.last.id : null;
    return _UpgradeData(status: status, plans: plans);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _startTrial() async {
    setState(() => _busy = true);
    try {
      final status = await _service.startTrial();
      _changed = true;
      if (!mounted) return;
      _snack(status.expiresAt != null
          ? 'Percobaan gratis aktif sampai ${formatTanggalId(status.expiresAt!)}'
          : 'Percobaan gratis aktif');
      Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      _snack(e.message);
      if (mounted) setState(() => _future = _fetch());
    } catch (e) {
      _snack('Gagal memulai percobaan: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Buka layar pembayaran QRIS untuk paket yang dipilih. Kalau lunas, layar
  /// ini ikut ditutup dengan hasil true supaya pemanggil memuat ulang.
  Future<void> _openPayment(PremiumPlan plan) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OwnerPremiumPaymentScreen.mitra(planCode: plan.code),
      ),
    );
    if (!mounted) return;
    // Status bisa saja sudah berubah walau layar pembayaran ditutup manual
    // (mis. pembayaran masuk tepat sebelum ditutup), jadi pemanggil tetap
    // diminta memuat ulang.
    _changed = true;
    if (paid == true) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _future = _fetch());
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Premium')),
        body: FutureBuilder<_UpgradeData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Gagal memuat: ${snap.error}',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => setState(() => _future = _fetch()),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return _buildContent(context, snap.data!);
          },
        ),
      ),
    );
  }

  /// Tombol berlangganan / perpanjang untuk paket yang sedang dipilih.
  Widget _buildPayButton(_UpgradeData data) {
    final plan = data.plans.where((p) => p.id == _selectedPlanId).firstOrNull;
    final extend = data.status.active && !data.status.isTrial;
    final verb = extend ? 'Perpanjang' : 'Berlangganan';
    final label = plan == null
        ? verb
        : '$verb - ${formatRupiah(plan.price.toDouble())}';
    final VoidCallback? onPressed =
        (plan == null || _busy) ? null : () => _openPayment(plan);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    final icon = const Icon(Icons.qr_code_2_rounded, size: 20);
    final text = Text(label, style: const TextStyle(fontWeight: FontWeight.w800));

    // Kalau masih ada percobaan gratis, tombol utamanya percobaan gratis dan
    // tombol ini menjadi tombol sekunder; selain itu, inilah tombol utamanya.
    if (data.status.trialAvailable) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: shape,
        ),
        onPressed: onPressed,
        icon: icon,
        label: text,
      );
    }
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 15),
        shape: shape,
      ),
      onPressed: onPressed,
      icon: icon,
      label: text,
    );
  }

  Widget _buildContent(BuildContext context, _UpgradeData data) {
    final status = data.status;

    return ListView(
      padding: EdgeInsets.fromLTRB(
          20, 8, 20, 28 + MediaQuery.of(context).padding.bottom),
      children: [
        // ---- Hero ----
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: [_accent, _accent.withValues(alpha: 0.78)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _accent.withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.workspace_premium_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(height: 14),
              const Text(
                'Aktifkan Booking Online',
                style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                widget.reason ??
                    'Buka booking online supaya pemilik kucing bisa memesan '
                        'layananmu langsung dari aplikasi.',
                style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: 0.95)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- Status akun ----
        _StatusBanner(status: status),

        // ---- Manfaat ----
        const SizedBox(height: 8),
        Text('Yang kamu dapat',
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: const Column(
            children: [
              _Benefit(
                  text: 'Pemilik kucing bisa booking online di usahamu'),
              _Benefit(
                  text: 'Antrian, jadwal, dan kuota diatur otomatis'),
              _Benefit(
                  text: 'Pemilik bisa memesan beberapa kucing sekaligus'),
              _Benefit(
                  text:
                      'Satu langganan berlaku untuk semua usaha di akunmu',
                  last: true),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tanpa premium, Beranda, Layanan, dan Profil usahamu tetap bisa '
          'dipakai seperti biasa.',
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontSize: 12),
        ),

        // ---- Paket ----
        if (data.plans.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text('Pilihan paket',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 10),
          for (final p in data.plans) _planCard(p, data.plans),
        ],
        const SizedBox(height: 14),

        // ---- Tombol ----
        if (status.trialAvailable)
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: _busy ? null : _startTrial,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.redeem_rounded, size: 20),
            label: const Text('Coba gratis 7 hari',
                style: TextStyle(fontWeight: FontWeight.w800)),
          )
        else if (!status.active)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dotInactive.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              'Percobaan gratis sudah pernah dipakai di akun ini.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ),
        if (status.trialAvailable || !status.active) const SizedBox(height: 10),
        _buildPayButton(data),
        const SizedBox(height: 8),
        const Text(
          'Bayar lewat QRIS dengan e-wallet atau mobile banking. Premium '
          'aktif otomatis setelah pembayaran berhasil.',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
        ),
        if (status.active) ...[
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.of(context).pop(_changed),
            child: const Text('Kembali'),
          ),
        ],
      ],
    );
  }

  /// Harga normal = harga paket bulanan x jumlah bulan. Dipakai untuk
  /// coretan harga dan label hemat di paket promo. Null kalau tidak ada
  /// selisih (bukan paket promo).
  int? _normalPrice(PremiumPlan p, List<PremiumPlan> all) {
    if (p.durationDays < 60) return null;
    final monthly = all.where((e) => e.durationDays <= 31).toList();
    if (monthly.isEmpty) return null;
    final months = (p.durationDays / 30).round();
    final normal = monthly.first.price * months;
    return normal > p.price ? normal : null;
  }

  Widget _planCard(PremiumPlan p, List<PremiumPlan> all) {
    final selected = _selectedPlanId == p.id;
    final normal = _normalPrice(p, all);
    final hemat = normal != null ? normal - p.price : 0;
    return GestureDetector(
      onTap: () => setState(() => _selectedPlanId = p.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? _accent.withValues(alpha: 0.08) : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? _accent : AppColors.dotInactive,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (normal != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _accent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'PROMO - Hemat ${formatRupiah(hemat.toDouble())}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  Text(p.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14.5)),
                  if ((p.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(p.description!,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (normal != null)
                  Text(
                    formatRupiah(normal.toDouble()),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                Text(formatRupiah(p.price.toDouble()),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                Text('/ ${p.durationLabel}',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UpgradeData {
  final PremiumStatus status;
  final List<PremiumPlan> plans;
  _UpgradeData({required this.status, required this.plans});
}

/// Keterangan status premium akun (aktif, percobaan, atau sudah berakhir).
class _StatusBanner extends StatelessWidget {
  final PremiumStatus status;
  const _StatusBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    String? text;
    Color color = AppColors.success;
    IconData icon = Icons.verified_rounded;

    if (status.active) {
      final until = status.expiresAt != null
          ? formatTanggalId(status.expiresAt!)
          : null;
      final left = status.daysLeft;
      if (status.isTrial) {
        text = 'Percobaan gratis aktif'
            '${until != null ? ' sampai $until' : ''}'
            '${left != null ? ' (sisa $left hari)' : ''}';
      } else {
        text = 'Premium aktif${until != null ? ' sampai $until' : ''}';
      }
    } else if (status.expired) {
      text =
          'Premium kamu berakhir pada ${formatTanggalId(status.expiresAt!)}';
      color = AppColors.danger;
      icon = Icons.event_busy_rounded;
    }

    if (text == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w700, color: color)),
          ),
        ],
      ),
    );
  }
}

class _Benefit extends StatelessWidget {
  final String text;
  final bool last;
  const _Benefit({required this.text, this.last = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_rounded,
              size: 20, color: AppColors.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 13.5, height: 1.35)),
          ),
        ],
      ),
    );
  }
}