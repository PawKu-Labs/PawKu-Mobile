import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/vet_application/models/vet_application.dart';

/// Pengajuan praktik dokter hewan (tabel vet_profiles + bucket privat
/// 'vet-documents'). Alur: draft -> pending (kirim) -> approved / rejected.
///
/// Status hanya bisa berubah lewat RPC submit_vet_application() atau oleh admin
/// PawKu; trigger di database menolak perubahan status langsung dari klien.
class VetApplicationService {
  static const String _bucket = 'vet-documents';

  static const int maxDocs = 5;
  static const int maxBytes = 5 * 1024 * 1024;

  String get _uid {
    final id = supabase.auth.currentUser?.id;
    if (id == null) throw Exception('Belum login');
    return id;
  }

  /// Pengajuan milik user ini, atau null kalau belum pernah dibuat.
  Future<VetApplication?> getMine() async {
    final row = await supabase
        .from('vet_profiles')
        .select()
        .eq('user_id', _uid)
        .maybeSingle();
    return row == null ? null : VetApplication.fromJson(row);
  }

  /// Simpan draf / perubahan, lalu (opsional) kirim pengajuan.
  ///
  /// [keepPaths] = dokumen lama yang dipertahankan, [newFiles] = dokumen baru.
  /// Dokumen lama yang dibuang dihapus dari bucket setelah data tersimpan.
  Future<void> save({
    required VetApplication? existing,
    required VetApplicationInput input,
    required List<String> keepPaths,
    required List<VetDocFile> newFiles,
    bool submit = false,
  }) async {
    final uid = _uid;
    final uploaded = <String>[];

    try {
      for (final f in newFiles) {
        uploaded.add(await _upload(f, uid));
      }

      final payload = <String, dynamic>{
        ...input.toJson(),
        'document_paths': [...keepPaths, ...uploaded],
      };

      if (existing == null) {
        await supabase.from('vet_profiles').insert({
          ...payload,
          'user_id': uid,
        });
      } else {
        final res = await supabase
            .from('vet_profiles')
            .update(payload)
            .eq('user_id', uid)
            .select();
        // RLS yang menolak UPDATE tidak melempar error, hanya 0 baris berubah.
        if ((res as List).isEmpty) {
          throw Exception(
            'Perubahan tidak tersimpan. Pengajuan mungkin sedang ditinjau admin.',
          );
        }
      }

      if (submit) {
        await supabase.rpc('submit_vet_application');
      }
    } on PostgrestException catch (e) {
      await _removeFiles(uploaded);
      // RAISE EXCEPTION dari database (mis. "Data pengajuan belum lengkap")
      // sudah berbahasa Indonesia, tampilkan apa adanya.
      if (e.code == 'P0001') throw Exception(e.message);
      rethrow;
    } catch (_) {
      await _removeFiles(uploaded);
      rethrow;
    }

    final removed =
        (existing?.documentPaths ?? const <String>[]).where((p) => !keepPaths.contains(p)).toList();
    await _removeFiles(removed);
  }

  /// Tautan sementara (5 menit) untuk membuka dokumen di bucket privat.
  Future<String> signedUrl(String path) {
    return supabase.storage.from(_bucket).createSignedUrl(path, 300);
  }

  /// Nama tampilan dari path: buang folder, timestamp, dan kode acak.
  static String displayName(String path) {
    final name = path.split('/').last;
    return name.replaceFirst(RegExp(r'^\d+_[a-z0-9]{4}_'), '');
  }

  // ---------------------------------------------------------------

  Future<String> _upload(VetDocFile f, String uid) async {
    final dot = f.name.lastIndexOf('.');
    final ext = (dot >= 0 ? f.name.substring(dot + 1) : '').toLowerCase();
    final contentType = switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => throw Exception('Tipe file tidak didukung (hanya JPG, PNG, atau PDF).'),
    };
    final safeExt = ext == 'jpeg' ? 'jpg' : ext;

    final base = (dot >= 0 ? f.name.substring(0, dot) : f.name)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final slug = base.isEmpty
        ? 'dokumen'
        : (base.length > 40 ? base.substring(0, 40) : base);

    // Format sama dengan web: {user_id}/{ms}_{4 huruf acak}_{nama}.{ext}
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final rnd = Random();
    final code = List.generate(4, (_) => chars[rnd.nextInt(chars.length)]).join();
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}_${code}_$slug.$safeExt';

    await supabase.storage.from(_bucket).uploadBinary(
          path,
          f.bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return path;
  }

  /// Gagal menghapus file tidak boleh menggagalkan proses utama.
  Future<void> _removeFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await supabase.storage.from(_bucket).remove(paths);
    } catch (_) {}
  }
}