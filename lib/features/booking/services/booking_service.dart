import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

/// Satu tiket hasil booking: satu kucing = satu booking = satu nomor antrian.
/// Dikembalikan oleh [BookingService.createBookings].
class BookingTicket {
  final String bookingId;
  final String catId;
  final String catName;
  final int? queueNumber;

  BookingTicket({
    required this.bookingId,
    required this.catId,
    required this.catName,
    this.queueNumber,
  });

  factory BookingTicket.fromRow(Map<String, dynamic> row) => BookingTicket(
        bookingId: row['r_booking_id'] as String,
        catId: row['r_cat_id'] as String,
        catName: (row['r_cat_name'] as String?) ?? 'Kucing',
        queueNumber: row['r_queue_number'] as int?,
      );
}

class BookingService {
  // ---------- MITRA / PETSHOP (FR-16, FR-17) ----------
  /// Hanya Mitra berstatus 'approved' yang muncul (FR-27).
  ///
  /// Membaca tabel `mitras` langsung (bukan view lama `petshops`), karena
  /// view itu tidak punya kolom mitra_type dan rules_text -- tanpa dua
  /// kolom itu, jenis Mitra dan aturannya tidak bisa tampil di detail.
  Future<List<Petshop>> searchPetshops({String? keyword}) async {
    var query = supabase.from('mitras').select().eq('status', 'approved');
    if (keyword != null && keyword.trim().isNotEmpty) {
      final k = keyword.trim();
      query = query.or('name.ilike.%$k%,address.ilike.%$k%');
    }
    final res = await query.order('name');
    return (res as List)
        .map((e) => Petshop.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PetshopService>> getServices(String petshopId) async {
    final res = await supabase
        .from('mitra_services')
        .select()
        .eq('mitra_id', petshopId)
        .eq('is_active', true)
        .order('price');
    return (res as List)
        .map((e) => PetshopService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Jam operasional buat ditampilkan di halaman detail.
  Future<List<OperatingHour>> getOperatingHours(String petshopId) async {
    final res = await supabase
        .from('mitra_operating_hours')
        .select()
        .eq('mitra_id', petshopId)
        .order('day_of_week');
    return (res as List)
        .map((e) => OperatingHour.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Rata-rata rating sebuah Mitra, dihitung on-the-fly dari tabel reviews
  /// (sengaja tidak disimpan sebagai kolom -- hindari data ganda).
  ///
  /// Lewat RPC get_petshop_rating (fungsi security definer), bukan select
  /// biasa -- kalau select nested join ke tabel bookings, RLS bikin
  /// hasilnya kosong buat orang yang bukan pemilik booking atau mitra
  /// toko, padahal rating harusnya kelihatan buat siapa aja.
  Future<({double? avg, int count})> getPetshopRating(String petshopId) async {
    final res = await supabase
        .rpc('get_petshop_rating', params: {'p_petshop_id': petshopId});
    final list = res as List;
    if (list.isEmpty) return (avg: null, count: 0);
    final row = list.first as Map<String, dynamic>;
    final avg = row['avg_rating'] as num?;
    return (avg: avg?.toDouble(), count: row['review_count'] as int? ?? 0);
  }

  /// Daftar ulasan lengkap (bukan cuma rata-rata kayak getPetshopRating)
  /// -- dipakai buat nampilin komentar & nama pengulas di halaman detail
  /// (FR-17), biar calon pelanggan bisa baca ulasan orang lain sebelum
  /// booking. Sama kayak getPetshopRating, lewat RPC biar publik buat
  /// siapa aja, bukan cuma pemilik booking/mitra toko.
  Future<List<PetshopReview>> getPetshopReviews(String petshopId) async {
    final res = await supabase
        .rpc('get_petshop_reviews', params: {'p_petshop_id': petshopId});
    return (res as List)
        .map((e) => PetshopReview.fromRow(e as Map<String, dynamic>))
        .toList();
  }

  // ---------- JADWAL / SLOT (FR-18) ----------
  /// Jadwal yang masih bisa dipesan: is_active = true dan belum lewat
  /// jam selesai (jam WIB, sama dengan acuan trigger handle_booking_insert
  /// di database). Jadwal yang SEDANG BERJALAN (sudah lewat jam mulai,
  /// belum jam selesai) tetap tampil, karena pemilik kucing boleh memesan
  /// selama jadwal masih terbuka. Pengecekan final tetap di database;
  /// filter di sini cuma supaya user tidak melihat jadwal yang pasti
  /// ditolak.
  ///
  /// Sisa kuota dihitung lewat RPC get_slot_availability (security
  /// definer), BUKAN query manual ke tabel bookings kayak sebelumnya --
  /// query manual itu kena RLS, jadi orang yang bukan pemilik booking
  /// cuma lihat booking miliknya sendiri pas ngitung "sudah dibooking
  /// berapa", hasilnya sisa kuota kelihatan lebih banyak dari yang
  /// sebenarnya (bug "sisa 1 padahal udah penuh").
  Future<List<ServiceSlot>> getAvailableSlots(String serviceId) async {
    final today = ServiceSlot.nowWib.toIso8601String().split('T').first;

    final res = await supabase
        .from('service_slots')
        .select()
        .eq('service_id', serviceId)
        .eq('is_active', true)
        .gte('date', today)
        .order('date')
        .order('start_time');

    final slots = <ServiceSlot>[];
    for (final row in (res as List)) {
      final map = row as Map<String, dynamic>;

      // Lewati jadwal yang sudah lewat jam selesai (belum perlu hitung
      // ketersediaan, jadi hemat 1 panggilan RPC per jadwal).
      if (ServiceSlot.fromJson(map).isClosed) continue;

      final avail = await supabase.rpc('get_slot_availability',
          params: {'p_slot_id': map['id'] as String});
      final availList = avail as List;
      final bookedCount = availList.isNotEmpty
          ? (availList.first as Map<String, dynamic>)['booked_count']
              as int? ??
              0
          : 0;
      slots.add(ServiceSlot.fromJson(map, bookedCount: bookedCount));
    }
    return slots;
  }

  // ---------- BOOKING (FR-18 s.d. FR-21) ----------
  /// Nomor antrian & pengecekan kapasitas/jam sekarang sepenuhnya
  /// ditangani 1 trigger terkunci di database (handle_booking_insert),
  /// jadi dua orang yang memesan bersamaan tidak akan dapat nomor
  /// kembar atau berdua lolos padahal slotnya cuma sisa 1. Kolom mitra_id
  /// dan service_id juga diisi trigger itu dari slot.
  Future<Booking> createBooking({
    required String slotId,
    required String catId,
    String? notes,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');

    final res = await supabase
        .from('bookings')
        .insert({
          'slot_id': slotId,
          'cat_id': catId,
          'owner_id': userId,
          'notes': notes,
        })
        .select()
        .single();
    return Booking.fromJoinedJson(res);
  }

  /// Booking untuk SATU ATAU BEBERAPA kucing sekaligus. Tiap kucing
  /// mendapat booking dan nomor antrian sendiri. Semua dibuat dalam satu
  /// transaksi di database (fungsi create_bookings): kalau salah satu
  /// gagal (kuota kurang, kucing sudah punya booking hotel di tanggal itu,
  /// dst.), SEMUA dibatalkan dan pesan error dari database dilempar sebagai
  /// PostgrestException.
  ///
  /// Jalur jadwal : isi [slotId].
  /// Jalur hotel  : isi [serviceId], [checkInDate], [checkOutDate]
  ///                (dan sebaiknya [checkinTime] / [checkoutTime] layanan).
  Future<List<BookingTicket>> createBookings({
    required List<String> catIds,
    String? slotId,
    String? serviceId,
    DateTime? checkInDate,
    DateTime? checkOutDate,
    String? checkinTime,
    String? checkoutTime,
    String? notes,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');

    final res = await supabase.rpc('create_bookings', params: {
      'p_cat_ids': catIds,
      'p_slot_id': slotId,
      'p_service_id': serviceId,
      'p_check_in': checkInDate == null
          ? null
          : stayCheckInIso(checkInDate, checkinTime ?? '14:00:00'),
      'p_check_out': checkOutDate == null
          ? null
          : stayCheckOutIso(checkOutDate, checkoutTime ?? '12:00:00'),
      'p_notes': notes,
    });
    return (res as List)
        .map((e) => BookingTicket.fromRow(e as Map<String, dynamic>))
        .toList();
  }

  /// bookings sudah punya mitra_id dan service_id sendiri, jadi layanan
  /// dan nama Mitra diambil langsung, tidak lewat join berlapis via slot.
  Future<List<Booking>> getMyBookings() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];
    final res = await supabase
        .from('bookings')
        .select('*, cats(name, photo_url), reviews(id), '
            'mitra_services(name, price), mitras(name), '
            'service_slots(date, start_time, end_time)')
        .eq('owner_id', userId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => Booking.fromJoinedJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Booking?> getLatestBooking() async {
    final list = await getMyBookings();
    return list.isEmpty ? null : list.first;
  }

  /// Trigger guard_booking_update di database cuma ngizinin pemilik
  /// kucing mengubah status menunggu -> dibatalkan (dijaga di sisi
  /// database, bukan cuma di app ini).
  Future<void> cancelBooking(String bookingId) async {
    await supabase
        .from('bookings')
        .update({'status': 'dibatalkan'}).eq('id', bookingId);
  }

  /// Posisi antrian real-time (bukan nomor tiket yang tetap) -- dihitung
  /// dari jumlah booking yang masih berjalan di slot yang sama dengan
  /// nomor tiket lebih kecil atau sama. Cuma pemilik booking yang bisa
  /// lihat posisi miliknya sendiri (dijaga di fungsi RPC-nya).
  Future<int?> getQueuePosition(String bookingId) async {
    final res = await supabase
        .rpc('get_queue_position', params: {'p_booking_id': bookingId});
    return res as int?;
  }

  // ---------- BOOKING MENGINAP / HOTEL ----------
  static String _two(int n) => n.toString().padLeft(2, '0');

  /// "HH:mm" atau "HH:mm:ss" -> "HH:mm:00".
  static String _hms(String t) {
    final p = t.split(':');
    final h = p.isNotEmpty ? p[0].padLeft(2, '0') : '00';
    final m = p.length > 1 ? p[1].padLeft(2, '0') : '00';
    return '$h:$m:00';
  }

  /// Check-in dan check-out memakai jam yang diatur Mitra pada layanan
  /// (bawaan 14.00 dan 12.00 WIB), dengan offset eksplisit supaya tidak
  /// tergantung zona waktu HP. Dengan bawaan itu, tamu yang check-out
  /// siang bisa digantikan check-in sore di hari yang sama tanpa dianggap
  /// bentrok.
  static String stayCheckInIso(DateTime d, [String time = '14:00:00']) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}T${_hms(time)}+07:00';
  static String stayCheckOutIso(DateTime d, [String time = '12:00:00']) =>
      '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}T${_hms(time)}+07:00';

  /// Booking tanpa slot untuk layanan menginap (satu kucing). Untuk
  /// beberapa kucing sekaligus pakai [createBookings]. mitra_id, status
  /// awal, dan pengecekan kamar penuh / tanggal lampau ditangani trigger
  /// handle_booking_insert di database.
  Future<Booking> createHotelBooking({
    required String serviceId,
    required String catId,
    required DateTime checkInDate,
    required DateTime checkOutDate,
    String? checkinTime,
    String? checkoutTime,
    String? notes,
  }) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');

    final res = await supabase
        .from('bookings')
        .insert({
          'service_id': serviceId,
          'cat_id': catId,
          'owner_id': userId,
          'check_in_at': stayCheckInIso(checkInDate, checkinTime ?? '14:00:00'),
          'check_out_at':
              stayCheckOutIso(checkOutDate, checkoutTime ?? '12:00:00'),
          'notes': notes,
        })
        .select()
        .single();
    return Booking.fromJoinedJson(res);
  }

  /// Sisa TEMPAT KUCING untuk rentang tanggal (RPC get_room_availability).
  /// Kuota = jumlah kamar x kucing per kamar, jadi `capacity` dan
  /// `remaining` dihitung per kucing. Mengembalikan null kalau
  /// gagal/tidak tersedia, supaya form tetap bisa dipakai (pengecekan
  /// final tetap di database saat booking).
  Future<({int capacity, int remaining})?> getRoomAvailability({
    required String serviceId,
    required DateTime checkInDate,
    required DateTime checkOutDate,
    String? checkinTime,
    String? checkoutTime,
  }) async {
    try {
      final res = await supabase.rpc('get_room_availability', params: {
        'p_service_id': serviceId,
        'p_check_in': stayCheckInIso(checkInDate, checkinTime ?? '14:00:00'),
        'p_check_out':
            stayCheckOutIso(checkOutDate, checkoutTime ?? '12:00:00'),
      });
      final list = res as List;
      if (list.isEmpty) return null;
      final row = list.first as Map<String, dynamic>;
      return (
        capacity: row['room_capacity'] as int? ?? 0,
        remaining: row['room_remaining'] as int? ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  // ---------- ULASAN (FR-22) ----------
  Future<void> addReview(Review review) async {
    await supabase.from('reviews').insert(review.toJson());
  }
}