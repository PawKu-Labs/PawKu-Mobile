import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:pawku/core/supabase_client.dart';

/// Memantau apakah app benar-benar bisa menjangkau server PawKu (Supabase).
///
/// Bukan sekadar cek "Wi-Fi nyala", karena Wi-Fi bisa nyala tapi tanpa
/// internet. Caranya: kirim request ringan (HEAD) ke server secara berkala.
/// Server membalas apa pun (200/401/404) = online. Error/timeout = offline.
///
/// Cara pakai:
///   - Panggil [start] sekali di main().
///   - Dengarkan [isOnline] (ValueNotifier) untuk menampilkan halaman offline.
///   - Layar yang perlu muat ulang otomatis bisa listen ke [onReconnected].
class ConnectivityService {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  /// true = server bisa dijangkau.
  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(true);

  /// true saat user menekan "Coba Lagi" dan pengecekan sedang berjalan.
  final ValueNotifier<bool> isChecking = ValueNotifier<bool>(false);

  final StreamController<void> _reconnectedController =
      StreamController<void>.broadcast();

  /// Terpicu setiap kali koneksi pulih (offline -> online).
  Stream<void> get onReconnected => _reconnectedController.stream;

  // Pengaturan waktu
  static const Duration _requestTimeout = Duration(seconds: 4);
  static const Duration _onlineInterval = Duration(seconds: 5);
  static const Duration _offlineInterval = Duration(seconds: 2);
  static const Duration _recheckDelay = Duration(seconds: 1);

  /// Butuh gagal berturut-turut sebanyak ini sebelum dinyatakan offline,
  /// supaya gangguan sesaat tidak langsung memunculkan halaman offline.
  static const int _failuresToGoOffline = 2;

  Timer? _timer;
  bool _started = false;
  bool _paused = false;
  bool _checking = false;
  int _failures = 0;

  /// Mulai pemantauan. Aman dipanggil berkali-kali.
  void start() {
    if (_started) return;
    _started = true;
    _schedule(Duration.zero);
  }

  /// Hentikan pengecekan berkala (dipanggil saat app ke background).
  void pause() {
    _paused = true;
    _timer?.cancel();
  }

  /// Lanjutkan pengecekan (dipanggil saat app kembali ke depan).
  void resume() {
    if (!_started || !_paused) return;
    _paused = false;
    _schedule(Duration.zero);
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    if (_paused) return;
    _timer = Timer(delay, () async {
      await checkNow();
      if (!_paused) _schedule(_nextDelay());
    });
  }

  Duration _nextDelay() {
    if (!isOnline.value) return _offlineInterval;
    if (_failures > 0) return _recheckDelay; // cek ulang cepat setelah gagal
    return _onlineInterval;
  }

  /// Cek koneksi sekarang. [userInitiated] true = dipicu tombol "Coba Lagi".
  /// Mengembalikan status online terbaru.
  Future<bool> checkNow({bool userInitiated = false}) async {
    if (_checking && !userInitiated) return isOnline.value;
    _checking = true;
    if (userInitiated) isChecking.value = true;

    try {
      final reachable = await _ping();

      if (userInitiated) {
        // Beri jeda singkat supaya spinner terlihat (umpan balik ke user).
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }

      if (reachable) {
        _failures = 0;
        _setOnline(true);
      } else {
        _failures++;
        if (userInitiated || _failures >= _failuresToGoOffline) {
          _setOnline(false);
        }
      }
      return isOnline.value;
    } finally {
      _checking = false;
      if (userInitiated) isChecking.value = false;
    }
  }

  Future<bool> _ping() async {
    try {
      final uri = Uri.parse(supabase.rest.url);
      // Balasan apa pun (termasuk 401/404) berarti server terjangkau.
      await http.head(uri).timeout(_requestTimeout);
      return true;
    } on TimeoutException {
      return false;
    } catch (e) {
      debugPrint('CONNECTIVITY PING GAGAL: $e');
      return false;
    }
  }

  void _setOnline(bool value) {
    if (isOnline.value == value) return;
    isOnline.value = value;
    debugPrint('CONNECTIVITY: ${value ? 'ONLINE' : 'OFFLINE'}');
    if (value) _reconnectedController.add(null);
  }
}