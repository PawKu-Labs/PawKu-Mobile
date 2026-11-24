import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-24, FR-25: lihat & kelola booking/antrian masuk, ubah status.
/// Alur status: menunggu -> dikonfirmasi -> dilayani -> selesai,
/// atau menunggu/dikonfirmasi -> ditolak, dilayani -> dibatalkan,
/// menunggu -> dibatalkan (oleh pemilik kucing), dan kedaluwarsa
/// (otomatis oleh sistem kalau tidak direspons sampai jam slot lewat).
///
/// Warna aksen mengikuti jenis Mitra (kuning / pink / ungu / biru), sama
/// dengan kartu di tab Layanan.
class MitraBookingsTab extends StatefulWidget {
  final Petshop petshop;

  /// true = dibuka oleh ADMIN KLINIK (bisa terima/tolak, teruskan ke dokter,
  /// layani, selesai). Owner klinik (false) hanya memantau booking klinik.
  final bool clinicAdmin;
  const MitraBookingsTab({
    super.key,
    required this.petshop,
    this.clinicAdmin = false,
  });

  @override
  State<MitraBookingsTab> createState() => _MitraBookingsTabState();
}

/// Akun pemilik kucing yang membuat booking.
class _Owner {
  final String? name;
  final String? avatarUrl;
  const _Owner({this.name, this.avatarUrl});

  static String? _clean(dynamic v) {
    final s = (v as String?)?.trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  /// Mendukung baris hasil RPC (owner_name) maupun tabel profiles
  /// (full_name / username).
  factory _Owner.fromRow(Map<String, dynamic> row) {
    return _Owner(
      name: _clean(row['owner_name']) ??
          _clean(row['full_name']) ??
          _clean(row['username']),
      avatarUrl: _clean(row['avatar_url']),
    );
  }
}

class _MitraBookingsTabState extends State<MitraBookingsTab> {
  final _service = MitraService();
  late Future<List<Booking>> _future;
  String _filter = 'aktif'; // aktif / selesai / batal / semua

  /// id booking -> akun pemilik. Diisi setiap kali daftar booking dimuat.
  Map<String, _Owner> _owners = {};

  /// Dokter terverifikasi di klinik ini (hanya dimuat untuk admin klinik).
  List<ClinicDoctor> _doctors = [];

  bool get _isClinic =>
      '${widget.petshop.mitraType}'.toUpperCase() == 'PAW_HEALTH';
  bool get _clinicAdmin => widget.clinicAdmin;

