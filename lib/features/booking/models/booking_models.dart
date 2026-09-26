/// Model untuk modul petshop & booking (FR-16 s.d. FR-22)
library;

class Petshop {
  final String id;
  final String name;
  final String? phoneNumber;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? description;
  final String? photoUrl;
  final String? logoUrl;
  final List<String> galleryPhotoUrls;
  final String status;
  final double? avgRating;
  final int reviewCount;

  Petshop({
    required this.id,
    required this.name,
    this.phoneNumber,
    this.address,
    this.latitude,
    this.longitude,
    this.description,
    this.photoUrl,
    this.logoUrl,
    this.galleryPhotoUrls = const [],
    this.status = 'approved',
    this.avgRating,
    this.reviewCount = 0,
  });

  factory Petshop.fromJson(Map<String, dynamic> json) => Petshop(
        id: json['id'] as String,
        name: json['name'] as String,
        phoneNumber: json['phone_number'] as String?,
        address: json['address'] as String?,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        description: json['description'] as String?,
        photoUrl: json['photo_url'] as String?,
        logoUrl: json['logo_url'] as String?,
        galleryPhotoUrls: json['gallery_photo_urls'] != null
            ? List<String>.from(json['gallery_photo_urls'] as List)
            : const [],
        status: json['status'] as String? ?? 'approved',
      );

  /// Foto utama buat ditampilkan di kartu/list -- prioritaskan logo,
  /// baru foto galeri pertama, baru photo_url lama (backward-compat).
  String? get displayImageUrl =>
      logoUrl ?? (galleryPhotoUrls.isNotEmpty ? galleryPhotoUrls.first : photoUrl);
}

class OperatingHour {
  final int dayOfWeek; // 0=Senin .. 6=Minggu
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

  factory OperatingHour.fromJson(Map<String, dynamic> json) => OperatingHour(
        dayOfWeek: json['day_of_week'] as int,
        isClosed: json['is_closed'] as bool? ?? false,
        is24h: json['is_24h'] as bool? ?? false,
        openTime: json['open_time'] as String?,
        closeTime: json['close_time'] as String?,
      );

  Map<String, dynamic> toJson(String petshopId) => {
        'petshop_id': petshopId,
        'day_of_week': dayOfWeek,
        'is_closed': isClosed,
        'is_24h': is24h,
        'open_time': isClosed || is24h ? null : openTime,
        'close_time': isClosed || is24h ? null : closeTime,
      };
}

class PetshopService {
  final String id;
  final String petshopId;
  final String name;
  final double price;
  final int? durationMinutes;
  final bool isActive;

  PetshopService({
    required this.id,
    required this.petshopId,
    required this.name,
    required this.price,
    this.durationMinutes,
    this.isActive = true,
  });

  factory PetshopService.fromJson(Map<String, dynamic> json) => PetshopService(
        id: json['id'] as String,
        petshopId: json['petshop_id'] as String,
        name: json['name'] as String,
        price: (json['price'] as num).toDouble(),
        durationMinutes: json['duration_minutes'] as int?,
        isActive: json['is_active'] as bool? ?? true,
      );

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

class ServiceSlot {
  final String id;
  final String serviceId;
  final DateTime date;
  final String startTime; // "HH:mm:ss"
  final int maxCapacity;
  final int bookedCount; // dihitung dari tabel bookings, bukan kolom tersimpan

  ServiceSlot({
    required this.id,
    required this.serviceId,
    required this.date,
    required this.startTime,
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
        maxCapacity: json['max_capacity'] as int? ?? 1,
        bookedCount: bookedCount,
      );

  String get timeLabel =>
      startTime.length >= 5 ? startTime.substring(0, 5) : startTime;

  bool get isFull => bookedCount >= maxCapacity;
  int get remaining => (maxCapacity - bookedCount).clamp(0, maxCapacity);
}

class Booking {
  final String? id;
  final String slotId;
  final String catId;
  final String ownerId;
  final int? queueNumber;
  final String status; // menunggu / dilayani / selesai / dibatalkan
  final String? notes;
  final DateTime? createdAt;

  // Data hasil join, buat ditampilkan di riwayat
  final String? catName;
  final String? catPhotoUrl;
  final String? serviceName;
  final String? petshopName;
  final DateTime? slotDate;
  final String? slotTime;
  final bool hasReview;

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
    this.petshopName,
    this.slotDate,
    this.slotTime,
    this.hasReview = false,
  });

  Map<String, dynamic> toJson() => {
        'slot_id': slotId,
        'cat_id': catId,
        'owner_id': ownerId,
        'notes': notes,
      };

  /// Parsing hasil query bersarang:
  /// bookings -> service_slots -> petshop_services -> petshops
  factory Booking.fromJoinedJson(Map<String, dynamic> json) {
    final cat = json['cats'] as Map<String, dynamic>?;
    final slot = json['service_slots'] as Map<String, dynamic>?;
    final service = slot?['petshop_services'] as Map<String, dynamic>?;
    final shop = service?['petshops'] as Map<String, dynamic>?;
    final reviews = json['reviews'];

    return Booking(
      id: json['id'] as String?,
      slotId: json['slot_id'] as String,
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
      serviceName: service?['name'] as String?,
      petshopName: shop?['name'] as String?,
      slotDate: slot?['date'] != null
          ? DateTime.parse(slot!['date'] as String)
          : null,
      slotTime: slot?['start_time'] as String?,
      hasReview: reviews is List ? reviews.isNotEmpty : reviews != null,
    );
  }

  String get statusLabel {
    switch (status) {
      case 'menunggu':
        return 'Menunggu';
      case 'dilayani':
        return 'Sedang Dilayani';
      case 'selesai':
        return 'Selesai';
      case 'dibatalkan':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  bool get canReview => status == 'selesai' && !hasReview;
  bool get canCancel => status == 'menunggu';
}

/// Ulasan sebuah petshop lengkap dengan info kucing & layanan --
/// dipakai buat nampilin daftar ulasan di halaman detail petshop (FR-17).
/// Beda dari [Review] yang dipakai pas ngirim ulasan baru (cuma butuh
/// rating & comment, gak perlu info tambahan).
class PetshopReview {
  final String id;
  final int rating;
  final String? comment;
  final DateTime? createdAt;
  final String? catName;
  final String? serviceName;

  PetshopReview({
    required this.id,
    required this.rating,
    this.comment,
    this.createdAt,
    this.catName,
    this.serviceName,
  });

  factory PetshopReview.fromJoinedJson(Map<String, dynamic> json) {
    final booking = json['bookings'] as Map<String, dynamic>?;
    final cat = booking?['cats'] as Map<String, dynamic>?;
    final slot = booking?['service_slots'] as Map<String, dynamic>?;
    final service = slot?['petshop_services'] as Map<String, dynamic>?;

    return PetshopReview(
      id: json['id'] as String,
      rating: json['rating'] as int,
      comment: json['comment'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
      catName: cat?['name'] as String?,
      serviceName: service?['name'] as String?,
    );
  }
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