import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// FR-21, FR-22: riwayat booking + beri rating & ulasan.
/// Booking layanan biasa menampilkan jadwal slot dan antrean; booking hotel
/// (menginap) menampilkan tanggal check-in/check-out dan perkiraan total.
class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  final _service = BookingService();
  late Future<List<Booking>> _future;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyBookings();
    });
  }

  /// Untuk error dari database tampilkan pesannya saja, bukan teks mentah
  /// "PostgrestException(message: ...)".
  String _friendlyError(Object e) {
    if (e is PostgrestException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.warning;
      case 'dikonfirmasi':
        return AppColors.booking;
      case 'dilayani':
        return AppColors.primary;
      case 'selesai':
        return AppColors.success;
      case 'kedaluwarsa':
        return AppColors.textSecondary;
      default: // dibatalkan, ditolak
        return AppColors.danger;
    }
  }

  IconData _statusIcon(Booking b) {
    switch (b.status) {
      case 'menunggu':
        return Icons.hourglass_top_rounded;
      case 'dikonfirmasi':
        return Icons.verified_rounded;
      case 'dilayani':
        return b.isStay ? Icons.hotel_rounded : Icons.content_cut_rounded;
      case 'selesai':
        return Icons.check_circle_rounded;
      case 'ditolak':
        return Icons.block_rounded;
      case 'kedaluwarsa':
        return Icons.timer_off_rounded;
      case 'dibatalkan':
        return Icons.cancel_rounded;
      default:
        return Icons.circle;
    }
  }

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Batalkan Booking'),
        content: Text(
            'Batalkan booking ${b.serviceName ?? 'layanan'} di ${b.petshopName ?? 'petshop'}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Tidak')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.cancelBooking(b.id!);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membatalkan: ${_friendlyError(e)}')));
      }
    }
  }

  Future<void> _review(Booking b) async {
    int rating = 5;
    final commentController = TextEditingController();

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 22,
            bottom: MediaQuery.of(ctx).viewInsets.bottom +
                MediaQuery.of(ctx).padding.bottom +
                28,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.dotInactive,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.rate_review_rounded,
                        color: AppColors.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Beri Ulasan',
                            style: Theme.of(ctx).textTheme.headlineSmall),
                        Text(
                          '${b.serviceName ?? 'Layanan'} di ${b.petshopName ?? 'petshop'}',
                          style: Theme.of(ctx).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      onPressed: () => setSheet(() => rating = i + 1),
                      icon: Icon(
                        i < rating ? Icons.star_rounded : Icons.star_outline_rounded,
                        size: 34,
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: 'Ceritakan pengalamanmu (opsional)'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kirim Ulasan'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Batal'),
              ),
            ],
          ),
        ),
      ),
    );

    if (saved != true) return;
    try {
      await _service.addReview(Review(
        bookingId: b.id!,
        rating: rating,
        comment: commentController.text.trim().isEmpty
            ? null
            : commentController.text.trim(),
      ));
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Terima kasih atas ulasannya! 🐾')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal mengirim: ${_friendlyError(e)}')));
      }
    }
  }

  /// Teks jadwal di kartu: rentang menginap untuk hotel, tanggal + jam slot
  /// untuk layanan biasa.
  String _scheduleText(Booking b) {
    if (b.isStay) return b.stayLabel ?? 'Jadwal tidak tersedia';
    if (b.slotDate == null) return 'Jadwal tidak tersedia';
    return '${b.slotDate!.day} ${_months[b.slotDate!.month - 1]} ${b.slotDate!.year}'
        '${b.slotRangeLabel != null ? ' • ${b.slotRangeLabel}' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Riwayat Booking')),
      body: FutureBuilder<List<Booking>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.receipt_long_rounded,
                          size: 40, color: AppColors.primary),
                    ),
                    const SizedBox(height: 20),
                    Text('Belum ada riwayat booking',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Booking layanan petshop akan muncul\ndi sini',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _load(),
            child: ListView.builder(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                20 + MediaQuery.of(context).padding.bottom,
              ),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final b = list[i];
                final color = _statusColor(b.status);
                return Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.dotInactive
                        .withValues(alpha: 0.5)),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: color.withValues(alpha: 0.4),
                                    width: 2),
                              ),
                              child: CircleAvatar(
                                radius: 20,
                                backgroundColor: AppColors.primarySoft,
                                backgroundImage: b.catPhotoUrl != null
                                    ? NetworkImage(b.catPhotoUrl!)
                                    : null,
                                child: b.catPhotoUrl == null
                                    ? const Icon(Icons.pets,
                                        size: 18, color: AppColors.primary)
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(b.serviceName ?? 'Layanan',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14)),
                                  Text(
                                    '${b.petshopName ?? 'Petshop'} • ${b.catName ?? 'Kucing'}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(_statusIcon(b),
                                      size: 12, color: color),
                                  const SizedBox(width: 4),
                                  Text(
                                    b.statusLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Icon(
                                b.isStay
                                    ? Icons.hotel_rounded
                                    : Icons.event_outlined,
                                size: 14,
                                color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _scheduleText(b),
                                style: Theme.of(context).textTheme.bodyMedium,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (b.queueNumber != null && !b.isStay)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Antrian #${b.queueNumber}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        // Booking menginap: perkiraan total (harga x malam).
                        if (b.isStay && b.estimatedTotal != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.payments_outlined,
                                  size: 14, color: AppColors.textSecondary),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Perkiraan total ${formatRupiah(b.estimatedTotal!)} • bayar langsung ke mitra',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ],
                        // Posisi antrean hanya untuk layanan berslot.
                        if (!b.isStay &&
                            (b.status == 'menunggu' ||
                                b.status == 'dikonfirmasi')) ...[
                          const SizedBox(height: 8),
                          FutureBuilder<int?>(
                            future: _service.getQueuePosition(b.id!),
                            builder: (context, snap) {
                              final pos = snap.data;
                              if (pos == null) return const SizedBox.shrink();
                              return Row(
                                children: [
                                  const Icon(Icons.groups_rounded,
                                      size: 14,
                                      color: AppColors.textSecondary),
                                  const SizedBox(width: 6),
                                  Text(
                                    pos <= 1
                                        ? 'Kamu berikutnya'
                                        : 'Urutan ke-$pos',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w600),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                        if (b.status == 'kedaluwarsa') ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 1),
                                child: Icon(Icons.info_outline_rounded,
                                    size: 14,
                                    color: AppColors.textSecondary),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  b.isStay
                                      ? 'Kedaluwarsa: tidak dikonfirmasi mitra sampai waktu check-in.'
                                      : 'Kedaluwarsa: tidak diproses petshop sampai jadwalnya berakhir.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (b.notes != null && b.notes!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Catatan: ${b.notes}',
                              style:
                                  Theme.of(context).textTheme.bodyMedium),
                        ],
                        if (b.canCancel || b.canReview) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: b.canReview
                                ? ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                    onPressed: () => _review(b),
                                    icon: const Icon(Icons.star_rounded,
                                        size: 18),
                                    label: const Text('Beri Ulasan'),
                                  )
                                : OutlinedButton.icon(
                                    onPressed: () => _cancel(b),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.danger,
                                      side: const BorderSide(
                                          color: AppColors.danger),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                    icon: const Icon(
                                        Icons.close_rounded, size: 18),
                                    label: const Text('Batalkan Booking'),
                                  ),
                          ),
                        ],
                        if (b.status == 'selesai' && b.hasReview) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.check_circle_rounded,
                                  size: 14, color: AppColors.success),
                              const SizedBox(width: 6),
                              Text('Sudah diulas',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}