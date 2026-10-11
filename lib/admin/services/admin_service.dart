import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/promo/models/promo_banner.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

class AdminStats {
  final int totalUsers;
  final int totalOwners;
  final int totalMitra;
  final int totalAdmins;
  final int petshopApproved;
  final int petshopPending;
  final int petshopRejected;
  final int totalBookings;
  final int totalCats;

  AdminStats({
    required this.totalUsers,
    required this.totalOwners,
    required this.totalMitra,
    required this.totalAdmins,
    required this.petshopApproved,
    required this.petshopPending,
    required this.petshopRejected,
    required this.totalBookings,
    required this.totalCats,
  });
}

class AdminService {
  Future<String?> get _uid async => supabase.auth.currentUser?.id;

  // ---------- FR-28: monitoring ----------
  Future<AdminStats> getStats() async {
    final profiles = await supabase.from('profiles').select('role');
    final petshops = await supabase.from('petshops').select('status');
    final bookingsCount = await supabase.from('bookings').select('id').count();
    final catsCount = await supabase.from('cats').select('id').count();

    final profileList = (profiles as List).cast<Map<String, dynamic>>();
    final petshopList = (petshops as List).cast<Map<String, dynamic>>();

    return AdminStats(
      totalUsers: profileList.length,
      totalOwners:
          profileList.where((p) => p['role'] == 'pemilik_kucing').length,
      totalMitra: profileList.where((p) => p['role'] == 'petshop').length,
      totalAdmins: profileList
          .where((p) => p['role'] == 'admin' || p['role'] == 'super_admin')
          .length,
      petshopApproved:
          petshopList.where((p) => p['status'] == 'approved').length,
      petshopPending:
          petshopList.where((p) => p['status'] == 'pending').length,
      petshopRejected:
          petshopList.where((p) => p['status'] == 'rejected').length,
      totalBookings: bookingsCount.count,
      totalCats: catsCount.count,
    );
  }

