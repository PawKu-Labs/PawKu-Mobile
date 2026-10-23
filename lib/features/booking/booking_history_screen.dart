import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// FR-21, FR-22: riwayat booking + beri rating & ulasan.
/// Booking layanan biasa menampilkan jadwal slot dan antrean; booking hotel
/// (menginap) menampilkan tanggal check-in/check-out dan perkiraan total.
///
/// Ada pencarian (layanan / petshop / kucing / catatan), filter status, dan
/// filter rentang tanggal. Semua filter dijalankan di aplikasi dari daftar
/// yang sudah dimuat, jadi tidak ada panggilan database tambahan.
class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  final _service = BookingService();
  final _searchController = TextEditingController();
  late Future<List<Booking>> _future;

  // ----- Filter -----
  String _statusFilter = 'all'; // all | aktif | selesai | batal
  DateTimeRange? _range;

  /// Posisi antrean di-cache supaya mengetik/mengganti filter tidak
  /// memanggil ulang database untuk tiap kartu.
  final Map<String, Future<int?>> _queueFutures = {};

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const _statusGroups = [
    ('all', 'Semua', Icons.apps_rounded),
    ('aktif', 'Aktif', Icons.autorenew_rounded),
    ('selesai', 'Selesai', Icons.check_circle_outline_rounded),
    ('batal', 'Batal/Ditolak', Icons.cancel_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _queueFutures.clear();
      _future = _service.getMyBookings();
    });
  }

  /// Untuk error dari database tampilkan pesannya saja, bukan teks mentah
  /// "PostgrestException(message: ...)".
  String _friendlyError(Object e) {
    if (e is PostgrestException) return e.message;
    return e.toString().replaceFirst('Exception: ', '');
  }

  /// Warna status sama dengan dashboard mitra dan Beranda.
  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.statusPending;
      case 'dikonfirmasi':
        return AppColors.statusConfirmed;
      case 'dilayani':
        return AppColors.statusInService;
      case 'selesai':
        return AppColors.statusDone;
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

  // ---------------------------------------------------------------
  // Filter
  // ---------------------------------------------------------------
  /// Tanggal acuan sebuah booking: tanggal slot untuk layanan biasa,
  /// tanggal check-in untuk hotel, lalu tanggal dibuat sebagai cadangan.
  /// Dibaca lewat `dynamic` dengan try/catch supaya tidak error kalau nama
  /// field di booking_models.dart berbeda; ganti dengan field aslinya kalau
  /// ada yang tidak terbaca.
  DateTime? _bookingDate(Booking b) {
    if (b.slotDate != null) return b.slotDate;
    try {
      final d = (b as dynamic).checkInAt;
      if (d is DateTime) return d.toLocal();
    } catch (_) {}
    try {
      final d = (b as dynamic).createdAt;
      if (d is DateTime) return d.toLocal();
    } catch (_) {}
    return null;
  }

  bool _matchStatus(Booking b) {
    switch (_statusFilter) {
      case 'aktif':
        return const ['menunggu', 'dikonfirmasi', 'dilayani']
            .contains(b.status);
      case 'selesai':
        return b.status == 'selesai';
      case 'batal':
        return const ['dibatalkan', 'ditolak', 'kedaluwarsa']
            .contains(b.status);
      default:
        return true;
    }
  }

  bool _matchQuery(Booking b) {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    final haystack = [
      b.serviceName,
      b.petshopName,
      b.catName,
      b.notes,
    ].whereType<String>().join(' ').toLowerCase();
    return haystack.contains(q);
  }

  bool _matchRange(Booking b) {
    final r = _range;
    if (r == null) return true;
    final d = _bookingDate(b);
    if (d == null) return false;
    final day = DateTime(d.year, d.month, d.day);
    final start = DateTime(r.start.year, r.start.month, r.start.day);
    final end = DateTime(r.end.year, r.end.month, r.end.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  List<Booking> _applyFilters(List<Booking> all) => all
      .where((b) => _matchStatus(b) && _matchQuery(b) && _matchRange(b))
      .toList();

  bool get _hasFilters =>
      _statusFilter != 'all' ||
      _range != null ||
      _searchController.text.trim().isNotEmpty;

  void _resetFilters() {
    setState(() {
      _statusFilter = 'all';
      _range = null;
      _searchController.clear();
    });
  }

  String _fmtDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  String _rangeLabel(DateTimeRange r) {
    final sameYear = r.start.year == r.end.year;
    final start = sameYear
        ? _fmtDay(r.start)
        : '${_fmtDay(r.start)} ${r.start.year}';
    return '$start – ${_fmtDay(r.end)} ${r.end.year}';
  }

  Future<void> _openRangeMenu() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        Widget option(String key, IconData icon, String label) => ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: AppColors.primary),
              ),
              title: Text(label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  )),
              onTap: () => Navigator.pop(ctx, key),
            );

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.dotInactive,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Filter tanggal',
                      style: Theme.of(ctx).textTheme.headlineSmall),
                ),
              ),
              option('7', Icons.today_rounded, '7 hari terakhir'),
              option('30', Icons.date_range_rounded, '30 hari terakhir'),
              option('month', Icons.calendar_month_rounded, 'Bulan ini'),
              option('custom', Icons.edit_calendar_rounded,
                  'Pilih tanggal sendiri'),
              if (_range != null)
                option('clear', Icons.close_rounded, 'Hapus filter tanggal'),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;

    switch (choice) {
      case '7':
        setState(() => _range = DateTimeRange(
            start: today.subtract(const Duration(days: 6)), end: today));
        break;
      case '30':
        setState(() => _range = DateTimeRange(
            start: today.subtract(const Duration(days: 29)), end: today));
        break;
      case 'month':
        setState(() => _range = DateTimeRange(
            start: DateTime(today.year, today.month, 1),
            end: DateTime(today.year, today.month + 1, 0)));
        break;
      case 'clear':
        setState(() => _range = null);
        break;
      case 'custom':
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(today.year - 2),
          lastDate: DateTime(today.year + 2),
          initialDateRange: _range,
          helpText: 'Pilih rentang tanggal',
          saveText: 'Terapkan',
        );
        if (picked != null && mounted) setState(() => _range = picked);
        break;
    }
  }

  // ---------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------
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
                style: TextStyle(color: AppColors.danger)),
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
                  color: AppColors.warningSoft,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (i) => IconButton(
                      onPressed: () => setSheet(() => rating = i + 1),
                      icon: Icon(
                        i < rating
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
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

  // ---------------------------------------------------------------
  // UI: filter
  // ---------------------------------------------------------------
  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
          ),
          filled: true,
          fillColor: AppColors.surface,
          hintText: 'Cari layanan, petshop, atau kucing',
          prefixIcon: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.search_rounded,
                size: 18, color: AppColors.primary),
          ),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildFilterRow() {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // Filter tanggal
          _FilterChip(
            label: _range == null ? 'Semua tanggal' : _rangeLabel(_range!),
            icon: Icons.calendar_month_rounded,
            selected: _range != null,
            onTap: _openRangeMenu,
            onClear: _range == null ? null : () => setState(() => _range = null),
          ),
          // Filter status
          for (final g in _statusGroups)
            _FilterChip(
              label: g.$2,
              icon: g.$3,
              selected: _statusFilter == g.$1,
              onTap: () => setState(() => _statusFilter = g.$1),
            ),
        ],
      ),
    );
  }

  /// Tampilan "tidak ada hasil". Dibungkus SingleChildScrollView supaya tidak
  /// overflow saat keyboard terbuka: tinggi area daftar mengecil, dan kolom
  /// ini sekarang bisa digulir alih-alih meluap.
  Widget _buildNoResult() {
    return Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.search_off_rounded,
                  size: 38, color: AppColors.primary),
            ),
            const SizedBox(height: 18),
            Text('Tidak ada booking yang cocok',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Coba ubah kata kunci, status, atau rentang tanggal',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyAll() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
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

  // ---------------------------------------------------------------
  // UI: kartu booking
  // ---------------------------------------------------------------
  Widget _buildCard(Booking b) {
    final color = _statusColor(b.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.06),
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
                        color: color.withValues(alpha: 0.4), width: 2),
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.serviceName ?? 'Layanan',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          )),
                      Text(
                        '${b.petshopName ?? 'Petshop'} • ${b.catName ?? 'Kucing'}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_statusIcon(b), size: 12, color: color),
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
                Icon(b.isStay ? Icons.hotel_rounded : Icons.event_outlined,
                    size: 14, color: AppColors.textSecondary),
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
            // Posisi antrean hanya untuk layanan berslot.
            if (!b.isStay &&
                (b.status == 'menunggu' || b.status == 'dikonfirmasi')) ...[
              const SizedBox(height: 8),
              FutureBuilder<int?>(
                future: _queueFutures.putIfAbsent(
                    b.id!, () => _service.getQueuePosition(b.id!)),
                builder: (context, snap) {
                  final pos = snap.data;
                  if (pos == null) return const SizedBox.shrink();
                  return Row(
                    children: [
                      const Icon(Icons.groups_rounded,
                          size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        pos <= 1 ? 'Kamu berikutnya' : 'Urutan ke-$pos',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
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
                        size: 14, color: AppColors.textSecondary),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      b.isStay
                          ? 'Kedaluwarsa: tidak dikonfirmasi mitra sampai waktu check-in.'
                          : 'Kedaluwarsa: tidak diproses petshop sampai jadwalnya berakhir.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ],
            if (b.notes != null && b.notes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Catatan: ${b.notes}',
                  style: Theme.of(context).textTheme.bodyMedium),
            ],
            if (b.canCancel || b.canReview) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: b.canReview
                    ? ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _review(b),
                        icon: const Icon(Icons.star_rounded, size: 18),
                        label: const Text('Beri Ulasan'),
                      )
                    : OutlinedButton.icon(
                        onPressed: () => _cancel(b),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.danger,
                          side: const BorderSide(color: AppColors.danger),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.close_rounded, size: 18),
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
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Riwayat Booking')),
      body: FutureBuilder<List<Booking>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: PawLoader(size: 28));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final all = snapshot.data ?? [];
          if (all.isEmpty) return _buildEmptyAll();

          final list = _applyFilters(all);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Column(
                  children: [
                    _buildSearchField(),
                    const SizedBox(height: 10),
                    _buildFilterRow(),
                    if (_hasFilters)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${list.length} dari ${all.length} booking',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                            TextButton(
                              onPressed: _resetFilters,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                              ),
                              child: const Text('Hapus filter'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? _buildNoResult()
                    : RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: () async => _load(),
                        child: ListView.builder(
                          padding: EdgeInsets.fromLTRB(
                            20,
                            14,
                            20,
                            20 + MediaQuery.of(context).padding.bottom,
                          ),
                          itemCount: list.length,
                          itemBuilder: (context, i) => _buildCard(list[i]),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Chip filter: oranye saat aktif, putih saat tidak. [onClear] menampilkan
/// tombol silang kecil (dipakai chip tanggal).
class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _FilterChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.only(left: 14, right: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 16,
                  color: selected ? Colors.white : AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
              if (onClear != null) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: onClear,
                  child: const Icon(Icons.close_rounded,
                      size: 15, color: Colors.white),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}