/// Model katalog dokter hewan (dibaca dari RPC catalog_vets / catalog_vet_detail).

/// ASUMSI: day_of_week 0 = Minggu. Samakan dengan data jadwal di aplikasi
/// (kalau 0 = Senin, ubah urutan list ini).
const kVetDayNames = [
  'Minggu',
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
];

List<String> _strList(dynamic v) =>
    v is List ? [for (final e in v) '$e'] : const <String>[];

/// "09:00:00" -> "09:00"
String _hhmm(dynamic v) {
  final s = '${v ?? ''}';
  return s.length >= 5 ? s.substring(0, 5) : s;
}

/// "drh. Nama" -- pakai title_name bila ada, kalau tidak tambahkan "drh."
/// kecuali nama sudah diawali "drh".
String vetDisplayName(String? title, String name) {
  final t = title?.trim() ?? '';
  final prefix = t.isNotEmpty
      ? t
      : (RegExp(r'^drh\.?\s', caseSensitive: false).hasMatch(name)
          ? ''
          : 'drh.');
  return '$prefix $name'.trim();
}

class VetClinic {
  final String id;
  final String name;
  final String? address;
  final String? logoUrl;
  final double? latitude;
  final double? longitude;

  const VetClinic({
    required this.id,
    required this.name,
    this.address,
    this.logoUrl,
    this.latitude,
    this.longitude,
  });

  factory VetClinic.fromJson(Map<String, dynamic> j) => VetClinic(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        address: j['address'] as String?,
        logoUrl: j['logo_url'] as String?,
        latitude: (j['latitude'] as num?)?.toDouble(),
        longitude: (j['longitude'] as num?)?.toDouble(),
      );

  bool get hasLocation =>
      latitude != null &&
      longitude != null &&
      !(latitude == 0 && longitude == 0);
}

List<VetClinic> _clinics(dynamic v) => v is List
    ? [
        for (final e in v)
          VetClinic.fromJson(Map<String, dynamic>.from(e as Map)),
      ]
    : const <VetClinic>[];

/// Satu baris di daftar katalog.
class VetSummary {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? titleName;
  final String? specialization;
  final int? experienceYears;
  final List<String> serviceTypes;
  final bool hasSchedule;
  final double? avgRating;
  final int reviewCount;
  final List<VetClinic> clinics;

  const VetSummary({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.titleName,
    this.specialization,
    this.experienceYears,
    this.serviceTypes = const [],
    this.hasSchedule = false,
    this.avgRating,
    this.reviewCount = 0,
    this.clinics = const [],
  });

  factory VetSummary.fromJson(Map<String, dynamic> j) => VetSummary(
        id: '${j['vet_id']}',
        name: '${j['vet_name'] ?? ''}',
        avatarUrl: j['avatar_url'] as String?,
        titleName: j['title_name'] as String?,
        specialization: j['specialization'] as String?,
        experienceYears: (j['experience_years'] as num?)?.toInt(),
        serviceTypes: _strList(j['service_types']),
        hasSchedule: j['has_schedule'] == true,
        avgRating: (j['avg_rating'] as num?)?.toDouble(),
        reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
        clinics: _clinics(j['clinics']),
      );

  String get displayName => vetDisplayName(titleName, name);
  String get specializationLabel =>
      (specialization == null || specialization!.trim().isEmpty)
          ? 'Dokter Hewan Umum'
          : specialization!.trim();
}

class VetSchedule {
  final int dayOfWeek;
  final String start;
  final String end;
  final String mitraName;

  const VetSchedule({
    required this.dayOfWeek,
    required this.start,
    required this.end,
    required this.mitraName,
  });

  factory VetSchedule.fromJson(Map<String, dynamic> j) => VetSchedule(
        dayOfWeek: (j['day_of_week'] as num?)?.toInt() ?? 0,
        start: _hhmm(j['start_time']),
        end: _hhmm(j['end_time']),
        mitraName: '${j['mitra_name'] ?? ''}',
      );

  String get dayName => dayOfWeek >= 0 && dayOfWeek < kVetDayNames.length
      ? kVetDayNames[dayOfWeek]
      : '-';
}

class VetService {
  final String mitraId;
  final String name;
  final double? price;
  final int? durationMinutes;

  const VetService({
    required this.mitraId,
    required this.name,
    this.price,
    this.durationMinutes,
  });

  factory VetService.fromJson(Map<String, dynamic> j) => VetService(
        mitraId: '${j['mitra_id']}',
        name: '${j['name'] ?? ''}',
        price: (j['price'] as num?)?.toDouble(),
        durationMinutes: (j['duration_minutes'] as num?)?.toInt(),
      );
}

/// Detail satu dokter.
class VetDetail {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? titleName;
  final String? specialization;
  final int? experienceYears;
  final String? bio;
  final String? university;
  final int? graduationYear;
  final List<String> languages;
  final List<String> serviceTypes;
  final double? avgRating;
  final int reviewCount;
  final List<VetClinic> clinics;
  final List<VetSchedule> schedules;
  final List<VetService> services;

  const VetDetail({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.titleName,
    this.specialization,
    this.experienceYears,
    this.bio,
    this.university,
    this.graduationYear,
    this.languages = const [],
    this.serviceTypes = const [],
    this.avgRating,
    this.reviewCount = 0,
    this.clinics = const [],
    this.schedules = const [],
    this.services = const [],
  });

  factory VetDetail.fromJson(Map<String, dynamic> j) => VetDetail(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        avatarUrl: j['avatar_url'] as String?,
        titleName: j['title_name'] as String?,
        specialization: j['specialization'] as String?,
        experienceYears: (j['experience_years'] as num?)?.toInt(),
        bio: j['bio'] as String?,
        university: j['university'] as String?,
        graduationYear: (j['graduation_year'] as num?)?.toInt(),
        languages: _strList(j['languages']),
        serviceTypes: _strList(j['service_types']),
        avgRating: (j['avg_rating'] as num?)?.toDouble(),
        reviewCount: (j['review_count'] as num?)?.toInt() ?? 0,
        clinics: _clinics(j['clinics']),
        schedules: [
          for (final e in (j['schedules'] as List? ?? const []))
            VetSchedule.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
        services: [
          for (final e in (j['services'] as List? ?? const []))
            VetService.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );

  String get displayName => vetDisplayName(titleName, name);
  String get specializationLabel =>
      (specialization == null || specialization!.trim().isEmpty)
          ? 'Dokter Hewan Umum'
          : specialization!.trim();
  bool get hasSchedule => schedules.isNotEmpty;
}
