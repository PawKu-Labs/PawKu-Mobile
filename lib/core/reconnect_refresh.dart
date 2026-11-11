import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:pawku/core/connectivity_service.dart';

/// Pasang di State layar yang memuat data dari server, supaya layar itu
/// memuat ulang otomatis begitu koneksi pulih (offline -> online).
///
/// Contoh:
///
///   class _HomeScreenState extends State<HomeScreen> with ReconnectRefresh {
///     @override
///     void onReconnected() => _loadData(); // fungsi muat data milik layar
///   }
///
/// Catatan: kalau State kamu sudah punya initState()/dispose(), tidak perlu
/// diubah. Pastikan keduanya tetap memanggil super.initState() dan
/// super.dispose() seperti biasa.
mixin ReconnectRefresh<T extends StatefulWidget> on State<T> {
  StreamSubscription<void>? _reconnectSub;

  /// Dipanggil otomatis saat koneksi pulih. Isi dengan pemuatan ulang data.
  void onReconnected();

  @override
  void initState() {
    super.initState();
    _reconnectSub = ConnectivityService.instance.onReconnected.listen((_) {
      if (mounted) onReconnected();
    });
  }

  @override
  void dispose() {
    _reconnectSub?.cancel();
    super.dispose();
  }
}