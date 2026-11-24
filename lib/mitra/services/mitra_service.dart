import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

/// Semua operasi sisi Mitra (FR-23 s.d. FR-26).
/// Sengaja dipisah dari BookingService supaya jelas: BookingService untuk
/// sudut pandang Pemilik Kucing (memesan), MitraService untuk sudut
/// pandang Mitra (mengelola).
class MitraService {
  Future<String?> get _uid async => supabase.auth.currentUser?.id;

  // ---------- PROFIL MITRA ----------
  /// Semua Mitra milik akun ini (satu akun boleh punya banyak), terbaru dulu.
  Future<List<Petshop>> getMyMitras() async {
    final uid = await _uid;
    if (uid == null) return [];
    final res = await supabase
        .from('mitras')
        .select()
        .eq('owner_id', uid)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => Petshop.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Satu Mitra berdasarkan id. RLS menentukan siapa yang boleh membacanya.
  /// Dipakai untuk menyegarkan dashboard tanpa bergantung pada "Mitra terbaru
  /// milik akun" (admin klinik bukan pemilik, dan pemilik bisa punya banyak Mitra).
  Future<Petshop?> getMitraById(String id) async {
    final res =
        await supabase.from('mitras').select().eq('id', id).maybeSingle();
    return res == null ? null : Petshop.fromJson(res);
  }

  /// Klinik (PAW_HEALTH, sudah disetujui) tempat akun ini terdaftar sebagai
  /// ADMIN KLINIK yang aktif. Kosong bila bukan admin klinik. Baris milik
  /// sendiri boleh dibaca lewat RLS mitra_members.
  Future<List<Petshop>> getMyClinicAdminships() async {
    final uid = await _uid;
    if (uid == null) return [];
    final res = await supabase
        .from('mitra_members')
        .select('mitras(*)')
        .eq('user_id', uid)
        .eq('member_role', 'admin_klinik')
        .eq('is_active', true);
    final clinics = <Petshop>[];
    for (final row in res as List) {
      final m = (row as Map<String, dynamic>)['mitras'];
      if (m is! Map<String, dynamic>) continue;
      final type = (m['mitra_type'] as String?)?.toUpperCase();
      if (m['status'] == 'approved' && type == 'PAW_HEALTH') {
        clinics.add(Petshop.fromJson(m));
      }
    }
    return clinics;
  }

  /// Dipertahankan untuk kode lama: Mitra terbaru milik akun ini.
  Future<Petshop?> getMyPetshop() async {
    final list = await getMyMitras();
    return list.isEmpty ? null : list.first;
  }

  /// Daftarkan Mitra baru. Status selalu 'pending' (database juga memaksa ini
  /// untuk non-admin) sampai disetujui Admin (FR-27). Mengembalikan id Mitra baru.
  Future<String> createMitra({
    required String mitraType, // PAW_SHOP / PAW_HEALTH / PAW_HOTEL / PAW_GROOMING
    required String name,
    String? description,
    String? rulesText,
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
        .from('mitras')
        .insert({
          'owner_id': uid,
          'mitra_type': mitraType,
          'name': name,
          'description': description,
          'rules_text': rulesText,
          'logo_url': logoUrl,
          'gallery_photo_urls': galleryPhotoUrls,
          'address': address,
          'latitude': latitude,
          'longitude': longitude,
          'status': 'pending',
        })
        .select('id')
        .single();

    final mitraId = res['id'] as String;

    if (hours.isNotEmpty) {
      try {
        await supabase
            .from('mitra_operating_hours')
            .insert(hours.map((h) => h.toJson(mitraId)).toList());
      } catch (e) {
        // Jangan tinggalkan Mitra tanpa jam operasional.
        await supabase.from('mitras').delete().eq('id', mitraId);
        rethrow;
      }
    }
    return mitraId;
  }

  /// Upload 1 foto (logo, galeri, atau foto layanan) ke bucket
  /// 'petshop-photos' di folder milik akun ini.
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

  Future<List<OperatingHour>> getOperatingHours(String mitraId) async {
    final res = await supabase
        .from('mitra_operating_hours')
        .select()
        .eq('mitra_id', mitraId)
        .order('day_of_week');
    return (res as List)
        .map((e) => OperatingHour.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Simpan jam operasional 7 hari -- dipakai dari EditOperatingHoursScreen
  /// supaya mitra bisa update kapan aja, bukan cuma sekali pas pendaftaran.
  /// Satu perintah upsert (atomik) per (mitra_id, day_of_week), menggantikan
  /// hapus-lalu-insert yang bisa menghilangkan jam kalau insert gagal.
  Future<void> upsertOperatingHours(
      String mitraId, List<OperatingHour> hours) async {
    if (hours.isEmpty) return;
    await supabase.from('mitra_operating_hours').upsert(
          hours.map((h) => h.toJson(mitraId)).toList(),
          onConflict: 'mitra_id,day_of_week',
        );
  }

  Future<void> updatePetshop(String id, Map<String, dynamic> fields) async {
    await supabase.from('mitras').update(fields).eq('id', id);
  }

  /// Ajukan ulang Mitra yang DITOLAK: perbarui data dan jam operasional,
  /// lalu status kembali 'pending'. Trigger database yang mencatat waktu
  /// pengajuan ulang dan hanya mengizinkan catatan untuk Admin diisi di
  /// momen ini. Jam disimpan dulu; status paling akhir, supaya kalau ada
  /// langkah yang gagal, Mitra tetap berstatus ditolak dan bisa dicoba lagi.
  Future<void> resubmitMitra({
    required String mitraId,
    required String mitraType,
    required String name,
    String? description,
    String? rulesText,
    String? logoUrl,
    required List<String> galleryPhotoUrls,
    required String address,
    required double latitude,
    required double longitude,
    required List<OperatingHour> hours,
    String? ownerNote,
  }) async {
    await upsertOperatingHours(mitraId, hours);
    final note = ownerNote?.trim();
    final res = await supabase
        .from('mitras')
        .update({
          'mitra_type': mitraType,
          'name': name,
          'description': description,
          'rules_text': rulesText,
          'logo_url': logoUrl,
          'gallery_photo_urls': galleryPhotoUrls,
          'address': address,
          'latitude': latitude,
          'longitude': longitude,
          'status': 'pending',
          'owner_note': (note == null || note.isEmpty) ? null : note,
        })
        .eq('id', mitraId)
        .select();
    if ((res as List).isEmpty) {
      throw Exception('Pengajuan ulang tidak tersimpan (0 baris berubah).');
    }
  }

  /// Hapus pendaftaran Mitra beserta jam operasionalnya. Database menolak
  /// (kode 23503) kalau Mitra masih punya riwayat booking.
  Future<void> deleteMitra(String mitraId) async {
    final res =
        await supabase.from('mitras').delete().eq('id', mitraId).select();
    if ((res as List).isEmpty) {
      throw Exception('Pendaftaran tidak terhapus (0 baris berubah).');
    }
  }

  /// Simpan logo dan daftar foto usaha (urutan = urutan di layar; foto
  /// pertama jadi foto utama). Maksimal 10 foto, dijaga juga oleh constraint
  /// database mitras_gallery_max_10.
  Future<void> updateMitraPhotos(
    String mitraId, {
    required String? logoUrl,
    required List<String> galleryPhotoUrls,
  }) async {
    final res = await supabase
        .from('mitras')
        .update({
          'logo_url': logoUrl,
          'gallery_photo_urls': galleryPhotoUrls,
        })
        .eq('id', mitraId)
        .select();
    if ((res as List).isEmpty) {
      throw Exception('Foto tidak tersimpan (0 baris berubah).');
    }
  }

  /// Hapus file foto dari penyimpanan berdasarkan URL publiknya. Hanya file
  /// di folder milik akun ini yang disentuh, dan kegagalan diabaikan (file
  /// yatim tidak berbahaya, jangan sampai mengganggu proses simpan).
  Future<void> removeStoredPhotos(List<String> urls) async {
    final uid = await _uid;
    if (uid == null || urls.isEmpty) return;
    final paths = <String>[];
    for (final u in urls) {
      if (!u.contains('/petshop-photos/')) continue;
      final raw = u.split('/petshop-photos/').last.split('?').first;
      final path = Uri.decodeComponent(raw);
      if (path.startsWith('$uid/')) paths.add(path);
    }
    if (paths.isEmpty) return;
    try {
      await supabase.storage.from('petshop-photos').remove(paths);
    } catch (_) {}
  }

  // ---------- LAYANAN (FR-23) ----------
  // Semua layanan sekarang di tabel mitra_services (kolom mitra_id).
  Future<List<PetshopService>> getMyServices(String mitraId) async {
    final res = await supabase
        .from('mitra_services')
        .select()
        .eq('mitra_id', mitraId)
        .order('created_at');
    return (res as List)
        .map((e) => PetshopService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Tambah layanan. [photoUrls] = URL foto layanan yang sudah diunggah
  /// lewat [uploadPetshopPhoto] (maksimal 3, dijaga constraint database
  /// mitra_services_photos_max_3); foto pertama jadi cover di katalog.
  Future<void> addService({
    required String petshopId, // id Mitra (nama param dipertahankan)
    required String name,
    required double price,
    int? durationMinutes,
    int? capacity,
    int? catsPerRoom,
    String? roomClass,
    List<String> facilities = const [],
    String? checkinTime, // "HH:mm:ss"
    String? checkoutTime, // "HH:mm:ss"
    List<String> photoUrls = const [],
  }) async {
    await supabase.from('mitra_services').insert({
      'mitra_id': petshopId,
      'name': name,
      'price': price,
      'duration_minutes': durationMinutes,
      'capacity': capacity,
      'cats_per_room': catsPerRoom,
      'room_class': roomClass,
      'facilities': facilities,
      'photo_urls': photoUrls,
      if (checkinTime != null) 'checkin_time': checkinTime,
      if (checkoutTime != null) 'checkout_time': checkoutTime,
    });
  }

  /// Ubah layanan. Kolom khusus hotel hanya ditulis kalau [isHotel] true
  /// (roomClass null = kelas kamar dikosongkan). [photoUrls] null = foto
  /// tidak diubah; daftar kosong = semua foto dihapus.
  Future<void> updateService({
    required String id,
    required String name,
    required double price,
    int? durationMinutes,
    bool isHotel = false,
    int? capacity,
    int? catsPerRoom,
    String? roomClass,
    List<String>? facilities,
    String? checkinTime,
    String? checkoutTime,
    List<String>? photoUrls,
  }) async {
    final fields = <String, dynamic>{
      'name': name,
      'price': price,
      'duration_minutes': durationMinutes,
      if (photoUrls != null) 'photo_urls': photoUrls,
    };
    if (isHotel) {
      fields.addAll({
        'capacity': capacity,
        'cats_per_room': catsPerRoom,
        'room_class': roomClass,
        'facilities': facilities ?? <String>[],
        if (checkinTime != null) 'checkin_time': checkinTime,
        if (checkoutTime != null) 'checkout_time': checkoutTime,
      });
    }
    final res = await supabase
        .from('mitra_services')
        .update(fields)
        .eq('id', id)
        .select();
    if ((res as List).isEmpty) {
      throw Exception('Perubahan tidak tersimpan (0 baris berubah).');
    }
  }

  Future<void> toggleService(String id, bool isActive) async {
    await supabase
        .from('mitra_services')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteService(String id) async {
    await supabase.from('mitra_services').delete().eq('id', id);
  }

  /// Cek apakah layanan ini masih punya booking yang belum kelar
  /// (menunggu/dikonfirmasi/dilayani) -- dipakai buat blokir hapus
  /// di MitraServicesTab, karena hapus paksa bisa bikin data
  /// booking orang jadi nggantung tanpa layanan.
  Future<bool> serviceHasActiveBookings(String serviceId) async {
    final res = await supabase
        .from('bookings')
        .select('id')
        .eq('service_id', serviceId)
        .inFilter('status', ['menunggu', 'dikonfirmasi', 'dilayani'])
        .limit(1);
    return (res as List).isNotEmpty;
  }

  // ---------- SLOT (FR-23) ----------
  Future<List<ServiceSlot>> getSlots(String serviceId) async {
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
      final count = await supabase
          .from('bookings')
          .select('id')
          .eq('slot_id', map['id'] as String)
          .not('status', 'in', '(dibatalkan,ditolak,kedaluwarsa)')
          .count();
      slots.add(ServiceSlot.fromJson(map, bookedCount: count.count));
    }
    return slots;
  }

  /// Tambah 1 jadwal: tanggal + rentang jam + kuota.
  /// Contoh: 13:30:00 sampai 17:30:00, kuota 4 pelanggan.
  Future<void> addSlot({
    required String serviceId,
    required DateTime date,
    required String startTime, // "HH:mm:ss"
    required String endTime, // "HH:mm:ss"
    int maxCapacity = 1,
  }) async {
    await supabase.from('service_slots').insert({
      'service_id': serviceId,
      'date': date.toIso8601String().split('T').first,
      'start_time': startTime,
      'end_time': endTime,
      'max_capacity': maxCapacity,
    });
  }

  /// Buat jadwal yang sama di beberapa tanggal sekaligus (dipakai fitur
  /// "salin jadwal sebelumnya"). Dibuat satu per satu supaya kalau salah
  /// satu tanggal ditolak database (misalnya bentrok dengan jadwal lain),
  /// tanggal lainnya tetap jadi, dan hasilnya dilaporkan per tanggal.
  Future<AddSlotsResult> addSlotsForDates({
    required String serviceId,
    required List<DateTime> dates,
    required String startTime,
    required String endTime,
    required int maxCapacity,
  }) async {
    final created = <DateTime>[];
    final failed = <SlotFailure>[];
    for (final d in dates) {
      try {
        await addSlot(
          serviceId: serviceId,
          date: d,
          startTime: startTime,
          endTime: endTime,
          maxCapacity: maxCapacity,
        );
        created.add(d);
      } on PostgrestException catch (e) {
        failed.add(SlotFailure(d, e.message));
      } catch (e) {
        failed.add(SlotFailure(d, e.toString()));
      }
    }
    return AddSlotsResult(created: created, failed: failed);
  }

  /// Daftar "jadwal sebelumnya" milik layanan ini (maks. 5, paling baru
  /// dulu, tanpa duplikat). Diambil dari slot lama -- tidak butuh tabel
  /// template tersendiri.
  Future<List<ScheduleTemplate>> getScheduleTemplates(
      String serviceId) async {
    final res = await supabase
        .from('service_slots')
        .select('date, start_time, end_time, max_capacity')
        .eq('service_id', serviceId)
        .eq('is_active', true)
        .order('date', ascending: false)
        .limit(60);

    final seen = <String>{};
    final out = <ScheduleTemplate>[];
    for (final row in (res as List)) {
      final m = row as Map<String, dynamic>;
      final start = m['start_time'] as String;
      final end = (m['end_time'] ?? start) as String;
      final cap = m['max_capacity'] as int? ?? 1;
      final key = '$start|$end|$cap';
      if (!seen.add(key)) continue;
      out.add(ScheduleTemplate(
        startTime: start,
        endTime: end,
        maxCapacity: cap,
        lastDate: DateTime.parse(m['date'] as String),
      ));
      if (out.length >= 5) break;
    }
    return out;
  }

  /// SOFT DELETE: slot tidak dihapus dari database, hanya ditandai
  /// is_active = false. Alasannya: tabel bookings punya foreign key ke
  /// service_slots, dan riwayat booking (dibatalkan/ditolak/kedaluwarsa/
  /// selesai) harus tetap utuh buat laporan. Slot nonaktif disembunyikan
  /// dari daftar (getSlots) dan tidak boleh muncul di sisi pemilik kucing.
  ///
  /// Pakai .select() supaya kelihatan berapa baris yang benar-benar
  /// berubah. Kalau RLS memblokir UPDATE, Supabase tidak melempar error,
  /// cuma 0 baris berubah -- makanya dilempar error manual di sini.
  ///
  /// Urutan: coba HAPUS PERMANEN dulu. Booking yang sudah selesai atau
  /// dibatalkan tidak menghalangi, karena tanggal dan jam jadwal sudah
  /// tersimpan di booking itu sendiri. Kalau database menolak karena masih
  /// ada booking AKTIF di jadwal ini, baru jatuh ke soft delete supaya
  /// booking tersebut tidak kehilangan jadwalnya.
  Future<void> deleteSlot(String id) async {
    try {
      final deleted = await supabase
          .from('service_slots')
          .delete()
          .eq('id', id)
          .select();
      if ((deleted as List).isNotEmpty) return; // terhapus permanen
    } on PostgrestException catch (e) {
      // 23503 = foreign key lama; P0001 = penjaga di database ("masih punya
      // booking yang belum selesai"). Keduanya -> lanjut ke soft delete.
      final stillInUse = e.code == '23503' ||
          (e.code == 'P0001' && e.message.contains('booking'));
      if (!stillInUse) rethrow;
    }

    final res = await supabase
        .from('service_slots')
        .update({'is_active': false})
        .eq('id', id)
        .select();
    if ((res as List).isEmpty) {
      throw Exception(
          '0 baris berubah. Kemungkinan RLS di service_slots belum punya policy UPDATE untuk pemilik petshop.');
    }
  }

  // ---------- BOOKING MASUK (FR-24, FR-25) ----------
  /// Semua booking untuk satu Mitra. bookings sudah punya mitra_id dan
  /// service_id sendiri, jadi tidak perlu join berlapis lewat slot.
  Future<List<Booking>> getIncomingBookings(String mitraId) async {
    final res = await supabase
        .from('bookings')
        .select('*, cats(name, photo_url), mitra_services(name, price), '
            'mitras(name), service_slots(date, start_time, end_time)')
        .eq('mitra_id', mitraId)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => Booking.fromJoinedJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Alur status: menunggu -> dilayani -> selesai (atau dibatalkan)
  Future<void> updateBookingStatus(String bookingId, String status) async {
    final rows = await supabase
        .from('bookings')
        .update({'status': status})
        .eq('id', bookingId)
        .select('id');
    // Update yang ditolak RLS tidak error, hanya 0 baris berubah.
    if ((rows as List).isEmpty) {
      throw Exception('Tidak diizinkan mengubah booking ini');
    }
  }

  // ---------- KLINIK: DOKTER, PENERIMA, PENDAPATAN ----------

  /// Pesan dari trigger database yang aman ditampilkan apa adanya.
  static const _knownBookingErrors = [
    'Pilih dokter terlebih dahulu sebelum booking dilayani',
    'Dokter tidak terdaftar atau belum terverifikasi di klinik ini',
    'Dokter hanya bisa ditugaskan pada booking yang masih berjalan',
    'Hanya admin klinik yang boleh menugaskan dokter',
    'Perubahan status tidak diizinkan',
    'Data booking ini tidak boleh diubah',
    'Tidak diizinkan mengubah booking ini',
  ];

  /// Ubah error update booking menjadi kalimat yang ramah untuk pengguna.
  static String bookingErrorMessage(Object e,
      {String fallback = 'Gagal memperbarui booking. Coba lagi.'}) {
    final text = e is PostgrestException ? e.message : e.toString();
    for (final m in _knownBookingErrors) {
      if (text.contains(m)) return m;
    }
    return fallback;
  }

  /// Dokter yang melayani + admin yang menerima, per booking. Lewat RPC karena
  /// profil orang lain tidak bisa dibaca langsung (RLS). Kunci = id booking.
  Future<Map<String, BookingStaff>> getBookingStaff(String mitraId) async {
    final res = await supabase
        .rpc('get_mitra_booking_staff', params: {'p_mitra_id': mitraId});
    final out = <String, BookingStaff>{};
    for (final e in res as List) {
      final m = e as Map<String, dynamic>;
      final id = m['booking_id'] as String?;
      if (id == null) continue;
      out[id] = BookingStaff(
        doctorId: m['doctor_id'] as String?,
        doctorName: m['doctor_name'] as String?,
        confirmedByName: m['confirmed_by_name'] as String?,
        confirmedAt: m['confirmed_at'] != null
            ? DateTime.tryParse(m['confirmed_at'] as String)
            : null,
      );
    }
    return out;
  }

  /// Booking masuk + data dokter dan penerima. Gagal memuat data staf tidak
  /// boleh merusak daftar booking, jadi dibungkus try/catch.
  Future<List<Booking>> getIncomingBookingsWithStaff(String mitraId) async {
    final bookings = await getIncomingBookings(mitraId);
    try {
      final staff = await getBookingStaff(mitraId);
      if (staff.isEmpty) return bookings;
      return bookings.map((b) {
        final s = staff[b.id];
        if (s == null) return b;
        return b.copyWithStaff(
          assignedDoctorId: s.doctorId,
          doctorName: s.doctorName,
          confirmedByName: s.confirmedByName,
          confirmedAt: s.confirmedAt,
        );
      }).toList();
    } catch (_) {
      return bookings;
    }
  }

  /// Dokter terverifikasi dan aktif di klinik ini (untuk "Teruskan ke dokter").
  Future<List<ClinicDoctor>> getClinicDoctors(String mitraId) async {
    final res = await supabase
        .rpc('get_mitra_doctors', params: {'p_mitra_id': mitraId});
    return (res as List).map((e) {
      final m = e as Map<String, dynamic>;
      return ClinicDoctor(
        id: m['user_id'] as String,
        name: (m['full_name'] as String?) ?? 'Dokter',
        specialization: m['specialization'] as String?,
      );
    }).toList();
  }

  /// Teruskan booking ke dokter (null = kosongkan). Database memvalidasi bahwa
  /// dokter terdaftar, terverifikasi, dan booking masih berjalan.
  Future<void> assignDoctor(String bookingId, String? doctorId) async {
    final rows = await supabase
        .from('bookings')
        .update({'assigned_doctor_id': doctorId})
        .eq('id', bookingId)
        .select('id');
    if ((rows as List).isEmpty) {
      throw Exception('Hanya admin klinik yang boleh menugaskan dokter');
    }
  }

  /// Periode filter pendapatan: kunci (dikirim ke database) -> label tombol.
  static const revenuePeriods = <String, String>{
    'hari_ini': 'Hari ini',
    '7_hari': '7 hari',
    '1_bulan': '1 bulan',
    '3_bulan': '3 bulan',
    '6_bulan': '6 bulan',
    '1_tahun': '1 tahun',
  };

  /// Total pendapatan booking SELESAI pada periode, dihitung di database
  /// (harga saat booking dibuat, hotel per malam). Hanya owner mitra; selain itu 0.
  Future<MitraRevenue> getRevenue(String mitraId, String period) async {
    final res = await supabase.rpc('get_mitra_revenue',
        params: {'p_mitra_id': mitraId, 'p_period': period});
    final rows = res as List;
    if (rows.isEmpty) return const MitraRevenue(total: 0, count: 0);
    final m = rows.first as Map<String, dynamic>;
    return MitraRevenue(
      total: (m['total'] as num?)?.toDouble() ?? 0,
      count: (m['booking_count'] as num?)?.toInt() ?? 0,
    );
  }

  /// Ringkasan untuk ADMIN KLINIK, definisinya sama dengan dashboard web:
  /// angka "booking masuk" memakai tanggal booking dibuat (WIB), tidak menghitung
  /// kedaluwarsa; kartu status memakai 30 hari terakhir. Tanpa pendapatan/rating.
  Future<ClinicReport> getClinicReport(String mitraId) async {
    final bookings = await getIncomingBookingsWithStaff(mitraId);
    final now = ServiceSlot.nowWib;
    final today = DateTime.utc(now.year, now.month, now.day);
    final d7 = today.subtract(const Duration(days: 6));
    final d30 = today.subtract(const Duration(days: 29));

    DateTime? createdDay(Booking b) {
      final c = b.createdAt;
      if (c == null) return null;
      final w = c.toUtc().add(const Duration(hours: 7));
      return DateTime.utc(w.year, w.month, w.day);
    }

    DateTime? scheduleDay(Booking b) {
      if (b.isStay) return b.checkInDayWib;
      final d = b.slotDate;
      return d == null ? createdDay(b) : DateTime.utc(d.year, d.month, d.day);
    }

    bool inRange(DateTime? d, DateTime from, DateTime to) =>
        d != null && !d.isBefore(from) && !d.isAfter(to);

    var hariIni = 0, minggu = 0, bulan = 0;
    var aktif = 0, menunggu = 0, selesai = 0, ditolak = 0, dibatalkan = 0;
    var terjadwal = 0;

    for (final b in bookings) {
      final c = createdDay(b);
      if (b.status != 'kedaluwarsa') {
        if (inRange(c, today, today)) hariIni++;
        if (inRange(c, d7, today)) minggu++;
        if (inRange(c, d30, today)) bulan++;
      }
      if (c != null && !c.isBefore(d30)) {
        switch (b.status) {
          case 'dikonfirmasi':
          case 'dilayani':
            aktif++;
          case 'menunggu':
            menunggu++;
          case 'selesai':
            selesai++;
          case 'ditolak':
            ditolak++;
          case 'dibatalkan':
            dibatalkan++;
        }
      }
      final sd = scheduleDay(b);
      if (b.isOngoing && sd != null && sd.isAfter(today)) terjadwal++;
    }

    const tampilHariIni = ['menunggu', 'dikonfirmasi', 'dilayani', 'selesai'];
    final jadwal = bookings.where((b) {
      if (!tampilHariIni.contains(b.status)) return false;
      final sd = scheduleDay(b);
      return sd != null && sd == today;
    }).toList()
      ..sort((a, b) => (a.slotTime ?? '').compareTo(b.slotTime ?? ''));

    final perLayanan = <String, int>{};
    for (final b in bookings) {
      if (_gagal.contains(b.status)) continue;
      if (!inRange(createdDay(b), d30, today)) continue;
      final name = b.serviceName ?? 'Layanan dihapus';
      perLayanan[name] = (perLayanan[name] ?? 0) + 1;
    }
    final top = perLayanan.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ClinicReport(
      hariIni: hariIni,
      tujuhHari: minggu,
      tigaPuluhHari: bulan,
      aktif: aktif,
      menunggu: menunggu,
      selesai: selesai,
      ditolak: ditolak,
      dibatalkan: dibatalkan,
      terjadwal: terjadwal,
      jadwalHariIni: jadwal,
      layananTerlaris: top.take(5).toList(),
    );
  }

  // ---------- LAPORAN (FR-26) ----------
  static const _gagal = ['dibatalkan', 'ditolak', 'kedaluwarsa'];

  Future<MitraReport> getReport(String mitraId) async {
    final results = await Future.wait<Object?>([
      getIncomingBookings(mitraId),
      _fetchRating(mitraId),
      _countActiveServices(mitraId),
    ]);
    final bookings = results[0] as List<Booking>;
    final rating = results[1] as _RatingSummary?;
    final layananAktif = results[2] as int?;

    final now = ServiceSlot.nowWib;
    bool sameDay(DateTime? d) =>
        d != null && d.year == now.year && d.month == now.month && d.day == now.day;
    bool sameMonth(DateTime? d) =>
        d != null && d.year == now.year && d.month == now.month;

    // Booking menginap tampil di "hari ini" selama hari ini ada di antara
    // tanggal check-in dan check-out (termasuk hari check-out).
    final todayDay = DateTime.utc(now.year, now.month, now.day);
    bool stayToday(Booking b) {
      final a = b.checkInDayWib;
      final z = b.checkOutDayWib;
      return a != null && z != null && !todayDay.isBefore(a) && !todayDay.isAfter(z);
    }

    final selesaiList = bookings.where((b) => b.status == 'selesai').toList();
    final menunggu = bookings.where((b) => b.status == 'menunggu').length;
    final dilayani = bookings.where((b) => b.status == 'dilayani').length;

    // Booking hari ini yang masih berjalan, urut jam mulai.
    final hariIni = bookings
        .where((b) =>
            b.isOngoing && (b.isStay ? stayToday(b) : sameDay(b.slotDate)))
        .toList()
      ..sort((a, b) => (a.slotTime ?? '').compareTo(b.slotTime ?? ''));

    double pendapatanTotal = 0;
    double pendapatanBulanIni = 0;
    for (final b in selesaiList) {
      // Menginap: harga per malam x jumlah malam; lainnya: harga layanan.
      final p = b.estimatedTotal ?? 0;
      pendapatanTotal += p;
      final when = b.slotDate ??
          b.checkOutDayWib ??
          b.createdAt;
      if (sameMonth(when)) pendapatanBulanIni += p;
    }

    // Layanan terlaris: hanya hitung booking yang benar-benar jalan
    // (dibatalkan/ditolak/kedaluwarsa tidak menambah popularitas).
    final perLayanan = <String, int>{};
    for (final b in bookings.where((b) => !_gagal.contains(b.status))) {
      final name = b.serviceName ?? 'Tidak diketahui';
      perLayanan[name] = (perLayanan[name] ?? 0) + 1;
    }
    final sorted = perLayanan.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return MitraReport(
      totalBooking: bookings.length,
      selesai: selesaiList.length,
      menunggu: menunggu,
      dilayani: dilayani,
      bookingHariIni: hariIni.length,
      jadwalHariIni: hariIni,
      pendapatanBulanIni: pendapatanBulanIni,
      pendapatanTotal: pendapatanTotal,
      avgRating: rating?.avg,
      reviewCount: rating?.count ?? 0,
      layananAktif: layananAktif,
      layananTerlaris: sorted.isEmpty ? null : sorted.first.key,
      rincianPerLayanan: sorted,
    );
  }

  /// Rata-rata rating semua ulasan untuk Mitra ini. Gagal = null, supaya
  /// laporan lain tetap tampil.
  Future<_RatingSummary?> _fetchRating(String mitraId) async {
    try {
      final res = await supabase
          .from('reviews')
          .select('rating, bookings!inner(mitra_id)')
          .eq('bookings.mitra_id', mitraId);
      final list = res as List;
      if (list.isEmpty) return _RatingSummary(null, 0);
      final sum = list.fold<num>(0, (a, e) => a + ((e as Map)['rating'] as num));
      return _RatingSummary(sum / list.length, list.length);
    } catch (_) {
      return null;
    }
  }

  /// Jumlah layanan aktif. Gagal = null (artinya tidak diketahui, bukan 0).
  Future<int?> _countActiveServices(String mitraId) async {
    try {
      final res = await supabase
          .from('mitra_services')
          .select('id')
          .eq('mitra_id', mitraId)
          .eq('is_active', true)
          .count();
      return res.count;
    } catch (_) {
      return null;
    }
  }
}

class _RatingSummary {
  final double? avg;
  final int count;
  _RatingSummary(this.avg, this.count);
}

class MitraReport {
  final int totalBooking;
  final int selesai;
  final int menunggu;

  /// Booking yang sedang berjalan (status 'dilayani'; untuk hotel = menginap).
  final int dilayani;
  final int bookingHariIni;
  final List<Booking> jadwalHariIni;

  /// Estimasi dari harga layanan pada booking berstatus 'selesai'.
  final double pendapatanBulanIni;
  final double pendapatanTotal;
  final double? avgRating;
  final int reviewCount;

  /// Null = tidak diketahui (query gagal).
  final int? layananAktif;
  final String? layananTerlaris;
  final List<MapEntry<String, int>> rincianPerLayanan;

  MitraReport({
    required this.totalBooking,
    required this.selesai,
    required this.menunggu,
    this.dilayani = 0,
    this.bookingHariIni = 0,
    this.jadwalHariIni = const [],
    this.pendapatanBulanIni = 0,
    this.pendapatanTotal = 0,
    this.avgRating,
    this.reviewCount = 0,
    this.layananAktif,
    this.layananTerlaris,
    required this.rincianPerLayanan,
  });
}

String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

/// Jadwal lama yang bisa disalin ke tanggal baru.
class ScheduleTemplate {
  final String startTime; // "HH:mm:ss"
  final String endTime; // "HH:mm:ss"
  final int maxCapacity;
  final DateTime lastDate; // terakhir kali jadwal ini dipakai

  ScheduleTemplate({
    required this.startTime,
    required this.endTime,
    required this.maxCapacity,
    required this.lastDate,
  });

  /// "13:30 – 17:30"
  String get label => '${_hm(startTime)} – ${_hm(endTime)}';
}

/// Satu tanggal yang gagal dibuat beserta alasan dari database.
class SlotFailure {
  final DateTime date;
  final String reason;
  SlotFailure(this.date, this.reason);
}

/// Hasil pembuatan jadwal untuk beberapa tanggal.
class AddSlotsResult {
  final List<DateTime> created;
  final List<SlotFailure> failed;
  AddSlotsResult({required this.created, required this.failed});
}

/// Dokter yang melayani dan admin yang menerima satu booking (klinik).
class BookingStaff {
  final String? doctorId;
  final String? doctorName;
  final String? confirmedByName;
  final DateTime? confirmedAt;
  const BookingStaff({
    this.doctorId,
    this.doctorName,
    this.confirmedByName,
    this.confirmedAt,
  });
}

/// Dokter terverifikasi di sebuah klinik.
class ClinicDoctor {
  final String id;
  final String name;
  final String? specialization;
  const ClinicDoctor({
    required this.id,
    required this.name,
    this.specialization,
  });

  /// "drh. Gigi · Bedah" (spesialisasi hanya bila ada).
  String get label =>
      specialization == null || specialization!.trim().isEmpty
          ? name
          : '$name · $specialization';
}

/// Pendapatan booking selesai pada satu periode.
class MitraRevenue {
  final double total;
  final int count;
  const MitraRevenue({required this.total, required this.count});
}

/// Ringkasan dashboard ADMIN KLINIK (tanpa pendapatan dan rating).
class ClinicReport {
  final int hariIni;
  final int tujuhHari;
  final int tigaPuluhHari;
  final int aktif;
  final int menunggu;
  final int selesai;
  final int ditolak;
  final int dibatalkan;

  /// Booking berjalan yang jadwalnya setelah hari ini.
  final int terjadwal;
  final List<Booking> jadwalHariIni;
  final List<MapEntry<String, int>> layananTerlaris;

  const ClinicReport({
    required this.hariIni,
    required this.tujuhHari,
    required this.tigaPuluhHari,
    required this.aktif,
    required this.menunggu,
    required this.selesai,
    required this.ditolak,
    required this.dibatalkan,
    required this.terjadwal,
    required this.jadwalHariIni,
    required this.layananTerlaris,
  });
}