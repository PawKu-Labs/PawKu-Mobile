import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/premium/services/owner_premium_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

enum _Phase { creating, waiting, paid, expired, failed, error }

/// Layar pembayaran QRIS: menampilkan QR, hitung mundur, dan memeriksa
/// status pembayaran otomatis. Menutup dengan `true` kalau pembayaran lunas.
///
/// Dipakai untuk dua produk:
/// - Premium Pemilik Kucing: `OwnerPremiumPaymentScreen(plan: plan)`
/// - Premium Mitra: `OwnerPremiumPaymentScreen.mitra(planCode: 'monthly')`
class OwnerPremiumPaymentScreen extends StatefulWidget {
  /// Kode paket di database (owner_premium_plans atau premium_plans).
  final String planCode;

  /// 'owner' (pemilik kucing) atau 'mitra'.
  final String product;

  OwnerPremiumPaymentScreen({super.key, required OwnerPremiumPlan plan})
      : planCode = plan.code,
        product = 'owner';

  const OwnerPremiumPaymentScreen.mitra({super.key, required this.planCode})
      : product = 'mitra';

  @override
  State<OwnerPremiumPaymentScreen> createState() =>
      _OwnerPremiumPaymentScreenState();
}

class _OwnerPremiumPaymentScreenState extends State<OwnerPremiumPaymentScreen> {
  final _service = OwnerPremiumService();

  bool get _isMitra => widget.product == 'mitra';
  Color get _accent => _isMitra ? AppColors.warning : AppColors.primary;
  String get _productLabel =>
      _isMitra ? 'Premium Mitra' : 'Premium Pemilik Kucing';

  _Phase _phase = _Phase.creating;
  OwnerPremiumOrder? _order;
  String _error = '';
  Duration _remaining = Duration.zero;
  Timer? _ticker;
  Timer? _poller;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _createOrder();
  }

  @override
  void dispose() {
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _ticker?.cancel();
    _poller?.cancel();
    _ticker = null;
    _poller = null;
  }

  Future<void> _createOrder() async {
    _stopTimers();
    setState(() {
      _phase = _Phase.creating;
      _error = '';
    });
    try {
      final order = await _service.createQrisOrder(
        widget.planCode,
        product: widget.product,
      );
      if (!mounted) return;
      setState(() {
        _order = order;
        _remaining = order.expiresAt.difference(DateTime.now());
        _phase = _Phase.waiting;
      });
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _poller = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _phase = _Phase.error;
      });
    }
  }

  Future<void> _tick() async {
    final order = _order;
    if (!mounted || order == null || _phase != _Phase.waiting) return;
    final left = order.expiresAt.difference(DateTime.now());
    if (left > Duration.zero) {
      setState(() => _remaining = left);
      return;
    }
    // Waktu habis: periksa sekali lagi sebelum menyatakan kedaluwarsa.
    _stopTimers();
    await _poll(force: true);
    if (mounted && _phase == _Phase.waiting) {
      setState(() {
        _remaining = Duration.zero;
        _phase = _Phase.expired;
      });
    }
  }

  Future<void> _poll({bool force = false}) async {
    final order = _order;
    if (order == null || (_checking && !force)) return;
    if (_phase != _Phase.waiting) return;
    _checking = true;
    try {
      final status = await _service.getOrderStatus(order.orderId);
      if (!mounted) return;
      switch (status) {
        case 'paid':
          _onPaid();
        case 'expired':
          _stopTimers();
          setState(() => _phase = _Phase.expired);
        case 'failed':
          _stopTimers();
          setState(() {
            _error = 'Pembayaran dibatalkan atau ditolak.';
            _phase = _Phase.failed;
          });
        default:
          break;
      }
    } catch (_) {
      // Gangguan jaringan sesaat: coba lagi di putaran berikutnya.
    } finally {
      _checking = false;
    }
  }

  void _onPaid() {
    _stopTimers();
    setState(() => _phase = _Phase.paid);
    Future.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) Navigator.of(context).pop(true);
    });
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Pembayaran QRIS')),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    switch (_phase) {
      case _Phase.creating:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('Menyiapkan QRIS...'),
            ],
          ),
        );
      case _Phase.waiting:
        return _buildWaiting();
      case _Phase.paid:
        return _buildMessage(
          icon: Icons.check_circle_rounded,
          color: AppColors.success,
          title: 'Pembayaran berhasil',
          body: _isMitra
              ? 'Premium Mitra sudah aktif. Booking online kini terbuka '
                  'untuk usahamu. Terima kasih!'
              : 'Premium Pemilik Kucing sudah aktif. Terima kasih!',
        );
      case _Phase.expired:
        return _buildMessage(
          icon: Icons.timer_off_rounded,
          color: AppColors.warning,
          title: 'QR kedaluwarsa',
          body: 'Waktu pembayaran habis. Buat QR baru untuk melanjutkan.',
          actionLabel: 'Buat QR baru',
          onAction: _createOrder,
        );
      case _Phase.failed:
        return _buildMessage(
          icon: Icons.cancel_rounded,
          color: AppColors.danger,
          title: 'Pembayaran gagal',
          body: _error,
          actionLabel: 'Coba lagi',
          onAction: _createOrder,
        );
      case _Phase.error:
        return _buildMessage(
          icon: Icons.error_outline_rounded,
          color: AppColors.danger,
          title: 'Tidak bisa membuat pembayaran',
          body: _error,
          actionLabel: 'Coba lagi',
          onAction: _createOrder,
        );
    }
  }

  Widget _buildMessage({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 46, color: color),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 22),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(actionLabel,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildWaiting() {
    final order = _order!;
    final low = _remaining.inSeconds <= 60;
    final timerColor = low ? AppColors.danger : AppColors.textSecondary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        // ---- Ringkasan ----
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_productLabel,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 2),
                    Text(order.planName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                  ],
                ),
              ),
              Text(
                formatRupiah(order.amount.toDouble()),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: _accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ---- QR ----
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.divider),
            ),
            child: order.qrString == null
                ? const SizedBox(
                    width: 240,
                    height: 240,
                    child: Center(child: Text('QR tidak tersedia')),
                  )
                : QrImageView(
                    data: order.qrString!,
                    version: QrVersions.auto,
                    size: 240,
                    backgroundColor: Colors.white,
                  ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: timerColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_outlined, size: 16, color: timerColor),
                const SizedBox(width: 6),
                Text(
                  'Berlaku ${_fmt(_remaining)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: timerColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        // ---- Cara bayar ----
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cara membayar',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              SizedBox(height: 10),
              _Step(n: 1, text: 'Buka e-wallet atau mobile banking di HP lain, atau screenshot QR ini.'),
              _Step(n: 2, text: 'Pilih Scan atau Bayar dengan QRIS.'),
              _Step(n: 3, text: 'Pastikan nominal sesuai, lalu selesaikan pembayaran.', last: true),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text('Menunggu pembayaran, dicek otomatis',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: () => _poll(force: true),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
          ),
          child: const Text('Saya sudah bayar, cek sekarang'),
        ),

        // ---- Alat bantu uji (hanya mode debug) ----
        if (kDebugMode && order.qrUrl != null) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: order.qrUrl!));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('URL QR disalin untuk simulator Midtrans')),
              );
            },
            icon: const Icon(Icons.bug_report_outlined, size: 18),
            label: const Text('Salin URL QR (debug, untuk simulator)'),
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String text;
  final bool last;
  const _Step({required this.n, required this.text, this.last = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Text('$n',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: const TextStyle(fontSize: 13, height: 1.35)),
          ),
        ],
      ),
    );
  }
}