import 'package:supabase_flutter/supabase_flutter.dart';

/// Mengecek dan mencatat persetujuan Syarat & Ketentuan / Kebijakan Privasi.
///
/// Untuk meminta persetujuan ulang setelah kebijakan diperbarui,
/// cukup naikkan nomor versi di bawah (mis. '1.0' -> '1.1').
class ConsentService {
  ConsentService._();

  static const String termsVersion = '1.0';
  static const String privacyVersion = '1.0';

  /// doc_type -> versi terbaru yang harus disetujui user.
  static const Map<String, String> currentVersions = {
    'terms': termsVersion,
    'privacy': privacyVersion,
  };

  static SupabaseClient get _db => Supabase.instance.client;

  static Future<Set<String>> _acceptedKeys(String userId) async {
    final rows = await _db
        .from('user_consents')
        .select('doc_type, version')
        .eq('user_id', userId);

    return rows.map((r) => '${r['doc_type']}@${r['version']}').toSet();
  }

  /// true jika user yang sedang login sudah menyetujui SEMUA dokumen
  /// pada versi terbaru.
  static Future<bool> hasAcceptedLatest() async {
    final user = _db.auth.currentUser;
    if (user == null) return false;

    final accepted = await _acceptedKeys(user.id);
    return currentVersions.entries
        .every((e) => accepted.contains('${e.key}@${e.value}'));
  }

  /// Mencatat persetujuan untuk versi terbaru (hanya yang belum tercatat).
  static Future<void> acceptLatest() async {
    final user = _db.auth.currentUser;
    if (user == null) {
      throw StateError('Belum login');
    }

    final accepted = await _acceptedKeys(user.id);
    final rows = currentVersions.entries
        .where((e) => !accepted.contains('${e.key}@${e.value}'))
        .map((e) => {
              'user_id': user.id,
              'doc_type': e.key,
              'version': e.value,
            })
        .toList();

    if (rows.isEmpty) return;
    await _db.from('user_consents').insert(rows);
  }
}