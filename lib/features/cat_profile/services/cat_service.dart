import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

/// Dilempar saat akun free mencoba menambah kucing melebihi batas.
class CatLimitReachedException implements Exception {
  final int limit;
  const CatLimitReachedException({this.limit = 2});

  @override
  String toString() => 'Batas $limit kucing untuk akun gratis sudah tercapai';
}

/// Kuota kucing user (hasil RPC my_cat_quota).
class CatQuota {
  final int count;
  final int? limit; // null = tanpa batas (premium)
  final bool premium;
  final bool canAdd;

  const CatQuota({
    required this.count,
    required this.limit,
    required this.premium,
    required this.canAdd,
  });

  factory CatQuota.fromJson(Map<String, dynamic> j) {
    return CatQuota(
      count: (j['cat_count'] as num?)?.toInt() ?? 0,
      limit: (j['cat_limit'] as num?)?.toInt(),
      premium: j['premium_active'] as bool? ?? false,
      canAdd: j['can_add'] as bool? ?? true,
    );
  }
}

class CatService {
  /// Naik setiap kali data kucing berubah (tambah / edit / hapus).
  /// Layar mana pun yang menampilkan data kucing cukup mendengarkan ini
  /// lalu memuat ulang, jadi tampilan langsung ikut berubah.
  static final ValueNotifier<int> catsVersion = ValueNotifier<int>(0);

  static void _notifyChanged() {
    catsVersion.value++;
  }

  Future<List<Cat>> getMyCats() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return [];
    final response = await supabase
        .from('cats')
        .select()
        .eq('owner_id', userId)
        .order('created_at');
    return (response as List)
        .map((e) => Cat.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Cat?> getCatById(String catId) async {
    final res =
        await supabase.from('cats').select().eq('id', catId).maybeSingle();
    if (res == null) return null;
    return Cat.fromJson(res);
  }

  /// Kuota kucing. Mengembalikan null kalau gagal dimuat; pemanggil
  /// menganggapnya boleh, karena penjaga sebenarnya ada di database.
  Future<CatQuota?> getQuota() async {
    try {
      final res = await supabase.rpc('my_cat_quota');
      final row = res is List ? (res.isEmpty ? null : res.first) : res;
      if (row == null) return null;
      return CatQuota.fromJson(Map<String, dynamic>.from(row as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> addCat(Cat cat) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');
    try {
      await supabase.from('cats').insert({
        ...cat.toJson(),
        'owner_id': userId,
      });
    } on PostgrestException catch (e) {
      if (e.message.contains('CAT_LIMIT_REACHED')) {
        final m = RegExp(r'maksimal (\d+)').firstMatch(e.message);
        throw CatLimitReachedException(
          limit: int.tryParse(m?.group(1) ?? '') ?? 2,
        );
      }
      rethrow;
    }
    _notifyChanged();
  }

  Future<void> updateCat(String catId, Cat cat) async {
    await supabase.from('cats').update(cat.toJson()).eq('id', catId);
    _notifyChanged();
  }

  Future<void> deleteCat(String catId) async {
    await supabase.from('cats').delete().eq('id', catId);
    _notifyChanged();
  }

  /// Upload foto ke bucket 'cat-photos', ditaro di folder per-user
  /// ({user_id}/{nama_file}) biar RLS storage bisa ngebatasin akses.
  Future<String> uploadPhoto(String localPath, String fileName) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');
    final path = '$userId/$fileName';
    await supabase.storage.from('cat-photos').upload(
          path,
          File(localPath),
          fileOptions: FileOptions(upsert: true),
        );
    return supabase.storage.from('cat-photos').getPublicUrl(path);
  }
}