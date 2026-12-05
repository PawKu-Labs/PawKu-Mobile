import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/vets/vet_models.dart';

/// Sumber data katalog dokter. Pola sama dengan CatalogRepository:
/// hasil disimpan sebentar di memori ([_ttl]); tarik-untuk-segarkan
/// memakai `list(force: true)`.
///
/// Data dibaca lewat fungsi database `catalog_vets` dan `catalog_vet_detail`
/// (security definer) supaya hanya kolom publik dokter terverifikasi yang
/// keluar. Lihat supabase/catalog_vets.sql.
class VetRepository {
  static List<VetSummary>? _cache;
  static DateTime? _cachedAt;
  static Future<List<VetSummary>>? _inflight;
  static const _ttl = Duration(seconds: 90);

  static void invalidate() {
    _cache = null;
    _cachedAt = null;
  }

  Future<List<VetSummary>> list({bool force = false}) {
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

    final f = _fetch().whenComplete(() => _inflight = null);
    _inflight = f;
    return f;
  }

  Future<List<VetSummary>> _fetch() async {
    final res = await supabase.rpc('catalog_vets');
    final out = [
      for (final row in (res as List))
        VetSummary.fromJson(Map<String, dynamic>.from(row as Map)),
    ];
    _cache = out;
    _cachedAt = DateTime.now();
    return out;
  }

  /// null = dokter tidak ditemukan / belum terverifikasi.
  Future<VetDetail?> detail(String vetId) async {
    final res = await supabase.rpc(
      'catalog_vet_detail',
      params: {'p_vet_id': vetId},
    );
    if (res == null) return null;
    return VetDetail.fromJson(Map<String, dynamic>.from(res as Map));
  }
}
