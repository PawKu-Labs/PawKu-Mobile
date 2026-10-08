import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:pawku/features/health_tracker/models/health_models.dart';

/// Alarm terjadwal untuk pengingat makan/mandi/berat.
/// Terpisah dari NotificationService (FCM). Panggil init() SETELAH
/// NotificationService.init(), karena plugin diinisialisasi di sana.
class ReminderAlarmService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  // Ganti ID ini kalau suara diganti (suara channel tidak bisa diubah).
  static const _channelId = 'pawku_alarm_v1';
  static const _idOffset = 100000; // pembeda dari notif FCM

  static Future<void> init() async {
    tzdata.initializeTimeZones();
    final tzName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(tzName));

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await android?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId,
      'Alarm Pengingat PawKu',
      description: 'Alarm makan, mandi, dan timbang berat',
      importance: Importance.max,
      sound: RawResourceAndroidNotificationSound('pawku_song'),
      playSound: true,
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

  static Future<void> _schedule(Reminder r, String catId, String catName) async {
    await _plugin.zonedSchedule(
      _idFor(r),
      _title(r.reminderType),
      'Untuk $catName',
      _nextTime(r.scheduledTime),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Alarm Pengingat PawKu',
          channelDescription: 'Alarm makan, mandi, dan timbang berat',
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
          sound: RawResourceAndroidNotificationSound('pawku_song'),
          playSound: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          icon: '@drawable/ic_notification',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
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
    debugPrint('[Alarm] terjadwal: ${list.where((r) => r.isActive).length}');
  }

  /// Tes cepat: bunyi 1 menit dari sekarang.
  static Future<void> testIn1Minute() async {
    final t = tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1));
    await _plugin.zonedSchedule(
      99999,
      'Tes alarm PawKu 🐾',
      'Kalau ini bunyi, setup sudah benar',
      t,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          'Alarm Pengingat PawKu',
          importance: Importance.max,
          priority: Priority.high,
          sound: RawResourceAndroidNotificationSound('pawku_song'),
          audioAttributesUsage: AudioAttributesUsage.alarm,
          icon: '@drawable/ic_notification',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }
}