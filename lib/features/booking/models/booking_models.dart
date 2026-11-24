/// Model untuk modul petshop & booking (FR-16 s.d. FR-22)
library;

class Petshop {
  final String id;
  final String? ownerId;
  final String name;

  /// PAW_SHOP / PAW_HEALTH / PAW_HOTEL / PAW_GROOMING (kolom mitras.mitra_type)
  final String mitraType;
  final String? phoneNumber;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? description;

  /// Aturan & informasi layanan yang ditulis Mitra (kolom mitras.rules_text)
  final String? rulesText;
  final String? photoUrl;
  final String? logoUrl;
  final List<String> galleryPhotoUrls;
  final String status;

  /// Alasan penolakan dari Admin (kolom mitras.rejection_reason); hanya
  /// terisi kalau status = 'rejected'.
  final String? rejectionReason;

  /// Catatan pemilik untuk Admin saat mengajukan ulang (mitras.owner_note).
  final String? ownerNote;

  /// Waktu pengajuan ulang terakhir (mitras.resubmitted_at); null kalau
  /// belum pernah diajukan ulang.
  final DateTime? resubmittedAt;
  final double? avgRating;
  final int reviewCount;

  Petshop({
    required this.id,
    this.ownerId,
    required this.name,
    this.mitraType = 'PAW_SHOP',
    this.phoneNumber,
    this.address,
    this.latitude,
    this.longitude,
    this.description,
    this.rulesText,
    this.photoUrl,
    this.logoUrl,
    this.galleryPhotoUrls = const [],
    this.status = 'approved',
    this.rejectionReason,
    this.ownerNote,
    this.resubmittedAt,
    this.avgRating,
    this.reviewCount = 0,
  });

  factory Petshop.fromJson(Map<String, dynamic> json) => Petshop(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String?,
        name: json['name'] as String,
        mitraType: json['mitra_type'] as String? ?? 'PAW_SHOP',
        phoneNumber: json['phone_number'] as String?,
        address: json['address'] as String?,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        description: json['description'] as String?,
        rulesText: json['rules_text'] as String?,
        photoUrl: json['photo_url'] as String?,
        logoUrl: json['logo_url'] as String?,
        galleryPhotoUrls: json['gallery_photo_urls'] != null
            ? List<String>.from(json['gallery_photo_urls'] as List)
            : const [],
        status: json['status'] as String? ?? 'approved',
        rejectionReason: json['rejection_reason'] as String?,
        ownerNote: json['owner_note'] as String?,
        resubmittedAt: json['resubmitted_at'] != null
            ? DateTime.tryParse(json['resubmitted_at'] as String)
            : null,
      );

  /// Foto utama buat ditampilkan di kartu/list -- prioritaskan logo,
  /// baru foto galeri pertama, baru photo_url lama (backward-compat).
  String? get displayImageUrl =>
      logoUrl ?? (galleryPhotoUrls.isNotEmpty ? galleryPhotoUrls.first : photoUrl);
}

class OperatingHour {
  final int dayOfWeek; // 0 = Senin ... 6 = Minggu
  final bool isClosed;
  final bool is24h;
  final String? openTime; // "HH:mm:ss"
  final String? closeTime;

  OperatingHour({
    required this.dayOfWeek,
    this.isClosed = false,
    this.is24h = false,
    this.openTime,
    this.closeTime,
  });

