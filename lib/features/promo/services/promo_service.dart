// lib/features/promo/services/promo_service.dart
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/promo/models/promo_banner.dart';

/// Sisi user: hanya membaca banner yang aktif.
/// (Upload / hapus / aktifkan ada di AdminService.)
class PromoService {
  Future<List<PromoBanner>> getActiveBanners() async {
    final res = await supabase
        .from('promo_banners')
        .select()
        .eq('is_active', true)
        .order('sort_order')
        .order('created_at');
    return (res as List)
        .map((e) => PromoBanner.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}