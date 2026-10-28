import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/premium/services/premium_service.dart';

/// Sumber data katalog layanan (Beranda dan layar Katalog).
class CatalogRepository {
  /// Semua layanan aktif dari Mitra yang sudah disetujui, lengkap dengan
  /// data toko, status premium, dan rating toko. Layanan dari Mitra premium
  /// ditaruh paling depan; di dalam tiap kelompok urutannya layanan terbaru
  /// dulu. Pengurutan lain (mis. rating tertinggi) dilakukan oleh pemakai.
  Future<List<CatalogService>> load() async {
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
    return [
      ...annotated.where((c) => c.isPremium == true),
      ...annotated.where((c) => c.isPremium != true),
    ];
  }

  /// Satu query lewat relasi mitra_services.mitra_id -> mitras.id.
  /// `!inner` + filter di tabel mitras memastikan hanya Mitra berstatus
  /// 'approved' yang ikut.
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