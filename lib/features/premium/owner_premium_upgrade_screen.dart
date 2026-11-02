import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/premium/services/owner_premium_service.dart';
import 'package:pawku/features/premium/owner_premium_payment_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _tanggal(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

/// Buka layar Premium Pemilik Kucing. Mengembalikan true kalau status
/// premium berubah (misalnya percobaan gratis dimulai), supaya pemanggil
/// memuat ulang.
Future<bool?> showOwnerPremiumOffer(BuildContext context, {String? reason}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => OwnerPremiumUpgradeScreen(reason: reason)),
  );
}

/// Layar penawaran Premium Pemilik Kucing: manfaat, paket, dan coba gratis.
///
/// Pembayaran online belum dipasang; paket tampil sebagai informasi dan
/// percobaan gratis 7 hari adalah jalur yang sudah berfungsi (sama seperti
/// Premium Mitra).
class OwnerPremiumUpgradeScreen extends StatefulWidget {
  final String? reason;
  const OwnerPremiumUpgradeScreen({super.key, this.reason});

  @override
  State<OwnerPremiumUpgradeScreen> createState() =>
      _OwnerPremiumUpgradeScreenState();
}

class _OwnerPremiumUpgradeScreenState extends State<OwnerPremiumUpgradeScreen> {
  static const _accent = AppColors.primary;

  final _service = OwnerPremiumService();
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
          ? 'Percobaan gratis aktif sampai ${_tanggal(status.expiresAt!)}'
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

  Future<void> _pay(OwnerPremiumPlan plan) async {
    final paid = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => OwnerPremiumPaymentScreen(plan: plan)),
    );
    if (paid == true) {
      _changed = true;
      if (mounted) Navigator.of(context).pop(true);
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
        appBar: AppBar(title: const Text('Premium Pemilik Kucing')),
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
                child: const Icon(Icons.pets_rounded,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(height: 14),
              const Text(
                'Kucing Tanpa Batas',
                style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
              const SizedBox(height: 6),
              Text(
                widget.reason ??
                    'Akun gratis hanya bisa mengelola 2 kucing. Upgrade untuk '
                        'menambah kucing sebanyak yang kamu mau.',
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
              _Benefit(text: 'Tambah kucing lebih dari 2, tanpa batas'),
              _Benefit(
                  text:
                      'Setiap kucing punya profil, riwayat berat, vaksin, dan pengingat sendiri'),
              _Benefit(
                  text:
                      'Langganan khusus pemilik kucing, terpisah dari Premium Mitra',
                  last: true),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Tanpa premium, kamu tetap bisa mengelola 2 kucing dan memakai '
          'semua fitur lainnya seperti biasa.',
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
        const SizedBox(height: 10),
        _buildPayButton(data),
        const SizedBox(height: 8),
        const Text(
          'Bayar lewat QRIS dari e-wallet atau mobile banking. Premium aktif '
          'otomatis setelah pembayaran berhasil.',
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

  Widget _buildPayButton(_UpgradeData data) {
    final matches = data.plans.where((p) => p.id == _selectedPlanId).toList();
    final plan = matches.isEmpty ? null : matches.first;
    final label = plan == null
        ? 'Pilih paket dulu'
        : '${data.status.active ? 'Perpanjang' : 'Bayar'} dengan QRIS - '
            '${formatRupiah(plan.price.toDouble())}';
    final onPressed = plan == null ? null : () => _pay(plan);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const padding = EdgeInsets.symmetric(vertical: 15);

    // Tombol utama kalau coba gratis sudah tidak tersedia.
    if (!data.status.trialAvailable) {
      return ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          padding: padding,
          shape: shape,
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.qr_code_2_rounded, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      );
    }
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(padding: padding, shape: shape),
      onPressed: onPressed,
      icon: const Icon(Icons.qr_code_2_rounded, size: 20),
      label: Text(label),
    );
  }

  /// Harga normal = harga paket bulanan x jumlah bulan. Null kalau tidak
  /// ada selisih (bukan paket promo).
  int? _normalPrice(OwnerPremiumPlan p, List<OwnerPremiumPlan> all) {
    if (p.durationDays < 60) return null;
    final monthly = all.where((e) => e.durationDays <= 31).toList();
    if (monthly.isEmpty) return null;
    final months = (p.durationDays / 30).round();
    final normal = monthly.first.price * months;
    return normal > p.price ? normal : null;
  }

  Widget _planCard(OwnerPremiumPlan p, List<OwnerPremiumPlan> all) {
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
  final OwnerPremiumStatus status;
  final List<OwnerPremiumPlan> plans;
  _UpgradeData({required this.status, required this.plans});
}

/// Keterangan status premium (aktif, percobaan, atau sudah berakhir).
class _StatusBanner extends StatelessWidget {
  final OwnerPremiumStatus status;
  const _StatusBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    String? text;
    Color color = AppColors.success;
    IconData icon = Icons.verified_rounded;

    if (status.active) {
      final until = status.expiresAt != null
          ? _tanggal(status.expiresAt!)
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
          'Premium kamu berakhir pada ${_tanggal(status.expiresAt!)}';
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