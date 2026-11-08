import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/premium/services/premium_service.dart';

/// Sumber data katalog layanan (Beranda dan layar Katalog).
///
/// Hasil disimpan sebentar di memori ([_ttl]) dan dipakai bersama oleh
/// Beranda dan layar Katalog, jadi membuka Katalog tepat setelah Beranda
/// tidak mengulang 3 panggilan ke server. Tarik-untuk-segarkan memakai
/// `load(force: true)`.
class CatalogRepository {
  static List<CatalogService>? _cache;
  static DateTime? _cachedAt;
  static Future<List<CatalogService>>? _inflight;
  static const _ttl = Duration(seconds: 90);

  /// Buang cache (mis. setelah Mitra mengubah layanan).
  static void invalidate() {
    _cache = null;
    _cachedAt = null;
  }

  /// Semua layanan aktif dari Mitra yang sudah disetujui, lengkap dengan
  /// data toko, status premium, dan rating toko. Layanan dari Mitra premium
  /// ditaruh paling depan; di dalam tiap kelompok urutannya layanan terbaru
  /// dulu. Pengurutan lain (rating, jarak) dilakukan oleh pemakai.
  Future<List<CatalogService>> load({bool force = false}) {
    final cached = _cache;
    final at = _cachedAt;
    if (!force &&
        cached != null &&
        at != null &&
        DateTime.now().difference(at) < _ttl) {
      return Future.value(cached);
    }
    final running = _inflight;
    if (!force && running != null) return running;

    final f = _fetchAll().whenComplete(() => _inflight = null);
    _inflight = f;
    return f;
  }

  Future<List<CatalogService>> _fetchAll() async {
    // Tiga panggilan jalan bersamaan.
    final (items, enabledIds, ratings) = await (
      _fetchServices(),
      PremiumService().getBookingEnabledMitraIds(),
      _fetchRatings(),
    ).wait;

    // enabledIds null = gagal dimuat -> status premium "tidak diketahui".
    final annotated = [
      for (final c in items)
        c
            .withPremium(enabledIds?.contains(c.petshop.id))
            .withRating(
              ratings[c.petshop.id]?.avg,
              ratings[c.petshop.id]?.count ?? 0,
            ),
    ];
    final result = [
      ...annotated.where((c) => c.isPremium == true),
      ...annotated.where((c) => c.isPremium != true),
    ];
    _cache = result;
    _cachedAt = DateTime.now();
    return result;
  }

  /// Satu query lewat relasi mitra_services.mitra_id -> mitras.id.
  /// `!inner` + filter di tabel mitras memastikan hanya Mitra berstatus
  /// 'approved' yang ikut. Kolom mitras sengaja tetap `*` karena halaman
  /// detail toko membaca deskripsi dan aturan dari objek ini.
  Future<List<CatalogService>> _fetchServices() async {
    final res = await supabase
        .from('mitra_services')
        .select('*, mitras!inner(*)')
        .eq('is_active', true)
        .eq('mitras.status', 'approved')
        .order('created_at', ascending: false)
        .limit(300);
    return (res as List)
        .map((e) => CatalogService.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Rata-rata rating dan jumlah ulasan SEMUA toko dalam satu panggilan
  /// (fungsi database mitras_rating_summary, security definer supaya
  /// ulasan tetap terbaca publik). Gagal = peta kosong, jadi katalog tetap
  /// tampil tanpa rating.
  Future<Map<String, ({double avg, int count})>> _fetchRatings() async {
    try {
      final res = await supabase.rpc('mitras_rating_summary');
      final out = <String, ({double avg, int count})>{};
      for (final row in (res as List)) {
        final m = row as Map<String, dynamic>;
        final avg = (m['avg_rating'] as num?)?.toDouble();
        if (avg == null) continue;
        out['${m['mitra_id']}'] = (
          avg: avg,
          count: (m['review_count'] as num?)?.toInt() ?? 0,
        );
      }
      return out;
    } catch (_) {
      return {};
    }
  }
}