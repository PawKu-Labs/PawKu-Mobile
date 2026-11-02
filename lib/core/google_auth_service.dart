import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform, debugPrint;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';

/// Hasil proses login/daftar Google.
enum GoogleAuthResult {
  /// Login native berhasil dan akun aktif.
  success,

  /// User menutup pilihan akun Google.
  cancelled,

  /// Hanya untuk web: browser dialihkan ke Google, hasil ditangani
  /// lewat listener onAuthStateChange setelah redirect.
  redirected,

  /// Login berhasil tapi akun dinonaktifkan Super Admin (sudah di-sign-out).
  deactivated,
}

class GoogleAuthService {
  GoogleAuthService._();

  /// WEB client ID dari Google Cloud Console (tipe "Web application").
  /// Client ID yang sama harus diisi di Supabase -> Auth -> Providers -> Google.
  static const String webClientId =
      '245922642217-is607qpr08r16a5t5aaukq3i9cbauh42.apps.googleusercontent.com';

  /// iOS client ID dari Google Cloud Console (tipe "iOS").
  static const String iosClientId =
      '245922642217-oja6eue7p9oniu52vq9v5pngik8q2saj.apps.googleusercontent.com';

  /// Hanya dipakai untuk jalur web / fallback OAuth browser.
  static const String oauthRedirectUrl = 'io.pawku.app://login-callback/';

  static Future<GoogleAuthResult> signIn() async {
    // Web: native Google Sign-In tidak cocok, pakai OAuth redirect biasa.
    if (kIsWeb) {
      await supabase.auth.signInWithOAuth(OAuthProvider.google);
      return GoogleAuthResult.redirected;
    }

    final googleSignIn = GoogleSignIn(
      // clientId hanya dibutuhkan di iOS. Di Android harus null.
      clientId: defaultTargetPlatform == TargetPlatform.iOS
          ? iosClientId
          : null,
      // Wajib supaya Google mengembalikan idToken untuk Supabase.
      serverClientId: webClientId,
    );

    // Putuskan sesi Google sebelumnya agar pilihan akun selalu muncul.
    try {
      await googleSignIn.signOut();
    } catch (e) {
      debugPrint('Google signOut sebelum login gagal (diabaikan): $e');
    }

    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) return GoogleAuthResult.cancelled;

    final googleAuth = await googleUser.authentication;
    final idToken = googleAuth.idToken;
    final accessToken = googleAuth.accessToken;

    if (idToken == null) {
      throw 'ID token Google tidak ditemukan. '
          'Pastikan serverClientId (Web client ID) sudah benar.';
    }

    await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );

    // Cek apakah akun dinonaktifkan Super Admin.
    final userId = supabase.auth.currentUser?.id;
    if (userId != null) {
      final profile = await supabase
          .from('profiles')
          .select('is_active')
          .eq('id', userId)
          .maybeSingle();
      final isActive = profile?['is_active'] as bool? ?? true;

      if (!isActive) {
        await supabase.auth.signOut();
        try {
          await googleSignIn.signOut();
        } catch (_) {}
        return GoogleAuthResult.deactivated;
      }
    }

    return GoogleAuthResult.success;
  }
}