  /// Owner klinik: hanya memantau, tombol aksi disembunyikan.
  bool get _viewOnly => _isClinic && !_clinicAdmin;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  static const _activeStatuses = ['menunggu', 'dikonfirmasi', 'dilayani'];
  static const _cancelledStatuses = ['dibatalkan', 'ditolak', 'kedaluwarsa'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  Future<List<Booking>> _fetch() async {
    final bookings =
        await _service.getIncomingBookingsWithStaff(widget.petshop.id);
    _owners = await _loadOwners(bookings);
    if (_clinicAdmin) {
      try {
        _doctors = await _service.getClinicDoctors(widget.petshop.id);
      } catch (_) {
        _doctors = [];
      }
    }
    return bookings;
  }

  /// Ambil nama akun pemilik tiap booking.
  ///
  /// 1) Lewat fungsi database `get_mitra_booking_owners` (disarankan, karena
  ///    RLS biasanya melarang Mitra membaca tabel profiles milik orang lain).
  /// 2) Kalau fungsi belum dibuat, coba baca tabel profiles langsung
  ///    (hanya berhasil kalau RLS mengizinkan).
  /// Kalau dua-duanya gagal, daftar tetap tampil tanpa nama akun.
  Future<Map<String, _Owner>> _loadOwners(List<Booking> list) async {
    final result = <String, _Owner>{};
    if (list.isEmpty) return result;

    try {
      final rows = await supabase.rpc(
        'get_mitra_booking_owners',
        params: {'p_mitra_id': widget.petshop.id},
      );
      for (final r in (rows as List)) {
        final m = r as Map<String, dynamic>;
        final owner = _Owner.fromRow(m);
        if (owner.name != null) result['${m['booking_id']}'] = owner;
      }
      if (result.isNotEmpty) return result;
    } catch (_) {
      // fungsi belum dibuat -> lanjut ke cara 2
    }

    try {
      final ownerIds = list.map((b) => b.ownerId).toSet().toList();
      final profiles = await supabase
          .from('profiles')
          .select('id, full_name, username, avatar_url')
          .inFilter('id', ownerIds);
      final byUser = <String, _Owner>{
        for (final p in profiles) '${p['id']}': _Owner.fromRow(p),
      };
      for (final b in list) {
        final owner = byUser[b.ownerId];
        if (owner != null && owner.name != null) result['${b.id}'] = owner;
      }
    } catch (_) {
      // Nama akun bersifat tambahan; abaikan kalau tidak bisa dibaca.
    }
    return result;
  }

  /// Warna status. "Dikonfirmasi" memakai warna jenis Mitra supaya
  /// halaman ini terasa menyatu dengan Paw Shop / Clinic / Hotel / Grooming.
  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.feeding;
      case 'dikonfirmasi':
        return _info.deep;
      case 'dilayani':
        return AppColors.bathing;
      case 'selesai':
        return AppColors.weightAccent;
      case 'kedaluwarsa':
        return AppColors.textSecondary;
      default: // dibatalkan, ditolak
        return AppColors.danger;
    }
  }

  /// Urutkan berdasarkan jam slot dulu (yang paling dekat di atas),
  /// baru nomor antrian kecil dulu -- bukan berdasarkan kapan
  /// booking-nya dibuat.
  List<Booking> _sorted(List<Booking> list) {
    final copy = [...list];
    copy.sort((a, b) {
      final da = a.slotDate ?? a.checkInDayWib;
      final db = b.slotDate ?? b.checkInDayWib;
      if (da != null && db != null) {
        final c = da.compareTo(db);
        if (c != 0) return c;
      }
      final c2 = (a.slotTime ?? '').compareTo(b.slotTime ?? '');
      if (c2 != 0) return c2;
      return (a.queueNumber ?? 0).compareTo(b.queueNumber ?? 0);
    });
    return copy;
  }

  String _dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  // ---------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------

