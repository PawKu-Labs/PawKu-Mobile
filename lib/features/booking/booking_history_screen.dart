import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';

/// FR-21, FR-22: riwayat booking + beri rating & ulasan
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

  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.warning;
      case 'dilayani':
        return AppColors.primary;
      case 'selesai':
        return AppColors.success;
      case 'dibatalkan':
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
    }
  }

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal membatalkan: $e')));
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Beri Ulasan',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${b.serviceName ?? 'Layanan'} di ${b.petshopName ?? 'petshop'}',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  5,
                  (i) => IconButton(
                    onPressed: () => setSheet(() => rating = i + 1),
                    icon: Icon(
                      i < rating ? Icons.star : Icons.star_border,
                      size: 34,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentController,
                maxLines: 3,
                decoration: const InputDecoration(
                    hintText: 'Ceritakan pengalamanmu (opsional)'),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kirim Ulasan'),
              ),
              const SizedBox(height: 8),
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
          const SnackBar(content: Text('Terima kasih atas ulasannya!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal mengirim: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                    const Icon(Icons.receipt_long_outlined,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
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
              padding: const EdgeInsets.all(20),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final b = list[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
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
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: _statusColor(b.status)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                b.statusLabel,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _statusColor(b.status),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.event_outlined,
                                size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
                            Text(
                              b.slotDate != null
                                  ? '${b.slotDate!.day} ${_months[b.slotDate!.month - 1]} ${b.slotDate!.year}'
                                      '${b.slotTime != null ? ' • ${b.slotTime!.substring(0, 5)}' : ''}'
                                  : 'Jadwal tidak tersedia',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const Spacer(),
                            if (b.queueNumber != null)
                              Text(
                                'Antrian #${b.queueNumber}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                          ],
                        ),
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
                                ? ElevatedButton(
                                    onPressed: () => _review(b),
                                    child: const Text('Beri Ulasan'),
                                  )
                                : OutlinedButton(
                                    onPressed: () => _cancel(b),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.danger,
                                      side: const BorderSide(
                                          color: AppColors.danger),
                                    ),
                                    child: const Text('Batalkan Booking'),
                                  ),
                          ),
                        ],
                        if (b.status == 'selesai' && b.hasReview) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Icon(Icons.check_circle_outline,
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