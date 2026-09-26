import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

class BookingService {
  // ---------- PETSHOP (FR-16, FR-17) ----------
  /// Hanya petshop berstatus 'approved' yang muncul (FR-27).
  Future<List<Petshop>> searchPetshops({String? keyword}) async {
    var query =
        supabase.from('petshops').select().eq('status', 'approved');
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
        .from('petshop_services')
        .select()
        .eq('petshop_id', petshopId)
        .eq('is_active', true)
        .order('price');
    return (res as List)
        .map((e) => PetshopService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Jam operasional buat ditampilkan di halaman detail petshop.
  Future<List<OperatingHour>> getOperatingHours(String petshopId) async {
    final res = await supabase
        .from('petshop_operating_hours')
        .select()
        .eq('petshop_id', petshopId)
        .order('day_of_week');
    return (res as List)
        .map((e) => OperatingHour.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Rata-rata rating sebuah petshop, dihitung on-the-fly dari tabel reviews
  /// (sengaja tidak disimpan sebagai kolom -- hindari data ganda).
  Future<({double? avg, int count})> getPetshopRating(String petshopId) async {
    final res = await supabase
        .from('reviews')
        .select('rating, bookings!inner(service_slots!inner('
            'petshop_services!inner(petshop_id)))')
        .eq('bookings.service_slots.petshop_services.petshop_id', petshopId);
    final list = res as List;
    if (list.isEmpty) return (avg: null, count: 0);
    final total = list.fold<int>(0, (sum, e) => sum + (e['rating'] as int));
    return (avg: total / list.length, count: list.length);
  }

  /// Daftar ulasan lengkap (bukan cuma rata-rata kayak getPetshopRating)
  /// -- dipakai buat nampilin komentar & nama pengulas di halaman detail
  /// petshop (FR-17), biar calon pelanggan bisa baca ulasan orang lain
  /// sebelum booking. Pola join sama persis kayak getPetshopRating,
  /// cuma nambah comment/created_at/nama kucing & layanan.
  Future<List<PetshopReview>> getPetshopReviews(String petshopId) async {
    final res = await supabase
        .from('reviews')
        .select('id, rating, comment, created_at, '
            'bookings!inner(cats(name), service_slots!inner('
            'petshop_services!inner(petshop_id, name)))')
        .eq('bookings.service_slots.petshop_services.petshop_id', petshopId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => PetshopReview.fromJoinedJson(e as Map<String, dynamic>))
        .toList();
  }

  // ---------- SLOT (FR-18) ----------
  /// Slot yang tanggalnya belum lewat, lengkap dengan jumlah booking aktif
  /// pada tiap slot supaya bisa ditandai penuh atau tidak.
  Future<List<ServiceSlot>> getAvailableSlots(String serviceId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final res = await supabase
        .from('service_slots')
        .select()
        .eq('service_id', serviceId)
        .gte('date', today)
        .order('date')
        .order('start_time');

    final slots = <ServiceSlot>[];
    for (final row in (res as List)) {
      final map = row as Map<String, dynamic>;
      final count = await supabase
          .from('bookings')
          .select('id')
          .eq('slot_id', map['id'] as String)
          .neq('status', 'dibatalkan')
          .count();
      slots.add(ServiceSlot.fromJson(map, bookedCount: count.count));
    }
    return slots;
  }

  // ---------- BOOKING (FR-18 s.d. FR-21) ----------
  /// Nomor antrian di-generate oleh trigger database, bukan di aplikasi,
  /// supaya dua orang yang memesan bersamaan tidak dapat nomor kembar.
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

  Future<List<Booking>> getMyBookings() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];
    final res = await supabase
        .from('bookings')
        .select('*, cats(name, photo_url), reviews(id), '
            'service_slots(date, start_time, '
            'petshop_services(name, petshops(name)))')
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

  Future<void> cancelBooking(String bookingId) async {
    await supabase
        .from('bookings')
        .update({'status': 'dibatalkan'}).eq('id', bookingId);
  }

  // ---------- ULASAN (FR-22) ----------
  Future<void> addReview(Review review) async {
    await supabase.from('reviews').insert(review.toJson());
  }
}