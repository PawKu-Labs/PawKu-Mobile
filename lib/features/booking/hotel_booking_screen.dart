import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Booking menginap untuk Mitra PAW_HOTEL: pilih kucing, tanggal check-in dan
/// check-out, lalu kirim. Tidak memakai slot jadwal seperti layanan lain.
///
/// Check-in pukul 14.00 dan check-out pukul 12.00 WIB. Harga layanan dihitung
/// per malam. Pengecekan kamar penuh dan tanggal lampau dilakukan database.
class HotelBookingScreen extends StatefulWidget {
  final Petshop petshop;
  final PetshopService service;
  const HotelBookingScreen(
      {super.key, required this.petshop, required this.service});

  @override
  State<HotelBookingScreen> createState() => _HotelBookingScreenState();
}

class _HotelBookingScreenState extends State<HotelBookingScreen> {
  static const _maxNights = 30;
  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  final _bookingService = BookingService();
  final _catService = CatService();
  final _notesController = TextEditingController();

  late Future<List<Cat>> _catsFuture;
  Cat? _selectedCat;
  DateTimeRange? _range;
  bool _checkingRooms = false;
  ({int capacity, int remaining})? _rooms;
  bool _submitting = false;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  @override
  void initState() {
    super.initState();
    _catsFuture = _catService.getMyCats();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  int get _nights => _range == null
      ? 0
      : _range!.end.difference(_range!.start).inDays;

  String _fmt(DateTime d) =>
      '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

  Future<void> _pickRange() async {
    final now = ServiceSlot.nowWib;
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
      initialDateRange: _range,
      helpText: 'PILIH TANGGAL MENGINAP',
      saveText: 'Pilih',
    );
    if (picked == null) return;

    final nights = picked.end.difference(picked.start).inDays;
    if (nights < 1) {
      _snack('Pilih minimal 1 malam: tanggal check-out harus setelah check-in.');
      return;
    }
    if (nights > _maxNights) {
      _snack('Maksimal $_maxNights malam per booking.');
      return;
    }
    setState(() {
      _range = picked;
      _rooms = null;
    });
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    final r = _range;
    if (r == null) return;
    setState(() => _checkingRooms = true);
    final res = await _bookingService.getRoomAvailability(
      serviceId: widget.service.id,
      checkInDate: r.start,
      checkOutDate: r.end,
    );
    if (!mounted || _range != r) return;
    setState(() {
      _rooms = res;
      _checkingRooms = false;
    });
  }

  bool get _canSubmit =>
      !_submitting &&
      _selectedCat != null &&
      _range != null &&
      !(_rooms != null && _rooms!.remaining <= 0);

  Future<void> _submit() async {
    final cat = _selectedCat;
    final r = _range;
    if (cat == null || r == null) return;

    setState(() => _submitting = true);
    try {
      await _bookingService.createHotelBooking(
        serviceId: widget.service.id,
        catId: cat.id!,
        checkInDate: r.start,
        checkOutDate: r.end,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.check_circle_rounded,
              size: 48, color: _info.color),
          title: const Text('Booking terkirim'),
          content: const Text(
              'Menunggu konfirmasi dari mitra. Pantau statusnya di Riwayat '
              'Booking. Kalau belum direspons sampai waktu check-in, booking '
              'otomatis kedaluwarsa.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Oke')),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      // Pesan dari trigger database (kamar penuh, tanggal lampau, dsb.)
      _snack(e.message);
      _loadRooms();
    } catch (e) {
      _snack('Gagal mengirim booking: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final s = widget.service;
    final total = s.price * _nights;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Booking Menginap')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            // ---- Ringkasan layanan ----
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: info.soft,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: Icon(info.icon, color: info.color, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(widget.petshop.name,
                            style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 4),
                        Text('${s.priceLabel} / malam',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: info.color)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // ---- Pilih kucing ----
            const _Label(icon: Icons.pets_rounded, text: 'Kucing yang menginap'),
            const SizedBox(height: 10),
            FutureBuilder<List<Cat>>(
              future: _catsFuture,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final cats = snap.data ?? const <Cat>[];
                if (cats.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Column(
                      children: [
                        Text('Kamu belum punya kucing terdaftar.',
                            style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () async {
                            await Navigator.of(context).push(MaterialPageRoute(
                                builder: (_) => const CatListScreen()));
                            if (mounted) {
                              setState(() =>
                                  _catsFuture = _catService.getMyCats());
                            }
                          },
                          child: const Text('Tambah kucing'),
                        ),
                      ],
                    ),
                  );
                }
                return SizedBox(
                  height: 96,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final cat = cats[i];
                      final selected = _selectedCat?.id == cat.id;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedCat = cat),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 84,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 10),
                          decoration: BoxDecoration(
                            color: selected
                                ? info.color.withValues(alpha: 0.12)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: selected
                                  ? info.color
                                  : AppColors.dotInactive,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: AppColors.primarySoft,
                                backgroundImage: cat.photoUrl != null
                                    ? NetworkImage(cat.photoUrl!)
                                    : null,
                                child: cat.photoUrl == null
                                    ? const Icon(Icons.pets,
                                        size: 18, color: AppColors.primary)
                                    : null,
                              ),
                              const SizedBox(height: 6),
                              Text(cat.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  )),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 22),