  /// Dialog konfirmasi putih solid -- dipakai buat semua aksi penting,
  /// biar nggak ada yang langsung "nembak" begitu diklik.
  Future<bool> _confirm({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required String confirmLabel,
    Color? onColor,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(ctx)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(height: 1.4),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        foregroundColor: AppColors.textSecondary,
                        side: BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                        backgroundColor: color,
                        foregroundColor: onColor ?? Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(confirmLabel,
                          style:
                              const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result == true;
  }

  Future<void> _updateStatus(Booking b, String status) async {
    try {
      await _service.updateBookingStatus(b.id!, status);
      _load();
    } catch (e) {
      if (mounted) {
        _toast(MitraService.bookingErrorMessage(e));
      }
    }
  }

  /// Ringkasan booking untuk dialog: layanan, kucing, dan akun pemilik.
  String _who(Booking b) {
    final owner = _owners['${b.id}']?.name;
    final cat = b.catName ?? 'kucing';
    final base = b.isStay
        ? '${b.serviceName ?? 'Kamar'} untuk $cat'
        : '${b.serviceName ?? 'Layanan'} untuk $cat';
    final withOwner = owner != null ? '$base (akun $owner)' : base;
    return b.isStay
        ? '$withOwner, ${b.stayLabel ?? 'menginap'}'
        : '$withOwner, antrian #${b.queueNumber ?? '-'}';
  }

  Future<void> _onTerimaTap(Booking b) async {
    final info = _info;
    final ok = await _confirm(
      icon: Icons.check_circle_rounded,
      color: info.color,
      onColor: info.onColor,
      title: 'Terima Booking?',
      message: b.isStay
          ? '${_who(b)}, akan dikonfirmasi.'
          : '${_who(b)}, akan dikonfirmasi dan masuk antrian.',
      confirmLabel: 'Ya, Terima',
    );
    if (ok) await _updateStatus(b, 'dikonfirmasi');
  }

  Future<void> _onTolakTap(Booking b) async {
    final ok = await _confirm(
      icon: Icons.block_rounded,
      color: AppColors.danger,
      title: 'Tolak Booking?',
      message: '${_who(b)}, akan ditolak. Pemilik akan melihat status ini.',
      confirmLabel: 'Ya, Tolak',
    );
    if (ok) await _updateStatus(b, 'ditolak');
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Pilih dokter yang menangani booking (admin klinik), lalu konfirmasi.
  Future<void> _onAssignDoctorTap(Booking b) async {
    if (_doctors.isEmpty) {
      _toast(
          'Belum ada dokter terverifikasi di klinik ini. Hubungi owner klinik.');
      return;
    }
    final info = _info;
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Teruskan ke dokter',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final d in _doctors)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: info.soft,
                        child: Icon(Icons.medical_services_rounded,
                            size: 18, color: info.color),
                      ),
                      title: Text(d.name,
                          style:
                              const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: (d.specialization == null ||
                              d.specialization!.trim().isEmpty)
                          ? null
                          : Text(d.specialization!),
                      trailing: b.assignedDoctorId == d.id
                          ? Icon(Icons.check_circle_rounded, color: info.color)
                          : null,
                      onTap: () => Navigator.pop(ctx, d.id),
                    ),
                  if (b.hasDoctor)
                    ListTile(
                      leading: const Icon(Icons.person_off_rounded,
                          color: AppColors.danger),
                      title: const Text(
                        'Kosongkan dokter',
                        style: TextStyle(
                            color: AppColors.danger,
                            fontWeight: FontWeight.w700),
                      ),
                      onTap: () => Navigator.pop(ctx, ''),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;

    final doctor = picked.isEmpty
        ? null
        : _doctors.where((d) => d.id == picked).firstOrNull;
    final ok = await _confirm(
      icon: Icons.medical_services_rounded,
      color: info.color,
      onColor: info.onColor,
      title: doctor == null ? 'Kosongkan Dokter?' : 'Teruskan ke Dokter?',
      message: doctor == null
          ? '${_who(b)}, tidak akan punya dokter yang menangani.'
          : '${_who(b)}, akan ditangani ${doctor.name}.',
      confirmLabel: doctor == null ? 'Ya, Kosongkan' : 'Ya, Teruskan',
    );
    if (!ok) return;
    try {
      await _service.assignDoctor(b.id!, doctor?.id);
      _toast(doctor == null
          ? 'Pilihan dokter dikosongkan.'
          : 'Booking diteruskan ke ${doctor.name}.');
      _load();
    } catch (e) {
      _toast(MitraService.bookingErrorMessage(e,
          fallback: 'Gagal menugaskan dokter. Coba lagi.'));
    }
  }

  Future<void> _onAdvanceTap(Booking b) async {
    // Klinik: dokter wajib dipilih sebelum layani / selesai.
    if (_isClinic && !b.hasDoctor) {
      _toast('Pilih dokter terlebih dahulu sebelum booking dilayani.');
      return;
    }
    if (b.status == 'dikonfirmasi') {
      final ok = await _confirm(
        icon: b.isStay ? Icons.login_rounded : Icons.content_cut_rounded,
        color: AppColors.bathing,
        title: b.isStay ? 'Check-in Tamu?' : 'Mulai Layani?',
        message: b.isStay
            ? '${_who(b)}, akan ditandai sudah check-in dan menginap.'
            : '${_who(b)}, akan mulai dilayani.',
        confirmLabel: b.isStay ? 'Ya, Check-in' : 'Ya, Mulai',
      );
      if (ok) await _updateStatus(b, 'dilayani');
    } else if (b.status == 'dilayani') {
      final ok = await _confirm(
        icon: b.isStay ? Icons.logout_rounded : Icons.celebration_rounded,
        color: AppColors.weightAccent,
        title: b.isStay ? 'Check-out Tamu?' : 'Tandai Selesai?',
        message: b.isStay
            ? '${_who(b)}, akan ditandai sudah check-out.'
            : '${_who(b)}, akan ditandai selesai.',
        confirmLabel: b.isStay ? 'Ya, Check-out' : 'Ya, Selesai',
      );
      if (ok) await _updateStatus(b, 'selesai');
    }
  }

  /// Tombol batal di kartu -- targetnya beda tergantung tahap:
  /// masih dikonfirmasi (belum dilayani) dianggap "tolak", udah
  /// dilayani baru beneran "batalkan" (sesuai aturan di database).
  Future<void> _cancel(Booking b) async {
    final target = b.status == 'dilayani' ? 'dibatalkan' : 'ditolak';
    final isReject = target == 'ditolak';
    final ok = await _confirm(
      icon: Icons.cancel_rounded,
      color: AppColors.danger,
      title: isReject ? 'Tolak Booking?' : 'Batalkan Booking?',
      message: '${_who(b)}, akan ${isReject ? 'ditolak' : 'dibatalkan'}.',
      confirmLabel: isReject ? 'Ya, Tolak' : 'Ya, Batalkan',
    );
    if (ok) await _updateStatus(b, target);
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  Widget _buildCard(Booking b) {
    final color = _statusColor(b.status);
    final owner = _owners['${b.id}'];
    final date = b.slotDate != null ? _dateLabel(b.slotDate!) : null;
    final time = b.slotRangeLabel;

    return _BookingCard(
      booking: b,
      info: _info,
      color: color,
      owner: owner,
      dateLabel: date,
      timeLabel: time,
      onTolak: () => _onTolakTap(b),
      onTerima: () => _onTerimaTap(b),
      onAdvance: () => _onAdvanceTap(b),
      onCancel: () => _cancel(b),
      isClinic: _isClinic,
      clinicAdmin: _clinicAdmin,
      viewOnly: _viewOnly,
      onAssignDoctor: _clinicAdmin ? () => _onAssignDoctorTap(b) : null,
    );
  }

  Widget _buildEmpty() {
    final info = _info;
    String title;
    String subtitle;
    switch (_filter) {
      case 'aktif':
        title = 'Belum ada booking aktif';
        subtitle = 'Booking baru dari pemilik kucing akan muncul di sini.';
        break;
      case 'selesai':
        title = 'Belum ada booking selesai';
        subtitle = 'Booking yang sudah dilayani akan tercatat di sini.';
        break;
      case 'batal':
        title = 'Tidak ada booking dibatalkan';
        subtitle = 'Booking yang ditolak atau dibatalkan tampil di sini.';
        break;
      default:
        title = 'Belum ada booking';
        subtitle = 'Semua booking masuk akan tampil di sini.';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: info.soft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.inbox_rounded, size: 36, color: info.color),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;

    return FutureBuilder<List<Booking>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: PawLoader(size: 26, color: info.color));
        }
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }

        final all = _sorted(snapshot.data ?? []);
        final waiting = all.where((b) => b.status == 'menunggu').length;
        final confirmed = all.where((b) => b.status == 'dikonfirmasi').length;
        final serving = all.where((b) => b.status == 'dilayani').length;

        final activeCount =
            all.where((b) => _activeStatuses.contains(b.status)).length;
        final doneCount = all.where((b) => b.status == 'selesai').length;
        final cancelledCount =
            all.where((b) => _cancelledStatuses.contains(b.status)).length;

        List<Booking> list;
        switch (_filter) {
          case 'aktif':
            list = all.where((b) => _activeStatuses.contains(b.status)).toList();
            break;
          case 'selesai':
            list = all.where((b) => b.status == 'selesai').toList();
            break;
          case 'batal':
            list = all
                .where((b) => _cancelledStatuses.contains(b.status))
                .toList();
            break;
          default:
            list = all;
        }

        return RefreshIndicator(
          color: info.color,
          onRefresh: () async => _load(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            // Padding bawah ekstra supaya kartu terakhir tidak tertutup
            // navigasi bawah yang melayang.
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              // Ringkasan
              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: 'Menunggu',
                      count: waiting,
                      color: _statusColor('menunggu'),
                      icon: Icons.hourglass_top_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: 'Dikonfirmasi',
                      count: confirmed,
                      color: _statusColor('dikonfirmasi'),
                      icon: Icons.event_available_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      label: info.code == 'PAW_HOTEL' ? 'Menginap' : 'Dilayani',
                      count: serving,
                      color: _statusColor('dilayani'),
                      icon: info.code == 'PAW_HOTEL'
                          ? Icons.hotel_rounded
                          : Icons.content_cut_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Filter
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  children: [
                    _FilterChip(
                      label: 'Aktif',
                      count: activeCount,
                      selected: _filter == 'aktif',
                      info: info,
                      onTap: () => setState(() => _filter = 'aktif'),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Selesai',
                      count: doneCount,
                      selected: _filter == 'selesai',
                      info: info,
                      onTap: () => setState(() => _filter = 'selesai'),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Batal',
                      count: cancelledCount,
                      selected: _filter == 'batal',
                      info: info,
                      onTap: () => setState(() => _filter = 'batal'),
                    ),
                    const SizedBox(width: 8),
                    _FilterChip(
                      label: 'Semua',
                      count: all.length,
                      selected: _filter == 'semua',
                      info: info,
                      onTap: () => setState(() => _filter = 'semua'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (list.isEmpty) _buildEmpty() else ...list.map(_buildCard),
            ],
          ),
        );
      },
    );
  }
}

// ===================================================================
// Komponen
// ===================================================================

/// Kartu satu booking: nomor antrian, layanan, jadwal, kucing, akun
/// pemilik, catatan, dan tombol aksi sesuai status.
class _BookingCard extends StatelessWidget {
  final Booking booking;
  final MitraTypeInfo info;
  final Color color;
  final _Owner? owner;
  final String? dateLabel;
  final String? timeLabel;
  final VoidCallback onTolak;
  final VoidCallback onTerima;
  final VoidCallback onAdvance;
  final VoidCallback onCancel;

