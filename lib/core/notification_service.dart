import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';

import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  static final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  // Diakses lewat getter agar selalu memakai client Supabase yang aktif
  static SupabaseClient get _supabase => Supabase.instance.client;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'pawku_high_importance', // id
    'Notifikasi PawKu', // nama yang tampil di pengaturan HP
    description: 'Pengingat dan informasi dari PawKu',
    importance: Importance.high, // high = muncul sebagai banner (heads-up)
  );

  static StreamSubscription<AuthState>? _authSub;
  static StreamSubscription<String>? _tokenSub;
  static StreamSubscription<RemoteMessage>? _onMessageSub;
  static StreamSubscription<RemoteMessage>? _onOpenedSub;
  static bool _initialized = false;

  /// Panggil sekali saja di main() setelah Firebase & Supabase diinisialisasi.
  static Future<void> init() async {
    debugPrint('[FCM] init() dipanggil, initialized=$_initialized');
    if (_initialized) return;
    _initialized = true;

    // 0. Siapkan notifikasi lokal (untuk tampil saat app terbuka)
    try {
      await _initLocalNotifications();
    } catch (e) {
      debugPrint('[FCM] initLocalNotifications error: $e');
    }

    // 1. Pasang listener DULU, sebelum ada await apa pun,
    //    supaya event login tidak terlewat.
    _authSub = _supabase.auth.onAuthStateChange.listen((data) async {
      debugPrint('[FCM] auth event: ${data.event}');
      if (data.event == AuthChangeEvent.signedIn ||
          data.event == AuthChangeEvent.initialSession) {
        await syncToken();
      }
    });

    // 2. Token FCM berubah (di-refresh oleh Google)
    _tokenSub = _fcm.onTokenRefresh.listen(
      _saveToken,
      onError: (e) => debugPrint('[FCM] onTokenRefresh error: $e'),
    );

    // 3. Notifikasi saat app di foreground -> tampilkan sebagai banner
    _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
      debugPrint(
        '[FCM] foreground: ${message.notification?.title} '
        '| ${message.notification?.body}',
      );
      _showLocal(message);
    });

    // 4. Notifikasi di-tap saat app di background
    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
      debugPrint('[FCM] dibuka dari notif: ${message.data}');
      // TODO: navigasi sesuai message.data (mis. message.data['screen'])
    });

    // 5. Izin notifikasi (iOS & Android 13+)
    try {
      final settings = await _fcm.requestPermission();
      debugPrint('[FCM] permission: ${settings.authorizationStatus}');
    } catch (e) {
      debugPrint('[FCM] requestPermission error: $e');
    }

    // 6. Jika user sudah login saat app dibuka, langsung simpan token
    await syncToken();

    // 7. Jika app dibuka dari notif saat terminated
    try {
      final initial = await _fcm.getInitialMessage();
      if (initial != null) {
        debugPrint('[FCM] dibuka dari terminated: ${initial.data}');
        // TODO: navigasi sesuai initial.data
      }
    } catch (e) {
      debugPrint('[FCM] getInitialMessage error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Notifikasi lokal (foreground)
  // ---------------------------------------------------------------------------

  static Future<void> _initLocalNotifications() async {
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@drawable/ic_notification'),
      iOS: DarwinInitializationSettings(),
    );

    await _local.initialize(
      initSettings,
      // Dipanggil saat user mengetuk notifikasi lokal
      onDidReceiveNotificationResponse: (response) {
        debugPrint('[FCM] local notif di-tap, payload: ${response.payload}');
        // TODO: navigasi sesuai response.payload
      },
    );

    // Buat channel (Android 8+)
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    // iOS: izinkan FCM menampilkan banner saat foreground
    await _fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }

  static Future<void> _showLocal(RemoteMessage message) async {
    // Dukung payload "notification" maupun "data-only"
    final title = message.notification?.title ?? message.data['title'];
    final body = message.notification?.body ?? message.data['body'];
    if (title == null && body == null) return;

    try {
      await _local.show(
        message.hashCode,
        title,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
            icon: '@drawable/ic_notification',
            color: const Color(0xFFFF6B35),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
        payload: message.data['screen'], // dikirim balik saat di-tap
      );
    } catch (e) {
      debugPrint('[FCM] showLocal error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Token
  // ---------------------------------------------------------------------------

  /// Ambil token FCM saat ini lalu simpan ke Supabase.
  /// Aman dipanggil berkali-kali (mis. setelah login).
  static Future<void> syncToken() async {
    try {
      final token = await _fcm.getToken();
      debugPrint('[FCM] token: $token');
      if (token != null) await _saveToken(token);
    } catch (e) {
      debugPrint('[FCM] syncToken error: $e');
    }
  }

  static Future<void> _saveToken(String token) async {
    final user = _supabase.auth.currentUser;
    debugPrint('[FCM] saveToken, user=${user?.id}');
    if (user == null) return; // belum login, dicoba lagi saat signedIn

    try {
      await _supabase.rpc(
        'upsert_device_token',
        params: {
          'p_token': token,
          'p_platform': Platform.isAndroid ? 'android' : 'ios',
        },
      );
      debugPrint('[FCM] token tersimpan ✅');
    } catch (e) {
      debugPrint('[FCM] saveToken error: $e');
    }
  }

  /// Panggil SEBELUM signOut() agar device ini tidak menerima notif user lama.
  static Future<void> removeToken() async {
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        await _supabase.from('device_tokens').delete().eq('token', token);
        debugPrint('[FCM] token dihapus');
      }
    } catch (e) {
      debugPrint('[FCM] removeToken error: $e');
    }
  }

  static Future<void> dispose() async {
    await _authSub?.cancel();
    await _tokenSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
    _initialized = false;
  }
}