  static const dayNames = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
  ];

  String get dayName => dayNames[dayOfWeek];

  String get label {
    if (isClosed) return 'Libur';
    if (is24h) return 'Buka 24 Jam';
    if (openTime == null || closeTime == null) return 'Belum diatur';
    return '${openTime!.substring(0, 5)} - ${closeTime!.substring(0, 5)}';
  }

  /// Pesan error kalau hari ini belum valid, null kalau sudah benar.
  /// Aturan sama dengan constraint database mitra_hours_valid.
  String? get validationError {
    if (isClosed || is24h) return null;
    if (openTime == null || closeTime == null) {
      return 'Jam buka dan jam tutup hari $dayName wajib diisi';
    }
    // "HH:mm:ss" berpadding nol, jadi aman dibandingkan sebagai string.
    if (closeTime!.compareTo(openTime!) <= 0) {
      return 'Jam tutup hari $dayName harus setelah jam buka';
    }
    return null;
  }

  /// Validasi satu minggu penuh. Null = valid.
  static String? validateWeek(List<OperatingHour> hours) {
    for (final h in hours) {
      final e = h.validationError;
      if (e != null) return e;
    }
    if (hours.isNotEmpty && hours.every((h) => h.isClosed)) {
      return 'Minimal satu hari harus buka';
    }
    return null;
  }

  factory OperatingHour.fromJson(Map<String, dynamic> json) => OperatingHour(
        dayOfWeek: json['day_of_week'] as int,
        isClosed: json['is_closed'] as bool? ?? false,
        is24h: json['is_24h'] as bool? ?? false,
        openTime: json['open_time'] as String?,
        closeTime: json['close_time'] as String?,
      );

  /// Menulis ke tabel mitra_operating_hours (kolom mitra_id).
  Map<String, dynamic> toJson(String mitraId) => {
        'mitra_id': mitraId,
        'day_of_week': dayOfWeek,
        'is_closed': isClosed,
        'is_24h': is24h,
        'open_time': isClosed || is24h ? null : openTime,
        'close_time': isClosed || is24h ? null : closeTime,
      };
}

class PetshopService {
  final String id;

  /// id Mitra pemilik layanan (kolom mitra_services.mitra_id). Nama field
  /// dipertahankan `petshopId` supaya kode lama tidak ikut berubah.
  final String petshopId;
  final String name;
  final double price;
  final int? durationMinutes;
  final bool isActive;

  /// Jumlah kamar (hotel). Null = tidak dibatasi di level layanan.
  final int? capacity;

  /// Kucing per kamar (hotel). Null dianggap 1.
  final int? catsPerRoom;

  /// Kelas kamar, opsional (Standard / Deluxe / VIP / isian sendiri).
  final String? roomClass;

  /// Fasilitas kamar yang dicentang Mitra.
  final List<String> facilities;

  /// Jam check-in dan check-out "HH:mm:ss" (hotel).
  final String checkinTime;
  final String checkoutTime;

  /// Foto layanan (kolom mitra_services.photo_urls, maksimal 5 URL publik).
  /// Foto pertama jadi cover di katalog.
  final List<String> photoUrls;

  PetshopService({
    required this.id,
    required this.petshopId,
    required this.name,
    required this.price,
    this.durationMinutes,
    this.isActive = true,
    this.capacity,
    this.catsPerRoom,
    this.roomClass,
    this.facilities = const [],
    this.checkinTime = '14:00:00',
    this.checkoutTime = '12:00:00',
    this.photoUrls = const [],
  });

  factory PetshopService.fromJson(Map<String, dynamic> json) => PetshopService(
        id: json['id'] as String,
        petshopId: (json['mitra_id'] ?? json['petshop_id']) as String,
        name: json['name'] as String,
        price: ((json['price'] as num?) ?? 0).toDouble(),
        durationMinutes: json['duration_minutes'] as int?,
        isActive: json['is_active'] as bool? ?? true,
        capacity: json['capacity'] as int?,
        catsPerRoom: json['cats_per_room'] as int?,
        roomClass: json['room_class'] as String?,
        facilities: json['facilities'] != null
            ? (json['facilities'] as List).map((e) => e.toString()).toList()
            : const [],
        checkinTime: json['checkin_time'] as String? ?? '14:00:00',
        checkoutTime: json['checkout_time'] as String? ?? '12:00:00',
        photoUrls: json['photo_urls'] != null
            ? (json['photo_urls'] as List).map((e) => e.toString()).toList()
            : const [],
      );

  /// Foto cover layanan untuk katalog; null kalau layanan belum punya foto.
  String? get coverUrl => photoUrls.isEmpty ? null : photoUrls.first;

