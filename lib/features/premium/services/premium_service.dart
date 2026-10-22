import 'package:pawku/core/supabase_client.dart';

/// Status premium akun yang sedang login (dari fungsi database my_premium).
///
/// Premium melekat ke AKUN: satu langganan berlaku untuk semua Mitra milik
/// akun itu. Premium yang kedaluwarsa otomatis dianggap tidak aktif.
class PremiumStatus {
  /// free / trial / premium (nilai mentah di profil)
  final String tier;
  final DateTime? expiresAt;

  /// Premium atau percobaan gratis yang MASIH berlaku sekarang.
  final bool active;

  /// Akun ini masih boleh memakai percobaan gratis (sekali per akun).
  final bool trialAvailable;

  const PremiumStatus({
    this.tier = 'free',
    this.expiresAt,
    this.active = false,
    this.trialAvailable = false,
  });

  factory PremiumStatus.fromRow(Map<String, dynamic> row) => PremiumStatus(
        tier: (row['tier'] as String?) ?? 'free',
        expiresAt: row['expires_at'] != null
            ? DateTime.tryParse(row['expires_at'] as String)?.toLocal()
            : null,
        active: row['premium_active'] as bool? ?? false,
        trialAvailable: row['trial_available'] as bool? ?? false,
      );

  /// Sedang memakai percobaan gratis.
  bool get isTrial => active && tier == 'trial';

  /// Pernah premium/percobaan tapi sudah berakhir.
  bool get expired => !active && expiresAt != null;

  /// Sisa hari (dibulatkan ke atas); null kalau tidak aktif.
  int? get daysLeft {
    if (!active || expiresAt == null) return null;
    final d = expiresAt!.difference(DateTime.now());
    if (d.inMinutes <= 0) return 0;
    return (d.inMinutes / (60 * 24)).ceil();
  }
}

/// Satu paket langganan (tabel premium_plans; harga bisa diubah admin).
class PremiumPlan {
  final String id;
  final String code;
  final String name;
  final int durationDays;
  final int price;
  final String? description;

  const PremiumPlan({
    required this.id,
    required this.code,
    required this.name,
    required this.durationDays,
    required this.price,
    this.description,
  });

  factory PremiumPlan.fromJson(Map<String, dynamic> json) => PremiumPlan(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        durationDays: json['duration_days'] as int,
        price: (json['price'] as num).toInt(),
        description: json['description'] as String?,
      );

  /// "30 hari", atau "12 bulan" untuk paket tahunan.
  String get durationLabel {
    if (durationDays % 365 == 0) return '${durationDays ~/ 365} tahun';
    if (durationDays % 30 == 0) return '${durationDays ~/ 30} bulan';
    return '$durationDays hari';
  }
}

/// Semua pemanggilan terkait premium. Aturan sebenarnya (siapa boleh apa)
/// dijaga di database; app hanya menampilkannya.
class PremiumService {
  /// Status premium akun yang sedang login.
  Future<PremiumStatus> getMyStatus() async {
    final res = await supabase.rpc('my_premium');
    final list = res as List;
    if (list.isEmpty) return const PremiumStatus();
    return PremiumStatus.fromRow(list.first as Map<String, dynamic>);
  }

  /// Paket yang aktif, urut sesuai sort_order.
  Future<List<PremiumPlan>> getPlans() async {
    final res = await supabase
        .from('premium_plans')
        .select()
        .eq('is_active', true)
        .order('sort_order');
    return (res as List)
        .map((e) => PremiumPlan.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Mulai percobaan gratis 7 hari (sekali per akun). Database melempar
  /// PostgrestException dengan pesan jelas kalau sudah pernah dipakai atau
  /// akun sudah premium.
  Future<PremiumStatus> startTrial() async {
    await supabase.rpc('start_premium_trial');
    return getMyStatus();
  }

  /// Id semua Mitra yang bisa menerima booking online (pemiliknya premium),
  /// dalam SATU panggilan -- dipakai halaman Cari Petshop untuk memberi label.
  /// Kalau gagal, null (artinya: jangan tampilkan label apa pun).
  Future<Set<String>?> getBookingEnabledMitraIds() async {
    try {
      final res = await supabase.rpc('mitras_booking_enabled_ids');
      return (res as List).map((e) => '$e').toSet();
    } catch (_) {
      return null;
    }
  }

  /// Catat bahwa pemilik kucing mengetuk layanan Mitra yang belum premium.
  /// Fire-and-forget: gagal dicatat tidak boleh mengganggu pengguna. Database
  /// membatasi satu catatan per user, per Mitra, per hari.
  Future<void> logBookingInterest(String mitraId, String? serviceId) async {
    try {
      await supabase.rpc('log_booking_interest', params: {
        'p_mitra_id': mitraId,
        'p_service_id': serviceId,
      });
    } catch (_) {}
  }

  /// Jumlah pemilik kucing berbeda yang tertarik memesan Mitra ini dalam
  /// [days] hari terakhir (hanya angka, tanpa nama). Hanya pemilik Mitra yang
  /// mendapat angka sungguhan. Null kalau gagal dimuat.
  Future<int?> getBookingInterestCount(String mitraId, {int days = 7}) async {
    try {
      final res = await supabase.rpc('my_booking_interest_count',
          params: {'p_mitra_id': mitraId, 'p_days': days});
      return (res as num).toInt();
    } catch (_) {
      return null;
    }
  }

  /// Apakah Mitra ini bisa menerima booking online (pemiliknya premium)?
  /// Kalau pengecekan gagal, dianggap bisa supaya pemilik kucing tidak
  /// terhalang oleh gangguan jaringan; database tetap memutuskan saat booking.
  Future<bool> isMitraBookingEnabled(String mitraId) async {
    try {
      final res = await supabase
          .rpc('mitra_booking_enabled', params: {'p_mitra_id': mitraId});
      return res == true;
    } catch (_) {
      return true;
    }
  }
}

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// "12 Nov 2026"
String formatTanggalId(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';