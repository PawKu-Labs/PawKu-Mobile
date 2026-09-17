import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';

/// FR-18, FR-19, FR-20: pilih slot, tambah catatan, dapat nomor antrian
class BookingFormScreen extends StatefulWidget {
  final Petshop petshop;
  final PetshopService service;

  const BookingFormScreen({
    super.key,
    required this.petshop,
    required this.service,
  });

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _bookingService = BookingService();
  final _catService = CatService();
  final _notesController = TextEditingController();

  late Future<_FormData> _future;
  Cat? _selectedCat;
  ServiceSlot? _selectedSlot;
  bool _isSubmitting = false;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  void initState() {
    super.initState();
    _future = _fetch();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<_FormData> _fetch() async {
    final cats = await _catService.getMyCats();
    final slots = await _bookingService.getAvailableSlots(widget.service.id);
    if (cats.isNotEmpty) _selectedCat ??= cats.first;
    return _FormData(cats: cats, slots: slots);
  }

  Future<void> _submit() async {
    if (_selectedCat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih kucing dulu ya')),
      );
      return;
    }
    if (_selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih slot waktu dulu ya')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final booking = await _bookingService.createBooking(
        slotId: _selectedSlot!.id,
        catId: _selectedCat!.id!,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (!mounted) return;
      await _showSuccessDialog(booking.queueNumber);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Booking gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showSuccessDialog(int? queueNumber) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 30,
              backgroundColor: AppColors.primarySoft,
              child: Icon(Icons.check_circle,
                  size: 34, color: AppColors.success),
            ),
            const SizedBox(height: 16),
            Text('Booking Berhasil!',
                style: Theme.of(ctx).textTheme.headlineSmall),
            const SizedBox(height: 10),
            if (queueNumber != null) ...[
              Text('Nomor antrian kamu',
                  style: Theme.of(ctx).textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(
                '#$queueNumber',
                style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              '${widget.service.name} di ${widget.petshop.name}',
              style: Theme.of(ctx).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Oke'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Booking Layanan')),
      body: FutureBuilder<_FormData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final data = snapshot.data!;

          if (data.cats.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.pets,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
                    Text('Belum ada profil kucing',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Tambahkan profil kucing dulu sebelum\nmemesan layanan',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          // Kelompokkan slot per tanggal
          final grouped = <String, List<ServiceSlot>>{};
          for (final s in data.slots) {
            final key = '${s.date.year}-${s.date.month}-${s.date.day}';
            grouped.putIfAbsent(key, () => []).add(s);
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: AppColors.primarySoft,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.service.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 3),
                      Text(widget.petshop.name,
                          style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      Text(
                        widget.service.priceLabel,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              Text('Pilih Kucing',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              ...data.cats.map(
                (c) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: RadioListTile<String>(
                    value: c.id!,
                    groupValue: _selectedCat?.id,
                    activeColor: AppColors.primary,
                    onChanged: (_) => setState(() => _selectedCat = c),
                    title: Text(c.name,
                        style:
                            const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${c.breed ?? 'Ras tidak diketahui'} • ${c.ageLabel}'),
                    secondary: CircleAvatar(
                      backgroundColor: AppColors.primarySoft,
                      backgroundImage:
                          c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                      child: c.photoUrl == null
                          ? const Icon(Icons.pets,
                              size: 18, color: AppColors.primary)
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              Text('Pilih Slot Waktu',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (data.slots.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(Icons.event_busy,
                            size: 40, color: AppColors.dotInactive),
                        const SizedBox(height: 12),
                        Text(
                          'Belum ada slot tersedia',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Petshop belum membuka jadwal untuk\nlayanan ini',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...grouped.entries.map((entry) {
                  final first = entry.value.first.date;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, top: 4),
                        child: Text(
                          '${first.day} ${_months[first.month - 1]} ${first.year}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: entry.value.map((slot) {
                          final selected = _selectedSlot?.id == slot.id;
                          return GestureDetector(
                            onTap: slot.isFull
                                ? null
                                : () => setState(() => _selectedSlot = slot),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: slot.isFull
                                    ? AppColors.dotInactive
                                        .withValues(alpha: 0.35)
                                    : selected
                                        ? AppColors.primary
                                        : AppColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : AppColors.dotInactive,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    slot.timeLabel,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                      color: slot.isFull
                                          ? AppColors.textSecondary
                                          : selected
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    slot.isFull
                                        ? 'Penuh'
                                        : 'sisa ${slot.remaining}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: slot.isFull
                                          ? AppColors.textSecondary
                                          : selected
                                              ? Colors.white70
                                              : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                    ],
                  );
                }),
              const SizedBox(height: 8),

              Text('Catatan / Keluhan',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              TextField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Contoh: bulu gimbal di bagian punggung, agak galak kalau dipegang',
                ),
              ),
              const SizedBox(height: 24),

              ElevatedButton(
                onPressed:
                    (_isSubmitting || data.slots.isEmpty) ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Konfirmasi Booking'),
              ),
              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }
}

class _FormData {
  final List<Cat> cats;
  final List<ServiceSlot> slots;
  _FormData({required this.cats, required this.slots});
}