  /// Total tempat kucing per malam = jumlah kamar x kucing per kamar.
  int? get totalSpots =>
      capacity == null ? null : capacity! * (catsPerRoom ?? 1);

  static String _clock(String t) =>
      (t.length >= 5 ? t.substring(0, 5) : t).replaceFirst(':', '.');

  /// "14.00"
  String get checkinLabel => _clock(checkinTime);
  String get checkoutLabel => _clock(checkoutTime);

  String get priceLabel {
    final s = price.toStringAsFixed(0);
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp $buf';
  }
}

/// Satu entri katalog di Beranda: sebuah layanan beserta toko pemiliknya
/// (satu query lewat relasi mitra_services.mitra_id -> mitras.id).
class CatalogService {
  final PetshopService service;
  final Petshop petshop;

  /// true = pemilik Mitra premium (booking online aktif); false = belum
  /// premium; null = status tidak diketahui (jangan tampilkan label apa pun).
  final bool? isPremium;

  /// Rata-rata rating ulasan toko pemilik layanan (null = belum ada ulasan
  /// atau gagal dimuat) dan jumlah ulasannya.
  final double? avgRating;
  final int reviewCount;

  const CatalogService({
    required this.service,
    required this.petshop,
    this.isPremium,
    this.avgRating,
    this.reviewCount = 0,
  });

  /// Baris hasil `select('*, mitras!inner(*)')` dari mitra_services.
  factory CatalogService.fromJson(Map<String, dynamic> json) => CatalogService(
        service: PetshopService.fromJson(json),
        petshop: Petshop.fromJson(json['mitras'] as Map<String, dynamic>),
      );

  CatalogService withPremium(bool? value) => CatalogService(
        service: service,
        petshop: petshop,
        isPremium: value,
        avgRating: avgRating,
        reviewCount: reviewCount,
      );

  CatalogService withRating(double? avg, int count) => CatalogService(
        service: service,
        petshop: petshop,
        isPremium: isPremium,
        avgRating: avg,
        reviewCount: count,
      );

  /// Foto untuk kartu katalog: HANYA foto layanan yang diunggah Mitra
  /// (mis. foto pasir untuk layanan jual pasir), bukan foto profil toko.
  /// Null kalau layanan belum berfoto; kartu lalu memakai ikon kategori.
  String? get coverUrl => service.coverUrl;
}

/// Satu jadwal layanan: tanggal + rentang jam (mulai - selesai) + kuota.
/// Contoh: 2 Okt, 13:30 - 17:30, kuota 4. Pemilik kucing bisa memesan
/// selama jadwal belum lewat jam selesai dan kuota belum penuh.
class ServiceSlot {
  final String id;
  final String serviceId;
  final DateTime date;
  final String startTime; // "HH:mm:ss"
  final String endTime; // "HH:mm:ss"
  final int maxCapacity; // kuota total pelanggan di rentang jam ini
  final int bookedCount; // dihitung dari tabel bookings, bukan kolom tersimpan

  ServiceSlot({
    required this.id,
    required this.serviceId,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.maxCapacity = 1,
    this.bookedCount = 0,
  });

  factory ServiceSlot.fromJson(Map<String, dynamic> json,
          {int bookedCount = 0}) =>
      ServiceSlot(
        id: json['id'] as String,
        serviceId: json['service_id'] as String,
        date: DateTime.parse(json['date'] as String),
        startTime: json['start_time'] as String,
        endTime: (json['end_time'] ?? json['start_time']) as String,
        maxCapacity: json['max_capacity'] as int? ?? 1,
        bookedCount: bookedCount,
      );

  static String _hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;

  String get timeLabel => _hm(startTime);
  String get endTimeLabel => _hm(endTime);

  /// "13:30 – 17:30"
  String get rangeLabel => '$timeLabel – $endTimeLabel';

  bool get isFull => bookedCount >= maxCapacity;
  int get remaining => (maxCapacity - bookedCount).clamp(0, maxCapacity);

  // ---------- Waktu (semua dalam WIB, sama dengan acuan database) ----------

