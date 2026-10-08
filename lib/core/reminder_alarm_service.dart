import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:pawku/features/health_tracker/models/health_models.dart';

/// Alarm terjadwal untuk pengingat makan/mandi/berat.
/// Bunyi lagu pawku_song + getar berulang terus sampai user menekan
/// "Matikan" (maksimal 5 menit, lalu berhenti otomatis).
/// Terpisah dari NotificationService (FCM). Panggil init() SETELAH
/// NotificationService.init().
class ReminderAlarmService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  // Ganti ID ini kalau suara/getar diubah (setelan channel tersimpan permanen).
  static const _channelId = 'pawku_alarm_v4'; // ← diubah (v3 -> v4)
  static const _channelName = 'Alarm Pengingat PawKu';
  static const _channelDesc = 'Alarm makan, mandi, dan timbang berat';
  static const _idOffset = 100000; // pembeda dari notif FCM

  // ← diubah: alarm berbunyi berulang sampai dimatikan, maksimal 5 menit.
  static const _alarmTimeoutMs = 5 * 60 * 1000;

  // ← diubah: pola pendek, diulang terus oleh sistem lewat flag insistent.
  static final Int64List _vibration = Int64List.fromList([0, 800, 400]);

  static AndroidNotificationDetails _androidDetails() {
    return AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.alarm,
      sound: const RawResourceAndroidNotificationSound('pawku_song'),
      playSound: true,
      enableVibration: true,
      vibrationPattern: _vibration,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      icon: '@drawable/ic_notification',

      // ← baru: perilaku alarm
      additionalFlags:
          Int32List.fromList(<int>[4]), // FLAG_INSISTENT: suara+getar berulang
      ongoing: true, // tidak bisa digeser hilang
      autoCancel: true, // ketuk notifikasi = alarm berhenti
      timeoutAfter: _alarmTimeoutMs, // berhenti otomatis setelah 5 menit
      actions: <AndroidNotificationAction>[
        const AndroidNotificationAction(
          'stop_alarm',
          'Matikan',
          cancelNotification: true, // menekan tombol = alarm langsung berhenti
          showsUserInterface: false, // tidak membuka aplikasi
        ),
      ],
    );
  }

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzName));

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: _channelDesc,
      importance: Importance.max,
      sound: const RawResourceAndroidNotificationSound('pawku_song'),
      playSound: true,
      enableVibration: true,
      vibrationPattern: _vibration,
      audioAttributesUsage: AudioAttributesUsage.alarm,
    ));

    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
  }

  static int _idFor(Reminder r) =>
      _idOffset + (r.id!.hashCode.abs() % 1000000000);

  static String _payload(String catId) => 'alarm:$catId';

  static tz.TZDateTime _nextTime(String hhmmss) {
    final p = hhmmss.split(':');
    final now = tz.TZDateTime.now(tz.local);
    var t = tz.TZDateTime(tz.local, now.year, now.month, now.day,
        int.parse(p[0]), int.parse(p[1]));
    if (!t.isAfter(now)) t = t.add(const Duration(days: 1));
    return t;
  }

  static String _title(String type) {
    switch (type) {
      case 'feeding':
        return 'Waktunya makan! 🍽️';
      case 'bathing':
        return 'Waktunya mandi! 🛁';
      case 'weight_update':
        return 'Waktunya timbang berat! ⚖️';
      default:
        return 'Pengingat PawKu';
    }
  }

  static Future<void> _schedule(
      Reminder r, String catId, String catName) async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact = await android?.canScheduleExactNotifications() ?? false;
    final when = _nextTime(r.scheduledTime);
    debugPrint('[Alarm] jadwal ${r.scheduledTime} -> $when | exact=$canExact');

    await _plugin.zonedSchedule(
      _idFor(r),
      _title(r.reminderType),
      'Untuk $catName',
      when,
      NotificationDetails(android: _androidDetails()),
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: r.repeatInterval == 'weekly'
          ? DateTimeComponents.dayOfWeekAndTime
          : DateTimeComponents.time,
      payload: _payload(catId),
    );
  }

  /// Batalkan alarm milik kucing ini, lalu jadwalkan ulang yang aktif.
  /// Alarm kucing lain dan notif FCM tidak tersentuh.
  static Future<void> syncAll(
      List<Reminder> list, String catId, String catName) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.payload == _payload(catId)) await _plugin.cancel(p.id);
    }
    for (final r in list.where((r) => r.isActive)) {
      await _schedule(r, catId, catName);
    }
    final after = await _plugin.pendingNotificationRequests();
    debugPrint('[Alarm] pending sekarang: ${after.length}');
  }
}