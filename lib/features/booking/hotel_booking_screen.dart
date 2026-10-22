import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Booking menginap untuk Mitra PAW_HOTEL: lihat info kamar, pilih satu atau
/// beberapa kucing, pilih tanggal check-in dan check-out, lalu kirim.
///
/// Tiap kucing mendapat booking dan nomor antrian sendiri (dibuat sekaligus
/// dalam satu transaksi di database). Jam check-in dan check-out mengikuti
/// pengaturan Mitra pada layanan. Harga dihitung per kucing per malam.
/// Pengecekan tempat penuh dan tanggal lampau dilakukan database.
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
  static const _maxCats = 5;
  static const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  final _bookingService = BookingService();
  final _catService = CatService();
  final _notesController = TextEditingController();

  late Future<List<Cat>> _catsFuture;
  List<Cat> _cats = const [];
  final Set<String> _selectedCatIds = {};

  DateTimeRange? _range;
  bool _checkingSpots = false;
  ({int capacity, int remaining})? _spots;
  bool _submitting = false;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);
  PetshopService get _s => widget.service;

  @override
  void initState() {
    super.initState();
    _catsFuture = _fetchCats();
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<List<Cat>> _fetchCats() async {
    final cats = await _catService.getMyCats();
    _cats = cats;
    // Kalau cuma punya satu kucing, langsung dipilih.
    if (cats.length == 1 && _selectedCatIds.isEmpty && cats.first.id != null) {
      _selectedCatIds.add(cats.first.id!);
    }
    return cats;
  }

  int get _nights =>
      _range == null ? 0 : _range!.end.difference(_range!.start).inDays;

  int get _catCount => _selectedCatIds.length;

  String _fmt(DateTime d) =>
      '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

  // ------------------------------------------------------------------
  // Aksi
  // ------------------------------------------------------------------
  void _toggleCat(Cat cat) {
    final id = cat.id;
    if (id == null) return;

    if (_selectedCatIds.contains(id)) {
      setState(() => _selectedCatIds.remove(id));
      return;
    }
    if (_selectedCatIds.length >= _maxCats) {
      _snack('Maksimal $_maxCats kucing per pesanan.');
      return;
    }
    final left = _spots?.remaining;
    if (left != null && _selectedCatIds.length >= left) {
      _snack('Tempat tersisa hanya $left di tanggal ini.');
      return;
    }
    setState(() => _selectedCatIds.add(id));
  }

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
      _spots = null;
    });
    _loadSpots();
  }

  Future<void> _loadSpots() async {
    final r = _range;
    if (r == null) return;
    setState(() => _checkingSpots = true);
    final res = await _bookingService.getRoomAvailability(
      serviceId: _s.id,
      checkInDate: r.start,
      checkOutDate: r.end,
      checkinTime: _s.checkinTime,
      checkoutTime: _s.checkoutTime,
    );
    if (!mounted || _range != r) return;
    setState(() {
      _spots = res;
      _checkingSpots = false;
    });
  }

  bool get _countFits {
    final left = _spots?.remaining;
    return left == null || _catCount <= left;
  }

  bool get _canSubmit =>
      !_submitting &&
      _catCount > 0 &&
      _range != null &&
      _countFits &&
      !(_spots != null && _spots!.remaining <= 0);

  Future<void> _submit() async {
    final r = _range;
    if (_catCount == 0 || r == null) return;

    // Urutan kucing mengikuti urutan di layar.
    final ids = _cats
        .where((c) => c.id != null && _selectedCatIds.contains(c.id))
        .map((c) => c.id!)
        .toList();

    setState(() => _submitting = true);
    try {
      final tickets = await _bookingService.createBookings(
        catIds: ids,
        serviceId: _s.id,
        checkInDate: r.start,
        checkOutDate: r.end,
        checkinTime: _s.checkinTime,
        checkoutTime: _s.checkoutTime,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
      );
      if (!mounted) return;
      await _showSuccess(tickets);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      // Pesan dari database (tempat penuh, tanggal lampau, kucing ganda, dst.)
      _snack(e.message);
      _loadSpots();
    } catch (e) {
      _snack('Gagal mengirim booking: $e');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showSuccess(List<BookingTicket> tickets) {
    final info = _info;
    final multi = tickets.length > 1;

    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.check_circle_rounded, size: 48, color: info.color),
        title: Text(multi
            ? '${tickets.length} booking terkirim'
            : 'Booking terkirim'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (multi) ...[
                const Text('Nomor antrian tiap kucing:',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 8),
                for (final t in tickets)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.pets_rounded, size: 16, color: info.color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(t.catName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 14)),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: info.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            t.queueNumber != null
                                ? 'Antrian #${t.queueNumber}'
                                : 'Antrian -',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: info.color),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
              ],
              Text(multi
                  ? 'Menunggu konfirmasi dari mitra untuk tiap kucing. Pantau '
                      'statusnya di Riwayat Booking. Kalau belum direspons '
                      'sampai waktu check-in, booking otomatis kedaluwarsa.'
                  : 'Menunggu konfirmasi dari mitra. Pantau statusnya di '
                      'Riwayat Booking. Kalau belum direspons sampai waktu '
                      'check-in, booking otomatis kedaluwarsa.'),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Oke')),
        ],
      ),
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final info = _info;
    final s = _s;
    final perCatTotal = s.price * _nights;
    final total = perCatTotal * _catCount;

    String buttonLabel;
    if (_catCount == 0) {
      buttonLabel = 'Pilih kucing dulu';
    } else if (_range == null) {
      buttonLabel = 'Pilih tanggal dulu';
    } else {
      buttonLabel =
          _catCount > 1 ? 'Kirim Booking ($_catCount kucing)' : 'Kirim Booking';
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Booking Menginap')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            // ---- Info layanan lengkap ----
            _ServiceInfoCard(
              mitraName: widget.petshop.name,
              service: s,
              info: info,
            ),
            const SizedBox(height: 22),

            // ---- Pilih kucing (boleh lebih dari satu) ----
            const _Label(icon: Icons.pets_rounded, text: 'Kucing yang menginap'),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    'Boleh pilih lebih dari satu. Tiap kucing mendapat booking '
                    'dan nomor antrian sendiri.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 12),
                  ),
                ),
                if (_catCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: info.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('$_catCount dipilih',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: info.color)),
                  ),
                ],
              ],
            ),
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
                              setState(() => _catsFuture = _fetchCats());
                            }
                          },
                          child: const Text('Tambah kucing'),
                        ),
                      ],
                    ),
                  );
                }
                return SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: cats.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final cat = cats[i];
                      final selected = _selectedCatIds.contains(cat.id);
                      return GestureDetector(
                        onTap: () => _toggleCat(cat),
                        child: Stack(
                          children: [
                            AnimatedContainer(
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
                                            size: 18,
                                            color: AppColors.primary)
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
                            if (selected)
                              Positioned(
                                top: 6,
                                right: 6,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: info.color,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.check_rounded,
                                      size: 13, color: Colors.white),
                                ),
                              ),
                          ],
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
                              caption: 'Check-in • ${s.checkinLabel}',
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
                              caption: 'Check-out • ${s.checkoutLabel}',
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
              _SpotStatus(
                loading: _checkingSpots,
                spots: _spots,
                selectedCount: _catCount,
                structure: s.capacity == null
                    ? null
                    : '${s.capacity} kamar × ${s.catsPerRoom ?? 1} kucing',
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
                      Expanded(
                        child: Text(
                          _nights > 0 && _catCount > 0
                              ? '${s.priceLabel} × $_nights malam × $_catCount kucing'
                              : '${s.priceLabel} / kucing / malam',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _nights > 0 && _catCount > 0 ? formatRupiah(total) : '-',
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
                        _nights > 0 && _catCount > 0 ? formatRupiah(total) : '-',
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
                : Text(buttonLabel),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Komponen
// =====================================================================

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
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.headlineSmall),
        ),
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

/// Kartu info layanan: nama, kelas kamar, harga per kucing per malam,
/// susunan kamar, jam check-in/out, dan fasilitas.
class _ServiceInfoCard extends StatelessWidget {
  final String mitraName;
  final PetshopService service;
  final MitraTypeInfo info;

  const _ServiceInfoCard({
    required this.mitraName,
    required this.service,
    required this.info,
  });

  @override
  Widget build(BuildContext context) {
    final s = service;
    final cls = (s.roomClass ?? '').trim();
    final perRoom = s.catsPerRoom ?? 1;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: info.soft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(s.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                        if (cls.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: info.color,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(cls,
                                style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(mitraName,
                        style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text('${s.priceLabel} / kucing / malam',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: info.color)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (s.capacity != null)
                _InfoChip(
                  icon: Icons.meeting_room_outlined,
                  text: '${s.capacity} kamar × $perRoom kucing',
                ),
              _InfoChip(
                  icon: Icons.login_rounded,
                  text: 'Check-in ${s.checkinLabel}'),
              _InfoChip(
                  icon: Icons.logout_rounded,
                  text: 'Check-out ${s.checkoutLabel}'),
            ],
          ),
          if (perRoom > 1) ...[
            const SizedBox(height: 8),
            Text(
              'Satu kamar bisa dipakai hingga $perRoom kucing, termasuk '
              'bersama kucing dari pemilik lain.',
              style: const TextStyle(
                  fontSize: 11.5,
                  height: 1.4,
                  color: AppColors.textSecondary),
            ),
          ],
          if (s.facilities.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Fasilitas kamar',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in s.facilities)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded,
                            size: 14, color: info.color),
                        const SizedBox(width: 5),
                        Text(f,
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoChip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(text,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Sisa tempat kucing di tanggal yang dipilih.
class _SpotStatus extends StatelessWidget {
  final bool loading;
  final ({int capacity, int remaining})? spots;
  final int selectedCount;

  /// Mis. "3 kamar × 6 kucing"; null kalau jumlah kamar belum diatur.
  final String? structure;

  const _SpotStatus({
    required this.loading,
    required this.spots,
    required this.selectedCount,
    required this.structure,
  });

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
          Text('Mengecek ketersediaan tempat...',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ],
      );
    }
    // Gagal mengecek: jangan menghalangi, database yang memutuskan saat kirim.
    final sp = spots;
    if (sp == null) return const SizedBox.shrink();

    final full = sp.remaining <= 0;
    final tooMany = !full && selectedCount > sp.remaining;
    final color = (full || tooMany)
        ? AppColors.danger
        : sp.remaining <= 2
            ? AppColors.warning
            : AppColors.success;

    final String title;
    if (full) {
      title = 'Penuh di tanggal ini. Coba tanggal lain.';
    } else if (tooMany) {
      title = 'Kamu memilih $selectedCount kucing, tapi sisa tempat '
          'hanya ${sp.remaining}.';
    } else {
      title = 'Sisa ${sp.remaining} dari ${sp.capacity} tempat kucing '
          'di tanggal ini';
    }

    return Container(
      width: double.infinity,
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: color),
                ),
                if (structure != null && !full)
                  Text(
                    'Kapasitas: $structure',
                    style: TextStyle(
                        fontSize: 11,
                        color: color.withValues(alpha: 0.85)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}