import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/notification_service.dart';
import 'package:pawku/core/reminder_alarm_service.dart';
import 'package:pawku/core/routes/app_routes.dart';
import 'package:pawku/core/app_transitions.dart';
import 'package:pawku/core/connectivity_service.dart';
import 'package:pawku/core/connection_guard.dart';
import 'package:pawku/features/auth/splash_screen.dart';
import 'firebase_options.dart';

/// Handler untuk notifikasi saat app di background / terminated.
/// Harus berupa fungsi top-level (di luar class).
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseConfig.initialize();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Daftarkan handler background sebelum runApp
  FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

  // Minta izin notifikasi, ambil token FCM, dan simpan ke Supabase.
  // Butuh internet, jadi dibatasi waktu dan dibungkus try/catch supaya app
  // tidak menggantung / gagal terbuka saat user sedang offline.
  try {
    await NotificationService.init().timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('NotificationService.init gagal/timeout: $e');
  }

  // Alarm pengingat (suara pawku_song). Harus SETELAH NotificationService.init()
  try {
    await ReminderAlarmService.init();
  } catch (e) {
    debugPrint('ReminderAlarmService.init error: $e');
  }

  // Pantau koneksi ke server; halaman "tidak ada koneksi" dikelola
  // oleh ConnectionGuard di MaterialApp.builder.
  ConnectivityService.instance.start();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PawKu',
      debugShowCheckedModeBanner: false,

      // Transisi halus untuk semua halaman + indikator loading tanpa lingkaran
      theme: AppTheme.lightTheme.copyWith(
        pageTransitionsTheme: appPageTransitionsTheme,
      ),

      // Lapisan "tidak ada koneksi" di atas seluruh halaman app
      builder: (context, child) =>
          ConnectionGuard(child: child ?? const SizedBox.shrink()),

      // Halaman awal: SplashScreen yang menampilkan logo PawKu
      home: const SplashScreen(),

      // Routing terpusat di AppRoutes
      routes: AppRoutes.routes,
    );
  }
}