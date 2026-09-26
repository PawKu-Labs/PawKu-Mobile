import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

/// Semua operasi sisi Mitra Petshop (FR-23 s.d. FR-26).
/// Sengaja dipisah dari BookingService supaya jelas: BookingService untuk
/// sudut pandang Pemilik Kucing (memesan), MitraService untuk sudut
/// pandang Petshop (mengelola).
class MitraService {
  Future<String?> get _uid async => supabase.auth.currentUser?.id;

  // ---------- PROFIL TOKO ----------
  /// Pakai order+limit (bukan .maybeSingle()) supaya kalau suatu saat
  /// ada >1 row toko buat 1 akun (misal sisa data testing/demo),
  /// app tetap jalan -- ambil yang paling baru, bukan malah error.
  Future<Petshop?> getMyPetshop() async {
    final uid = await _uid;
    if (uid == null) return null;
    final res = await supabase
        .from('petshops')
        .select()
        .eq('owner_id', uid)
        .order('created_at', ascending: false)
        .limit(1);
    final list = res as List;
    return list.isEmpty ? null : Petshop.fromJson(list.first as Map<String, dynamic>);
  }

  /// status default 'pending' -- lihat check constraint di database.
  /// Harus disetujui Admin dulu (FR-27) sebelum muncul di pencarian.
  Future<void> createPetshop({
    required String name,
    String? address,
    double? latitude,
    double? longitude,
    String? description,
  }) async {
    final uid = await _uid;
    if (uid == null) throw Exception('Belum login');
    await supabase.from('petshops').insert({
      'owner_id': uid,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'description': description,
      'status': 'pending',
    });
  }

  /// Versi lengkap buat wizard 3 step: sekalian WhatsApp, logo, galeri
  /// foto, dan jam operasional 7 hari. Mengembalikan id petshop baru.
  Future<String> createPetshopFull({
    required String name,
    required String phoneNumber,
    String? description,
    String? logoUrl,
    required List<String> galleryPhotoUrls,
    required String address,
    required double latitude,
    required double longitude,
    required List<OperatingHour> hours,
  }) async {
    final uid = await _uid;
    if (uid == null) throw Exception('Belum login');

    final res = await supabase
        .from('petshops')
        .insert({
          'owner_id': uid,
          'name': name,
          'phone_number': phoneNumber,
          'description': description,
          'logo_url': logoUrl,
          'gallery_photo_urls': galleryPhotoUrls,
          'address': address,
          'latitude': latitude,
          'longitude': longitude,
          'status': 'pending',
        })
        .select('id')
        .single();

    final petshopId = res['id'] as String;

    if (hours.isNotEmpty) {
      await supabase
          .from('petshop_operating_hours')
          .insert(hours.map((h) => h.toJson(petshopId)).toList());
    }

    return petshopId;
  }

  /// Upload 1 foto (logo atau galeri) ke bucket 'petshop-photos'.
  Future<String> uploadPetshopPhoto(String localPath, String fileName) async {
    final uid = await _uid;
    if (uid == null) throw Exception('Belum login');
    final path = '$uid/$fileName';
    await supabase.storage.from('petshop-photos').upload(
          path,
          File(localPath),
          fileOptions: FileOptions(upsert: true),
        );
    return supabase.storage.from('petshop-photos').getPublicUrl(path);
  }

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

  /// Timpa jam operasional lama dengan yang baru -- dipakai dari
  /// EditOperatingHoursScreen supaya mitra bisa update kapan aja,
  /// bukan cuma sekali pas wizard pendaftaran. Hapus-lalu-insert
  /// dipilih daripada upsert per-row karena lebih sederhana dan
  /// jumlah barisnya cuma 7 (satu per hari).
  Future<void> upsertOperatingHours(
      String petshopId, List<OperatingHour> hours) async {
    await supabase
        .from('petshop_operating_hours')
        .delete()
        .eq('petshop_id', petshopId);
    if (hours.isNotEmpty) {
      await supabase
          .from('petshop_operating_hours')
          .insert(hours.map((h) => h.toJson(petshopId)).toList());
    }
  }

  Future<void> updatePetshop(String id, Map<String, dynamic> fields) async {
    await supabase.from('petshops').update(fields).eq('id', id);
  }

  // ---------- LAYANAN (FR-23) ----------
  Future<List<PetshopService>> getMyServices(String petshopId) async {
    final res = await supabase
        .from('petshop_services')
        .select()
        .eq('petshop_id', petshopId)
        .order('created_at');
    return (res as List)
        .map((e) => PetshopService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> addService({
    required String petshopId,
    required String name,
    required double price,
    int? durationMinutes,
  }) async {
    await supabase.from('petshop_services').insert({
      'petshop_id': petshopId,
      'name': name,
      'price': price,
      'duration_minutes': durationMinutes,
    });
  }

  Future<void> toggleService(String id, bool isActive) async {
    await supabase
        .from('petshop_services')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteService(String id) async {
    await supabase.from('petshop_services').delete().eq('id', id);
  }

  // ---------- SLOT (FR-23) ----------
  Future<List<ServiceSlot>> getSlots(String serviceId) async {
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

  Future<void> addSlot({
    required String serviceId,
    required DateTime date,
    required String startTime, // "HH:mm:ss"
    int maxCapacity = 1,
  }) async {
    await supabase.from('service_slots').insert({
      'service_id': serviceId,
      'date': date.toIso8601String().split('T').first,
      'start_time': startTime,
      'max_capacity': maxCapacity,
    });
  }

  Future<void> deleteSlot(String id) async {
    await supabase.from('service_slots').delete().eq('id', id);
  }

  // ---------- BOOKING MASUK (FR-24, FR-25) ----------
  Future<List<Booking>> getIncomingBookings(String petshopId) async {
    final res = await supabase
        .from('bookings')
        .select('*, cats(name, photo_url), '
            'service_slots!inner(date, start_time, '
            'petshop_services!inner(name, petshop_id, petshops(name)))')
        .eq('service_slots.petshop_services.petshop_id', petshopId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => Booking.fromJoinedJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Alur status: menunggu -> dilayani -> selesai (atau dibatalkan)
  Future<void> updateBookingStatus(String bookingId, String status) async {
    await supabase.from('bookings').update({'status': status}).eq('id', bookingId);
  }

  // ---------- LAPORAN SEDERHANA (FR-26) ----------
  Future<MitraReport> getReport(String petshopId) async {
    final bookings = await getIncomingBookings(petshopId);
    final total = bookings.length;
    final selesai = bookings.where((b) => b.status == 'selesai').length;
    final menunggu = bookings.where((b) => b.status == 'menunggu').length;

    final perLayanan = <String, int>{};
    for (final b in bookings) {
      final name = b.serviceName ?? 'Tidak diketahui';
      perLayanan[name] = (perLayanan[name] ?? 0) + 1;
    }
    final sorted = perLayanan.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return MitraReport(
      totalBooking: total,
      selesai: selesai,
      menunggu: menunggu,
      layananTerlaris: sorted.isEmpty ? null : sorted.first.key,
      rincianPerLayanan: sorted,
    );
  }
}

class MitraReport {
  final int totalBooking;
  final int selesai;
  final int menunggu;
  final String? layananTerlaris;
  final List<MapEntry<String, int>> rincianPerLayanan;

  MitraReport({
    required this.totalBooking,
    required this.selesai,
    required this.menunggu,
    this.layananTerlaris,
    required this.rincianPerLayanan,
  });
}