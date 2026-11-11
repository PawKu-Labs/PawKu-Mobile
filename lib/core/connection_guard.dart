import 'package:flutter/material.dart';
import 'package:pawku/core/connectivity_service.dart';
import 'package:pawku/core/no_connection_screen.dart';

/// Pasang di `MaterialApp.builder`. Saat offline, [NoConnectionScreen]
/// menutupi seluruh app; saat online lagi, lapisan hilang dan user kembali
/// persis ke halaman sebelumnya (stack navigasi tidak diubah).
///
///   MaterialApp(
///     builder: (context, child) =>
///         ConnectionGuard(child: child ?? const SizedBox.shrink()),
///   )
class ConnectionGuard extends StatefulWidget {
  final Widget child;

  const ConnectionGuard({super.key, required this.child});

  @override
  State<ConnectionGuard> createState() => _ConnectionGuardState();
}

class _ConnectionGuardState extends State<ConnectionGuard>
    with WidgetsBindingObserver {
  final ConnectivityService _service = ConnectivityService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // Kembali ke depan: lanjutkan pemantauan dan langsung cek.
        _service.resume();
        _service.checkNow();
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        // Di background: hemat baterai dan data.
        _service.pause();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _service.isOnline,
      builder: (context, online, _) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(excluding: !online, child: widget.child),
            if (!online) const Positioned.fill(child: NoConnectionScreen()),
          ],
        );
      },
    );
  }
}