  /// Mode klinik: tampilkan dokter; [clinicAdmin] boleh meneruskan ke dokter,
  /// [viewOnly] (owner klinik) hanya memantau.
  final bool isClinic;
  final bool clinicAdmin;
  final bool viewOnly;
  final VoidCallback? onAssignDoctor;

  const _BookingCard({
    required this.booking,
    required this.info,
    required this.color,
    required this.owner,
    required this.dateLabel,
    required this.timeLabel,
    required this.onTolak,
    required this.onTerima,
    required this.onAdvance,
    required this.onCancel,
    this.isClinic = false,
    this.clinicAdmin = false,
    this.viewOnly = false,
    this.onAssignDoctor,
  });

  bool get _isActive =>
      booking.status == 'menunggu' ||
      booking.status == 'dikonfirmasi' ||
      booking.status == 'dilayani';

  /// "Rp 200.000" (hotel: "Rp 100.000 · 2 malam"). Admin klinik tidak melihat
  /// harga, sama seperti di web.
  String? _priceLabel() {
    if (clinicAdmin) return null;
    final total = booking.estimatedTotal;
    if (total == null) return null;
    final n = booking.nights ?? 1;
    return booking.isStay && n > 1
        ? '${formatRupiah(total)} · $n malam'
        : formatRupiah(total);
  }

