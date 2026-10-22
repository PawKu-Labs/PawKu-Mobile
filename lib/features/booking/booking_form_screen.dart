import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// FR-18, FR-19, FR-20: pilih kucing (boleh lebih dari satu), pilih jadwal,
/// tambah catatan, dapat nomor antrian. Tiap kucing mendapat booking dan
/// nomor antrian sendiri, dibuat sekaligus dalam satu transaksi.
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
  static const _maxCats = 5;

  final _bookingService = BookingService();
  final _catService = CatService();
  final _notesController = TextEditingController();

  late Future<_FormData> _future;
  List<Cat> _cats = const [];
  final Set<String> _selectedCatIds = {};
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
    _cats = cats;
    // Kucing pertama dipilih otomatis (sama seperti sebelumnya).
    if (cats.isNotEmpty && _selectedCatIds.isEmpty && cats.first.id != null) {
      _selectedCatIds.add(cats.first.id!);
    }
    return _FormData(cats: cats, slots: slots);
  }

  String _dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  int get _catCount => _selectedCatIds.length;

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Pesan error yang ramah: untuk error dari database (mis. kuota penuh,
  /// jadwal ditutup) tampilkan pesannya saja, bukan teks mentah
  /// "PostgrestException(message: ...)".
  String _friendlyError(Object e) {
    if (e is PostgrestException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  void _toggleCat(Cat c) {
    final id = c.id;
    if (id == null) return;

    if (_selectedCatIds.contains(id)) {
      setState(() => _selectedCatIds.remove(id));
      return;
    }
    if (_selectedCatIds.length >= _maxCats) {
      _snack('Maksimal $_maxCats kucing per pesanan.');
      return;
    }
    final slot = _selectedSlot;
    if (slot != null && _selectedCatIds.length >= slot.remaining) {
      _snack('Jadwal ini tinggal ${slot.remaining} tempat.');
      return;
    }
    setState(() => _selectedCatIds.add(id));
  }

  Future<void> _submit() async {
    if (_catCount == 0) {
      _snack('Pilih kucing dulu ya');
      return;
    }
    if (_selectedSlot == null) {
      _snack('Pilih jadwal dulu ya');
      return;
    }

    final slot = _selectedSlot!;
    // Urutan kucing mengikuti urutan di layar.
    final ids = _cats
        .where((c) => c.id != null && _selectedCatIds.contains(c.id))
        .map((c) => c.id!)
        .toList();

    setState(() => _isSubmitting = true);
    try {
      final tickets = await _bookingService.createBookings(
        catIds: ids,
        slotId: slot.id,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (!mounted) return;
      await _showSuccessDialog(tickets, slot);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Booking gagal: ${_friendlyError(e)}'),
            duration: const Duration(seconds: 6),
          ),
        );
        // Jadwal bisa saja baru penuh/ditutup -> muat ulang daftar jadwal
        setState(() {
          _selectedSlot = null;
          _future = _fetch();
        });
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showSuccessDialog(
      List<BookingTicket> tickets, ServiceSlot slot) async {
    final multi = tickets.length > 1;
    final single = tickets.isNotEmpty ? tickets.first : null;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        // Putih solid, tanpa tint bawaan Material supaya tidak "semu"
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding:
            const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Ikon centang beranimasi
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.6, end: 1.0),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (_, value, child) =>
                      Transform.scale(scale: value, child: child),
                  child: Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.success.withValues(alpha: 0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.check_rounded,
                          size: 38, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Booking Berhasil!',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                multi
                    ? 'Pesananmu sudah tercatat. Tunjukkan nomor antrian '
                        'masing-masing kucing saat tiba.'
                    : 'Pesananmu sudah tercatat. Tunjukkan nomor antrian ini saat tiba.',
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),

              // Satu kucing: nomor antrian besar seperti biasa.
              if (!multi && single?.queueNumber != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'NOMOR ANTRIAN',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '#${single!.queueNumber}',
                        style: const TextStyle(
                          fontSize: 46,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Beberapa kucing: daftar nama kucing + nomor antriannya.
              if (multi) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.success.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NOMOR ANTRIAN TIAP KUCING',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.0,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final t in tickets)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              const Icon(Icons.pets_rounded,
                                  size: 16, color: AppColors.success),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  t.catName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppColors.success,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  t.queueNumber != null
                                      ? 'Antrian #${t.queueNumber}'
                                      : 'Antrian -',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Rincian booking
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  children: [
                    _DialogInfoRow(
                      icon: Icons.content_cut_rounded,
                      label: 'Layanan',
                      value: widget.service.name,
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _DialogInfoRow(
                      icon: Icons.storefront_rounded,
                      label: 'Tempat',
                      value: widget.petshop.name,
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _DialogInfoRow(
                      icon: Icons.event_rounded,
                      label: 'Tanggal',
                      value: _dateLabel(slot.date),
                    ),
                    Divider(height: 1, color: AppColors.divider),
                    _DialogInfoRow(
                      icon: Icons.schedule_rounded,
                      label: 'Jam datang',
                      value: slot.rangeLabel,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Status
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.hourglass_top_rounded,
                        size: 18, color: AppColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Menunggu konfirmasi petshop. Datang di rentang jam tersebut ya.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Selesai',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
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
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.pets,
                          size: 40, color: AppColors.primary),
                    ),
                    const SizedBox(height: 20),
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

          // Kelompokkan jadwal per tanggal
          final grouped = <String, List<ServiceSlot>>{};
          for (final s in data.slots) {
            final key = '${s.date.year}-${s.date.month}-${s.date.day}';
            grouped.putIfAbsent(key, () => []).add(s);
          }

          final total = widget.service.price * _catCount;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              28 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              // ---- Hero ringkasan layanan ----
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: [
                      AppColors.primary,
                      AppColors.primary.withValues(alpha: 0.78),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      right: -18,
                      top: -18,
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 20,
                      bottom: -26,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.content_cut,
                                  color: Colors.white, size: 18),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                widget.service.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.petshop.name,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${widget.service.priceLabel} / kucing',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ---- Pilih kucing (boleh lebih dari satu) ----
              _SectionTitle(icon: Icons.pets_rounded, label: 'Pilih Kucing'),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      'Boleh pilih lebih dari satu. Tiap kucing mendapat nomor '
                      'antrian sendiri.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontSize: 12),
                    ),
                  ),
                  if (_catCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text('$_catCount dipilih',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              ...data.cats.map((c) {
                final selected = _selectedCatIds.contains(c.id);
                return GestureDetector(
                  onTap: () => _toggleCat(c),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primarySoft
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected
                            ? AppColors.primary
                            : AppColors.dotInactive,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(selected ? 2 : 0),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(
                                    color: AppColors.primary, width: 2)
                                : null,
                          ),
                          child: CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primarySoft,
                            backgroundImage: c.photoUrl != null
                                ? NetworkImage(c.photoUrl!)
                                : null,
                            child: c.photoUrl == null
                                ? const Icon(Icons.pets,
                                    size: 18, color: AppColors.primary)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14)),
                              const SizedBox(height: 2),
                              Text(
                                '${c.breed ?? 'Ras tidak diketahui'} • ${c.ageLabel}',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        AnimatedScale(
                          duration: const Duration(milliseconds: 180),
                          scale: selected ? 1 : 0,
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check_rounded,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 18),

              _SectionTitle(
                  icon: Icons.event_available_rounded,
                  label: 'Pilih Jadwal'),
              const SizedBox(height: 10),
              if (data.slots.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.dotInactive),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppColors.dotInactive.withValues(alpha: 0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.event_busy,
                            size: 30, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Belum ada jadwal tersedia',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Petshop belum membuka jadwal untuk layanan ini,\natau jadwal hari ini sudah ditutup.',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                )
              else ...[
                Text(
                  'Datang di rentang jam yang dipilih. Urutan dilayani mengikuti nomor antrian.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                ...grouped.entries.map((entry) {
                  final first = entry.value.first.date;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8, top: 4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            _dateLabel(first),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: entry.value.map((slot) {
                          final selected = _selectedSlot?.id == slot.id;
                          // Tidak cukup untuk jumlah kucing yang dipilih.
                          final tooFew =
                              !slot.isFull && slot.remaining < _catCount;
                          final disabled = slot.isFull || tooFew;
                          return GestureDetector(
                            onTap: disabled
                                ? () {
                                    if (tooFew) {
                                      _snack(
                                          'Jadwal ini tinggal ${slot.remaining} tempat, '
                                          'kamu memilih $_catCount kucing.');
                                    }
                                  }
                                : () => setState(() => _selectedSlot = slot),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(
                                color: disabled
                                    ? AppColors.dotInactive
                                        .withValues(alpha: 0.3)
                                    : selected
                                        ? AppColors.primary
                                        : AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                                boxShadow: selected
                                    ? [
                                        BoxShadow(
                                          color: AppColors.primary
                                              .withValues(alpha: 0.3),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    slot.rangeLabel,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      color: disabled
                                          ? AppColors.textSecondary
                                          : selected
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    slot.isFull
                                        ? 'Penuh'
                                        : tooFew
                                            ? 'sisa ${slot.remaining} • kurang'
                                            : slot.isRunning
                                                ? 'Sedang buka • sisa ${slot.remaining}'
                                                : 'sisa ${slot.remaining}',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: disabled
                                          ? AppColors.textSecondary
                                          : selected
                                              ? Colors.white70
                                              : AppColors.primary,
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
              ],
              const SizedBox(height: 8),

              _SectionTitle(
                  icon: Icons.edit_note_rounded, label: 'Catatan / Keluhan'),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.dotInactive),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: TextField(
                  controller: _notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText:
                        'Contoh: bulu gimbal di bagian punggung, agak galak kalau dipegang',
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // ---- Ringkasan harga ----
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.dotInactive),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _catCount > 0
                                ? '${widget.service.priceLabel} × $_catCount kucing'
                                : '${widget.service.priceLabel} / kucing',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Text(
                          _catCount > 0 ? formatRupiah(total) : '-',
                          style:
                              const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const Divider(height: 22),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Perkiraan total',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                        Text(
                          _catCount > 0 ? formatRupiah(total) : '-',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              color: AppColors.primary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Pembayaran dilakukan langsung ke petshop.',
                        style: TextStyle(
                            fontSize: 11.5, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: (_isSubmitting ||
                          data.slots.isEmpty ||
                          _catCount == 0 ||
                          _selectedSlot == null)
                      ? null
                      : _submit,
                  icon: _isSubmitting
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_outline, size: 20),
                  label: Text(_isSubmitting
                      ? 'Memproses...'
                      : _catCount > 1
                          ? 'Konfirmasi Booking ($_catCount kucing)'
                          : 'Konfirmasi Booking'),
                ),
              ),
              const SizedBox(height: 20),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String label;
  const _SectionTitle({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.headlineSmall),
        ),
      ],
    );
  }
}

/// Satu baris rincian di dialog sukses: ikon + label di kiri, nilai di kanan.
class _DialogInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DialogInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 17, color: AppColors.textSecondary),
          ),
          const SizedBox(width: 12),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormData {
  final List<Cat> cats;
  final List<ServiceSlot> slots;
  _FormData({required this.cats, required this.slots});
}