import 'dart:typed_data';

/// Status pengajuan praktik dokter hewan (kolom vet_profiles.application_status).
class VetStatus {
  VetStatus._();

  static const String draft = 'draft';
  static const String pending = 'pending';
  static const String approved = 'approved';
  static const String rejected = 'rejected';
  static const String suspended = 'suspended';
}

/// Baris tabel vet_profiles milik user yang sedang login.
class VetApplication {
  final String id;
  final String userId;
  final String? titleName;
  final DateTime? birthDate;
  final String? gender;
  final String? strNumber;
  final String? sipNumber;
  final String? licenseIssuer;
  final DateTime? licenseExpiresAt;
  final String? university;
  final int? graduationYear;
  final String? specialization;
  final int? experienceYears;
  final String? bio;
  final List<String> languages;
  final List<String> serviceTypes;
  final List<String> documentPaths;
  final String status;
  final String? rejectionReason;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;

  const VetApplication({
    required this.id,
    required this.userId,
    required this.status,
    this.titleName,
    this.birthDate,
    this.gender,
    this.strNumber,
    this.sipNumber,
    this.licenseIssuer,
    this.licenseExpiresAt,
    this.university,
    this.graduationYear,
    this.specialization,
    this.experienceYears,
    this.bio,
    this.languages = const [],
    this.serviceTypes = const [],
    this.documentPaths = const [],
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
  });

  factory VetApplication.fromJson(Map<String, dynamic> j) {
    List<String> list(dynamic v) =>
        v is List ? v.map((e) => e.toString()).toList() : <String>[];
    DateTime? date(dynamic v) => v is String ? DateTime.tryParse(v) : null;
    int? integer(dynamic v) => v is num ? v.toInt() : null;

    return VetApplication(
      id: j['id'] as String,
      userId: j['user_id'] as String,
      status: (j['application_status'] as String?) ?? VetStatus.draft,
      titleName: j['title_name'] as String?,
      birthDate: date(j['birth_date']),
      gender: j['gender'] as String?,
      strNumber: j['str_number'] as String?,
      sipNumber: j['sip_number'] as String?,
      licenseIssuer: j['license_issuer'] as String?,
      licenseExpiresAt: date(j['license_expires_at']),
      university: j['university'] as String?,
      graduationYear: integer(j['graduation_year']),
      specialization: j['specialization'] as String?,
      experienceYears: integer(j['experience_years']),
      bio: j['bio'] as String?,
      languages: list(j['languages']),
      serviceTypes: list(j['service_types']),
      documentPaths: list(j['document_paths']),
      rejectionReason: j['rejection_reason'] as String?,
      submittedAt: date(j['submitted_at'])?.toLocal(),
      reviewedAt: date(j['reviewed_at'])?.toLocal(),
    );
  }

  bool get isDraft => status == VetStatus.draft;
  bool get isPending => status == VetStatus.pending;
  bool get isApproved => status == VetStatus.approved;
  bool get isRejected => status == VetStatus.rejected;
  bool get isSuspended => status == VetStatus.suspended;

  /// Form boleh dibuka kalau belum dikirim, ditolak, atau sudah disetujui
  /// (ubah profil). Saat pending atau suspended datanya dikunci.
  bool get canEdit => isDraft || isRejected || isApproved;
}

/// Isian form yang dikirim ke database (tanpa status dan dokumen).
class VetApplicationInput {
  final String? titleName;
  final DateTime? birthDate;
  final String? gender;
  final String? strNumber;
  final String? sipNumber;
  final String? licenseIssuer;
  final DateTime? licenseExpiresAt;
  final String? university;
  final int? graduationYear;
  final String? specialization;
  final int? experienceYears;
  final String? bio;
  final List<String> languages;
  final List<String> serviceTypes;

  const VetApplicationInput({
    this.titleName,
    this.birthDate,
    this.gender,
    this.strNumber,
    this.sipNumber,
    this.licenseIssuer,
    this.licenseExpiresAt,
    this.university,
    this.graduationYear,
    this.specialization,
    this.experienceYears,
    this.bio,
    this.languages = const [],
    this.serviceTypes = const [],
  });

  static String? _day(DateTime? d) {
    if (d == null) return null;
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  Map<String, dynamic> toJson() => {
        'title_name': titleName,
        'birth_date': _day(birthDate),
        'gender': gender,
        'str_number': strNumber,
        'sip_number': sipNumber,
        'license_issuer': licenseIssuer,
        'license_expires_at': _day(licenseExpiresAt),
        'university': university,
        'graduation_year': graduationYear,
        'specialization': specialization,
        'experience_years': experienceYears,
        'bio': bio,
        'languages': languages,
        'service_types': serviceTypes,
      };
}

/// File dokumen yang baru dipilih dan belum diunggah (isi file ada di memori).
class VetDocFile {
  final String name;
  final Uint8List bytes;

  const VetDocFile({required this.name, required this.bytes});

  int get size => bytes.length;
}