import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

class CatService {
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

  Future<void> addCat(Cat cat) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) throw Exception('Belum login');
    await supabase.from('cats').insert({
      ...cat.toJson(),
      'owner_id': userId,
    });
  }

  Future<void> updateCat(String catId, Cat cat) async {
    await supabase.from('cats').update(cat.toJson()).eq('id', catId);
  }

  Future<void> deleteCat(String catId) async {
    await supabase.from('cats').delete().eq('id', catId);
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
          fileOptions: const FileOptions(upsert: true),
        );
    return supabase.storage.from('cat-photos').getPublicUrl(path);
  }
}