  // ---------- FR-27: approve/reject petshop ----------
  Future<List<Petshop>> getPetshopsByStatus(String status) async {
    final res = await supabase
        .from('petshops')
        .select()
        .eq('status', status)
        .order('created_at', ascending: false);
    return (res as List)
        .map((e) => Petshop.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approvePetshop(String petshopId) async {
    final uid = await _uid;
    await supabase.from('petshops').update({
      'status': 'approved',
      'approved_by': uid,
      'approved_at': DateTime.now().toIso8601String(),
    }).eq('id', petshopId);
  }

  Future<void> rejectPetshop(String petshopId) async {
    final uid = await _uid;
    await supabase.from('petshops').update({
      'status': 'rejected',
      'approved_by': uid,
      'approved_at': DateTime.now().toIso8601String(),
    }).eq('id', petshopId);
  }

  /// FR-31: hanya boleh dipanggil dari UI Super Admin.
  /// RLS di database juga menolak kalau yang manggil bukan super_admin,
  /// jadi ini aman walau tombolnya somehow ke-trigger dari role lain.
  Future<void> deletePetshopPermanently(String petshopId) async {
    await supabase.from('petshops').delete().eq('id', petshopId);
  }

  /// Jam operasional buat ditampilkan pas Admin review pengajuan toko.
  /// Query sama persis kayak punya MitraService, tapi sengaja
  /// diduplikasi di sini -- AdminService berdiri sendiri, gak
  /// bergantung ke service milik role lain.
  Future<List<OperatingHour>> getOperatingHours(String petshopId) async {
    final res = await supabase
        .from('petshop_operating_hours')
        .select()
        .eq('petshop_id', petshopId)
        .order('day_of_week');
    return (res as List)
        .map((e) => OperatingHour.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ---------- FR-29: kelola akun Admin (Super Admin saja) ----------
  /// Sengaja gak nampilin akun yang lagi login sendiri -- gak ada aksi
  /// yang relevan buat diri sendiri di layar ini.
  Future<List<Map<String, dynamic>>> getAdmins() async {
    final myId = await _uid;
    final res = await supabase
        .from('profiles')
        .select()
        .inFilter('role', ['admin', 'super_admin'])
        .order('created_at');
    final list = (res as List).cast<Map<String, dynamic>>();
    return list.where((p) => p['id'] != myId).toList();
  }

  /// Cari akun yang BUKAN admin, buat dipromosikan.
  /// (Masih disediakan buat kasus khusus, tapi UI utama sekarang
  /// pakai [createAdmin] buat bikin akun baru langsung.)
  Future<List<Map<String, dynamic>>> searchPromotableUsers(
      String keyword) async {
    if (keyword.trim().isEmpty) return [];
    final res = await supabase
        .from('profiles')
        .select()
        .ilike('username', '%${keyword.trim()}%')
        .inFilter('role', ['pemilik_kucing', 'petshop']).limit(10);
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<void> promoteToAdmin(String userId) async {
    final uid = await _uid;
    await supabase.from('profiles').update({
      'role': 'admin',
      'created_by': uid,
    }).eq('id', userId);
  }

  Future<void> toggleAdminActive(String userId, bool isActive) async {
    await supabase
        .from('profiles')
        .update({'is_active': isActive}).eq('id', userId);
  }

  /// Turunkan kembali jadi Pemilik Kucing biasa (bukan hapus akun).
  Future<void> demoteAdmin(String userId) async {
    await supabase
        .from('profiles')
        .update({'role': 'pemilik_kucing'}).eq('id', userId);
  }

  // ---------- Create / block / unblock / delete akun admin ----------
  // Semua ini nyentuh Supabase Auth (bukan cuma tabel profiles), jadi
  // dijalankan lewat Edge Function 'manage-admin' yang pegang
  // service_role key di server -- bukan di app Flutter ini.
  Future<Map<String, dynamic>> _callManageAdmin(
      Map<String, dynamic> body) async {
    final res = await supabase.functions.invoke('manage-admin', body: body);
    final data = res.data;
    if (res.status != 200) {
      final message = (data is Map && data['error'] != null)
          ? data['error'] as String
          : 'Gagal memproses permintaan';
      throw Exception(message);
    }
    return (data as Map).cast<String, dynamic>();
  }

  /// Bikin akun admin baru langsung (bukan promosikan user lama).
  Future<void> createAdmin({
    required String email,
    required String password,
    required String username,
  }) async {
    await _callManageAdmin({
      'action': 'create',
      'email': email,
      'password': password,
      'username': username,
    });
  }

  /// Blokir akun -- beneran dicegah login (bukan cuma flag tampilan).
  /// Pas dia coba login, Supabase Auth bakal nolak dengan pesan akun
  /// diblokir.
  Future<void> blockAdmin(String userId) async {
    await _callManageAdmin({'action': 'block', 'userId': userId});
  }

  Future<void> unblockAdmin(String userId) async {
    await _callManageAdmin({'action': 'unblock', 'userId': userId});
  }

  /// Hapus akun admin PERMANEN, termasuk akun login-nya di Supabase Auth.
  /// Tidak bisa dibatalkan.
  Future<void> deleteAdminPermanently(String userId) async {
    await _callManageAdmin({'action': 'delete', 'userId': userId});
  }

  // ---------- Banner promosi (admin & super admin) ----------
  // RLS di database membatasi tulis/hapus hanya untuk admin; jadi aman
  // walau method ini somehow dipanggil dari role lain.
  static const _bannerBucket = 'promo-banners';

  Future<List<PromoBanner>> getAllBanners() async {
    final res = await supabase
        .from('promo_banners')
        .select()
        .order('sort_order')
        .order('created_at');
    return (res as List)
        .map((e) => PromoBanner.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// [jpegBytes] harus sudah diproses jadi 1280x720 (lihat
  /// banner_image_processor.dart).
  Future<void> uploadBanner(Uint8List jpegBytes, {required int sortOrder}) async {
    final uid = await _uid;
    final path = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bucket = supabase.storage.from(_bannerBucket);

    await bucket.uploadBinary(
      path,
      jpegBytes,
      fileOptions: const FileOptions(contentType: 'image/jpeg'),
    );
    try {
      await supabase.from('promo_banners').insert({
        'image_url': bucket.getPublicUrl(path),
        'storage_path': path,
        'sort_order': sortOrder,
        'created_by': uid,
      });
    } catch (_) {
      // Jangan tinggalkan file yatim kalau insert baris gagal.
      await bucket.remove([path]);
      rethrow;
    }
  }

  Future<void> setBannerActive(String id, bool isActive) async {
    await supabase
        .from('promo_banners')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<void> deleteBanner(PromoBanner banner) async {
    await supabase.from('promo_banners').delete().eq('id', banner.id);
    await supabase.storage.from(_bannerBucket).remove([banner.storagePath]);
  }
}