  /// "16 Nov 14:30" (WIB) untuk waktu booking diterima.
  String? _confirmedAtLabel() {
    final t = booking.confirmedAt;
    if (t == null) return null;
    final w = t.toUtc().add(const Duration(hours: 7));
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    return '${w.day} ${months[w.month - 1]} ${two(w.hour)}:${two(w.minute)}';
  }

  /// Dokter yang melayani (klinik) dan admin yang menerima booking.
  List<Widget> _staffRows(BuildContext context) {
    final b = booking;
    final rows = <Widget>[];
    Widget gap() => const Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, color: AppColors.divider),
        );

    if (isClinic) {
      rows
        ..add(gap())
        ..add(_personRow(
          context: context,
          label: 'Dokter yang melayani',
          value: b.doctorName ?? 'Belum dipilih',
          placeholder: b.doctorName == null,
          avatar: CircleAvatar(
            radius: 19,
            backgroundColor: info.soft,
            child: Icon(Icons.medical_services_rounded,
                size: 17, color: info.color),
          ),
        ));
    }

    const accepted = ['dikonfirmasi', 'dilayani', 'selesai'];
    if (accepted.contains(b.status)) {
      final by = b.confirmedByName;
      final at = _confirmedAtLabel();
      rows
        ..add(gap())
        ..add(_personRow(
          context: context,
          label: 'Diterima oleh',
          value: by == null ? '-' : (at == null ? by : '$by · $at'),
          placeholder: by == null,
          avatar: CircleAvatar(
            radius: 19,
            backgroundColor: info.soft,
            child: Icon(Icons.how_to_reg_rounded, size: 17, color: info.deep),
          ),
        ));
    }
    return rows;
  }

  ButtonStyle _filled(Color c, {Color fg = Colors.white}) =>
      ElevatedButton.styleFrom(
        minimumSize: const Size(0, 46),
        backgroundColor: c,
        foregroundColor: fg,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );

  ButtonStyle _outlined(Color c) => OutlinedButton.styleFrom(
        minimumSize: const Size(0, 46),
        foregroundColor: c,
        side: BorderSide(color: c),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      );

  Widget _personRow({
    required BuildContext context,
    required String label,
    required String value,
    required Widget avatar,
    bool placeholder = false,
  }) {
    return Row(
      children: [
        avatar,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  )),
              const SizedBox(height: 1),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: placeholder ? FontWeight.w500 : FontWeight.w800,
                  fontStyle: placeholder ? FontStyle.italic : FontStyle.normal,
                  color: placeholder
                      ? AppColors.textSecondary
                      : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: info.soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: info.deep),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: info.deep,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final ownerName = owner?.name;
    final ownerAvatar = owner?.avatarUrl;
    final hasNotes = b.notes != null && b.notes!.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: info.color.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: info.color.withValues(alpha: 0.10),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Strip warna jenis usaha di atas kartu
            Container(
              height: 5,
              decoration: BoxDecoration(gradient: info.strongGradient),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header: nomor antrian / ikon inap, layanan, status
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: info.soft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: b.isStay
                            ? Icon(Icons.hotel_rounded,
                                size: 24, color: info.color)
                            : Text(
                                '#${b.queueNumber ?? '-'}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: info.deep,
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            b.serviceName ?? 'Layanan',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          b.statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Jadwal / periode menginap: baris sendiri di lebar penuh
                  // kartu supaya teks panjang tidak meluber.
                  if (dateLabel != null ||
                      timeLabel != null ||
                      _priceLabel() != null ||
                      (b.isStay && (b.stayLabel ?? '').isNotEmpty)) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (dateLabel != null)
                          _infoChip(Icons.event_rounded, dateLabel!),
                        if (timeLabel != null)
                          _infoChip(Icons.schedule_rounded, timeLabel!),
                        if (b.isStay && (b.stayLabel ?? '').isNotEmpty)
                          _infoChip(Icons.date_range_rounded, b.stayLabel!),
                        if (_priceLabel() != null)
                          _infoChip(Icons.payments_rounded, _priceLabel()!),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),

                  // Kucing & akun pemilik
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        _personRow(
                          context: context,
                          label: 'Kucing',
                          value: b.catName ?? 'Tanpa nama',
                          avatar: CircleAvatar(
                            radius: 19,
                            backgroundColor: info.soft,
                            backgroundImage: b.catPhotoUrl != null
                                ? NetworkImage(b.catPhotoUrl!)
                                : null,
                            child: b.catPhotoUrl == null
                                ? Icon(Icons.pets,
                                    size: 17, color: info.color)
                                : null,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: AppColors.divider),
                        ),
                        _personRow(
                          context: context,
                          label: 'Akun pemilik',
                          value: ownerName ?? 'Nama akun tidak tersedia',
                          placeholder: ownerName == null,
                          avatar: CircleAvatar(
                            radius: 19,
                            backgroundColor: info.soft,
                            backgroundImage: ownerAvatar != null
                                ? NetworkImage(ownerAvatar)
                                : null,
                            child: ownerAvatar == null
                                ? Icon(Icons.person_rounded,
                                    size: 19, color: info.deep)
                                : null,
                          ),
                        ),
                        ..._staffRows(context),
                      ],
                    ),
                  ),

                  // Catatan dari pemilik
                  if (hasNotes) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.feeding.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.sticky_note_2_rounded,
                              size: 16, color: AppColors.feeding),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Catatan pemilik',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.feeding,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  b.notes!.trim(),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(height: 1.4),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Admin klinik: teruskan booking ke dokter
                  if (clinicAdmin && _isActive) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: _outlined(info.deep),
                        onPressed: onAssignDoctor,
                        icon: const Icon(Icons.medical_services_rounded,
                            size: 18),
                        label: Text(
                          b.hasDoctor ? 'Ganti dokter' : 'Teruskan ke dokter',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (!b.hasDoctor && b.status != 'menunggu')
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Pilih dokter dulu sebelum mulai layani.',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.statusPending),
                        ),
                      ),
                  ],

                  // Aksi
                  if (viewOnly) ...[
                    if (_isActive) ...[
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: info.soft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'Booking klinik diproses oleh admin klinik. Kamu memantau di sini.',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: info.deep),
                        ),
                      ),
                    ],
                  ] else if (b.status == 'menunggu') ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: OutlinedButton(
                            style: _outlined(AppColors.danger),
                            onPressed: onTolak,
                            child: const Text('Tolak',
                                style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            style: _filled(info.color, fg: info.onColor),
                            onPressed: onTerima,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Terima',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ],
                    ),
                  ] else if (b.status == 'dikonfirmasi' ||
                      b.status == 'dilayani') ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: ElevatedButton.icon(
                            style: _filled(
                              b.status == 'dikonfirmasi'
                                  ? info.color
                                  : AppColors.weightAccent,
                              fg: b.status == 'dikonfirmasi'
                                  ? info.onColor
                                  : Colors.white,
                            ),
                            onPressed:
                                (isClinic && !b.hasDoctor) ? null : onAdvance,
                            icon: Icon(
                              b.status == 'dikonfirmasi'
                                  ? (b.isStay
                                      ? Icons.login_rounded
                                      : Icons.play_arrow_rounded)
                                  : (b.isStay
                                      ? Icons.logout_rounded
                                      : Icons.check_circle_rounded),
                              size: 20,
                            ),
                            label: Text(
                              b.status == 'dikonfirmasi'
                                  ? (b.isStay ? 'Check-in' : 'Mulai Layani')
                                  : (b.isStay ? 'Check-out' : 'Tandai Selesai'),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton(
                            style: _outlined(AppColors.danger),
                            onPressed: onCancel,
                            child: Text(
                              b.status == 'dilayani' ? 'Batalkan' : 'Tolak',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kotak ringkasan jumlah booking per status.
class _StatTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _StatTile({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const Spacer(),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final MitraTypeInfo info;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.info,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? info.onColor : AppColors.textSecondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? info.color : AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border:
              Border.all(color: selected ? info.color : AppColors.divider),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.35)
                    : info.soft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: selected ? info.onColor : info.deep,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}