            // ---- Tanggal ----
            const _Label(
                icon: Icons.date_range_rounded, text: 'Tanggal menginap'),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickRange,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _range == null ? AppColors.dotInactive : info.color,
                    width: _range == null ? 1 : 1.6,
                  ),
                ),
                child: _range == null
                    ? Row(
                        children: [
                          Icon(Icons.calendar_month_rounded,
                              color: info.color),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text('Pilih tanggal check-in & check-out',
                                style: TextStyle(
                                    fontSize: 14,
                                    color: AppColors.textSecondary)),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondary),
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: _DateBlock(
                              caption: 'Check-in • 14.00',
                              value: _fmt(_range!.start),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: info.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('$_nights malam',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: info.color)),
                          ),
                          Expanded(
                            child: _DateBlock(
                              caption: 'Check-out • 12.00',
                              value: _fmt(_range!.end),
                              alignEnd: true,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            if (_range != null) ...[
              const SizedBox(height: 10),
              _RoomStatus(
                loading: _checkingRooms,
                rooms: _rooms,
              ),
            ],
            const SizedBox(height: 22),

            // ---- Catatan ----
            const _Label(
                icon: Icons.edit_note_rounded, text: 'Catatan (opsional)'),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText: 'Mis. alergi makanan, kebiasaan, obat yang dibawa',
              ),
            ),
            const SizedBox(height: 14),

            // ---- Ringkasan harga ----
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _nights > 0
                            ? '${s.priceLabel} × $_nights malam'
                            : '${s.priceLabel} / malam',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      Text(
                        _nights > 0 ? formatRupiah(total) : '-',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Perkiraan total',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(
                        _nights > 0 ? formatRupiah(total) : '-',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            color: info.color),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Pembayaran dilakukan langsung ke mitra. Harga bisa '
                      'berbeda kalau mitra menambah layanan lain.',
                      style: TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: info.color),
            onPressed: _canSubmit ? _submit : null,
            child: _submitting
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Text(_selectedCat == null
                    ? 'Pilih kucing dulu'
                    : _range == null
                        ? 'Pilih tanggal dulu'
                        : 'Kirim Booking'),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Label({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}

class _DateBlock extends StatelessWidget {
  final String caption;
  final String value;
  final bool alignEnd;
  const _DateBlock(
      {required this.caption, required this.value, this.alignEnd = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(caption,
            style: const TextStyle(
                fontSize: 11, color: AppColors.textSecondary)),
        const SizedBox(height: 3),
        Text(value,
            style:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
      ],
    );
  }
}

class _RoomStatus extends StatelessWidget {
  final bool loading;
  final ({int capacity, int remaining})? rooms;
  const _RoomStatus({required this.loading, required this.rooms});

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Row(
        children: [
          SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 8),
          Text('Mengecek ketersediaan kamar...',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ],
      );
    }
    // Gagal mengecek: jangan menghalangi, database yang memutuskan saat kirim.
    if (rooms == null) return const SizedBox.shrink();

    final full = rooms!.remaining <= 0;
    final color = full
        ? AppColors.danger
        : rooms!.remaining <= 2
            ? AppColors.warning
            : AppColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(full ? Icons.block_rounded : Icons.meeting_room_outlined,
              size: 17, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              full
                  ? 'Kamar penuh di tanggal ini. Coba tanggal lain.'
                  : 'Sisa ${rooms!.remaining} kamar di tanggal ini',
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w700, color: color),
            ),
          ),
        ],
      ),
    );
  }
}