  /// "Jam dinding" WIB sekarang, disimpan dalam DateTime berjenis UTC
  /// supaya bisa dibandingkan langsung dengan waktu jadwal di bawah.
  static DateTime get nowWib =>
      DateTime.now().toUtc().add(const Duration(hours: 7));

  static DateTime _at(DateTime date, String t) {
    final p = t.split(':');
    final h = int.parse(p[0]);
    final m = int.parse(p[1]);
    final s = p.length > 2 ? int.parse(p[2].split('.').first) : 0;
    return DateTime.utc(date.year, date.month, date.day, h, m, s);
  }

  DateTime get startDateTimeWib => _at(date, startTime);
  DateTime get endDateTimeWib => _at(date, endTime);

  /// Jam selesai sudah lewat: jadwal ditutup, tidak bisa dipesan lagi.
  bool get isClosed => !nowWib.isBefore(endDateTimeWib);

  /// Jadwal sedang berjalan (sudah lewat jam mulai, belum jam selesai).
  bool get isRunning {
    final n = nowWib;
    return !n.isBefore(startDateTimeWib) && n.isBefore(endDateTimeWib);
  }
}

class Booking {
  final String? id;
  final String slotId;
  final String catId;
  final String ownerId;
  final int? queueNumber;
  /// menunggu / dikonfirmasi / dilayani / selesai / dibatalkan / ditolak / kedaluwarsa
  final String status;
  final String? notes;
  final DateTime? createdAt;

  // Data hasil join, buat ditampilkan di riwayat
  final String? catName;
  final String? catPhotoUrl;
  final String? serviceName;
  final double? servicePrice;
  final String? petshopName;
  final DateTime? slotDate;
  final String? slotTime;
  final String? slotEndTime;
  final bool hasReview;

  /// Waktu check-in / check-out (dipakai alur PAW_HOTEL).
  final DateTime? checkInAt;
  final DateTime? checkOutAt;

  /// Dokter yang menangani dan admin yang menerima (klinik).
  /// [assignedDoctorId] dan [confirmedAt] ikut dari select biasa; nama keduanya
  /// diisi lewat RPC get_mitra_booking_staff (profil orang lain tidak bisa
  /// dibaca langsung karena RLS).
  final String? assignedDoctorId;
  final String? doctorName;
  final String? confirmedByName;
  final DateTime? confirmedAt;

  Booking({
    this.id,
    required this.slotId,
    required this.catId,
    required this.ownerId,
    this.queueNumber,
    this.status = 'menunggu',
    this.notes,
    this.createdAt,
    this.catName,
    this.catPhotoUrl,
    this.serviceName,
    this.servicePrice,
    this.petshopName,
    this.slotDate,
    this.slotTime,
    this.slotEndTime,
    this.hasReview = false,
    this.checkInAt,
    this.checkOutAt,
    this.assignedDoctorId,
    this.doctorName,
    this.confirmedByName,
    this.confirmedAt,
  });

  Map<String, dynamic> toJson() => {
        'slot_id': slotId,
        'cat_id': catId,
        'owner_id': ownerId,
        'notes': notes,
      };

  /// Parsing hasil query bersarang. Mendukung dua bentuk:
  /// - baru : bookings -> mitra_services / mitras / service_slots (langsung)
  /// - lama : bookings -> service_slots -> petshop_services -> petshops
  factory Booking.fromJoinedJson(Map<String, dynamic> json) {
    final cat = json['cats'] as Map<String, dynamic>?;
    final slot = json['service_slots'] as Map<String, dynamic>?;
    final service = (json['mitra_services'] ??
        slot?['mitra_services'] ??
        slot?['petshop_services']) as Map<String, dynamic>?;
    final shop = (json['mitras'] ??
        service?['mitras'] ??
        service?['petshops']) as Map<String, dynamic>?;
    final reviews = json['reviews'];

    // Salinan yang disimpan saat booking dibuat dipakai lebih dulu, supaya
    // riwayat tetap utuh walau layanan atau jadwalnya sudah dihapus Mitra.
    final slotDateRaw = (json['slot_date'] ?? slot?['date']) as String?;

    return Booking(
      id: json['id'] as String?,
      slotId: (json['slot_id'] as String?) ?? '',
      catId: json['cat_id'] as String,
      ownerId: json['owner_id'] as String,
      queueNumber: json['queue_number'] as int?,
      status: json['status'] as String? ?? 'menunggu',
      notes: json['notes'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      catName: cat?['name'] as String?,
      catPhotoUrl: cat?['photo_url'] as String?,
      serviceName:
          (json['service_name'] as String?) ?? (service?['name'] as String?),
      servicePrice: ((json['service_price'] as num?) ??
              (service?['price'] as num?))
          ?.toDouble(),
      petshopName: shop?['name'] as String?,
      slotDate: slotDateRaw != null ? DateTime.parse(slotDateRaw) : null,
      slotTime: (json['slot_start_time'] as String?) ??
          (slot?['start_time'] as String?),
      slotEndTime:
          (json['slot_end_time'] as String?) ?? (slot?['end_time'] as String?),
      hasReview: reviews is List ? reviews.isNotEmpty : reviews != null,
      checkInAt: json['check_in_at'] != null
          ? DateTime.tryParse(json['check_in_at'] as String)
          : null,
      checkOutAt: json['check_out_at'] != null
          ? DateTime.tryParse(json['check_out_at'] as String)
          : null,
      assignedDoctorId: json['assigned_doctor_id'] as String?,
      confirmedAt: json['confirmed_at'] != null
          ? DateTime.tryParse(json['confirmed_at'] as String)
          : null,
    );
  }

  /// Salinan booking dengan data dokter / penerima diperbarui.
  /// [clearDoctor] true mengosongkan dokter (nilai null biasa berarti "tidak diubah").
  Booking copyWithStaff({
    String? assignedDoctorId,
    String? doctorName,
    String? confirmedByName,
    DateTime? confirmedAt,
    bool clearDoctor = false,
  }) {
    return Booking(
      id: id,
      slotId: slotId,
      catId: catId,
      ownerId: ownerId,
      queueNumber: queueNumber,
      status: status,
      notes: notes,
      createdAt: createdAt,
      catName: catName,
      catPhotoUrl: catPhotoUrl,
      serviceName: serviceName,
      servicePrice: servicePrice,
      petshopName: petshopName,
      slotDate: slotDate,
      slotTime: slotTime,
      slotEndTime: slotEndTime,
      hasReview: hasReview,
      checkInAt: checkInAt,
      checkOutAt: checkOutAt,
      assignedDoctorId:
          clearDoctor ? null : (assignedDoctorId ?? this.assignedDoctorId),
      doctorName: clearDoctor ? null : (doctorName ?? this.doctorName),
      confirmedByName: confirmedByName ?? this.confirmedByName,
      confirmedAt: confirmedAt ?? this.confirmedAt,
    );
  }

  /// Sudah ada dokter yang menangani (klinik).
  bool get hasDoctor => assignedDoctorId != null && assignedDoctorId!.isNotEmpty;

  /// "13:30 – 17:30" (atau cuma "13:30" kalau jam selesai tidak ada).
  String? get slotRangeLabel {
    if (slotTime == null) return null;
    String hm(String t) => t.length >= 5 ? t.substring(0, 5) : t;
    final start = hm(slotTime!);
    if (slotEndTime == null) return start;
    return '$start – ${hm(slotEndTime!)}';
  }

  String get statusLabel {
    switch (status) {
      case 'menunggu':
        return 'Menunggu';
      case 'dikonfirmasi':
        return 'Dikonfirmasi';
      case 'dilayani':
        return isStay ? 'Sedang Menginap' : 'Sedang Dilayani';
      case 'selesai':
        return 'Selesai';
      case 'dibatalkan':
        return 'Dibatalkan';
      case 'ditolak':
        return 'Ditolak';
      case 'kedaluwarsa':
        return 'Kedaluwarsa';
      default:
        return status;
    }
  }

  /// Status yang masih dianggap "berjalan" (belum final) -- dipakai buat
  /// filter "Aktif" di sisi mitra & buat hitung posisi antrian.
  bool get isOngoing =>
      status == 'menunggu' || status == 'dikonfirmasi' || status == 'dilayani';

  bool get canReview => status == 'selesai' && !hasReview;
  bool get canCancel => status == 'menunggu';

  // ---------- Booking menginap (PAW_HOTEL) ----------
  // Tidak punya slot; memakai tanggal check-in dan check-out.

  bool get isStay => slotId.isEmpty && checkInAt != null && checkOutAt != null;

  static DateTime _wibDay(DateTime t) {
    final w = t.toUtc().add(const Duration(hours: 7));
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// Jumlah malam (selisih tanggal WIB check-in dan check-out).
  int? get nights => !isStay
      ? null
      : _wibDay(checkOutAt!).difference(_wibDay(checkInAt!)).inDays;

  /// Tanggal check-in dan check-out (WIB), untuk perbandingan per hari.
  DateTime? get checkInDayWib => checkInAt == null ? null : _wibDay(checkInAt!);
  DateTime? get checkOutDayWib =>
      checkOutAt == null ? null : _wibDay(checkOutAt!);

  /// "6 Okt – 9 Okt 2026 • 3 malam"
  String? get stayLabel {
    if (!isStay) return null;
    const m = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final a = checkInDayWib!;
    final b = checkOutDayWib!;
    final from = a.year == b.year
        ? '${a.day} ${m[a.month - 1]}'
        : '${a.day} ${m[a.month - 1]} ${a.year}';
    return '$from – ${b.day} ${m[b.month - 1]} ${b.year} • ${nights ?? 0} malam';
  }

  /// Harga layanan; untuk booking menginap dikali jumlah malam
  /// (harga layanan hotel dihitung per malam).
  double? get estimatedTotal => servicePrice == null
      ? null
      : (isStay ? servicePrice! * (nights ?? 1) : servicePrice);
}

/// Ulasan sebuah petshop lengkap dengan info kucing, layanan, & nama
/// pengulas -- dipakai buat nampilin daftar ulasan di halaman detail
/// petshop (FR-17). Beda dari [Review] yang dipakai pas ngirim ulasan
/// baru (cuma butuh rating & comment, gak perlu info tambahan).
///
/// Data diambil lewat RPC get_petshop_reviews (bukan select biasa),
/// karena kalau lewat select nested join ke tabel bookings, RLS bikin
/// hasilnya kosong buat orang yang bukan pemilik booking atau mitra
/// toko -- padahal ulasan harusnya publik, kayak Google Maps.
class PetshopReview {
  final String id;
  final int rating;
  final String? comment;
  final DateTime? createdAt;
  final String? catName;
  final String? serviceName;
  final String? reviewerName;

  PetshopReview({
    required this.id,
    required this.rating,
    this.comment,
    this.createdAt,
    this.catName,
    this.serviceName,
    this.reviewerName,
  });

  factory PetshopReview.fromRow(Map<String, dynamic> json) => PetshopReview(
        id: json['id'] as String,
        rating: json['rating'] as int,
        comment: json['comment'] as String?,
        createdAt: json['created_at'] != null
            ? DateTime.parse(json['created_at'] as String)
            : null,
        catName: json['cat_name'] as String?,
        serviceName: json['service_name'] as String?,
        reviewerName: json['reviewer_name'] as String?,
      );
}

class Review {
  final String? id;
  final String bookingId;
  final int rating;
  final String? comment;

  Review({
    this.id,
    required this.bookingId,
    required this.rating,
    this.comment,
  });

  factory Review.fromJson(Map<String, dynamic> json) => Review(
        id: json['id'] as String?,
        bookingId: json['booking_id'] as String,
        rating: json['rating'] as int,
        comment: json['comment'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'booking_id': bookingId,
        'rating': rating,
        'comment': comment,
      };
}