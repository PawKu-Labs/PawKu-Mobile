import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Kelompok notifikasi (dipakai untuk tab filter).
enum AppNotificationCategory { reminder, booking, mitra }

extension AppNotificationCategoryX on AppNotificationCategory {
  String get label {
    switch (this) {
      case AppNotificationCategory.reminder:
        return 'Pengingat';
      case AppNotificationCategory.booking:
        return 'Booking';
      case AppNotificationCategory.mitra:
        return 'Mitra';
    }
  }
}

/// Jenis notifikasi. Tiap jenis punya ikon, warna, dan kelompok sendiri.
enum AppNotificationType {
  // Pengingat untuk pemilik kucing
  reminderFeeding,
  reminderBathing,
  reminderVaccine,
  reminderWeight,

  // Booking
  bookingNew, // untuk Mitra: ada booking masuk
  bookingConfirmed, // untuk pemilik kucing: dikonfirmasi Mitra
  bookingRejected, // untuk pemilik kucing: ditolak Mitra
  bookingCompleted, // untuk pemilik kucing: layanan selesai

  // Pengajuan jadi Mitra (keputusan Admin)
  mitraApproved,
  mitraRejected,
}

extension AppNotificationTypeX on AppNotificationType {
  AppNotificationCategory get category {
    switch (this) {
      case AppNotificationType.reminderFeeding:
      case AppNotificationType.reminderBathing:
      case AppNotificationType.reminderVaccine:
      case AppNotificationType.reminderWeight:
        return AppNotificationCategory.reminder;
      case AppNotificationType.bookingNew:
      case AppNotificationType.bookingConfirmed:
      case AppNotificationType.bookingRejected:
      case AppNotificationType.bookingCompleted:
        return AppNotificationCategory.booking;
      case AppNotificationType.mitraApproved:
      case AppNotificationType.mitraRejected:
        return AppNotificationCategory.mitra;
    }
  }

  IconData get icon {
    switch (this) {
      case AppNotificationType.reminderFeeding:
        return Icons.restaurant_rounded;
      case AppNotificationType.reminderBathing:
        return Icons.bathtub_rounded;
      case AppNotificationType.reminderVaccine:
        return Icons.vaccines_rounded;
      case AppNotificationType.reminderWeight:
        return Icons.monitor_weight_rounded;
      case AppNotificationType.bookingNew:
        return Icons.inbox_rounded;
      case AppNotificationType.bookingConfirmed:
        return Icons.event_available_rounded;
      case AppNotificationType.bookingRejected:
        return Icons.event_busy_rounded;
      case AppNotificationType.bookingCompleted:
        return Icons.task_alt_rounded;
      case AppNotificationType.mitraApproved:
        return Icons.verified_rounded;
      case AppNotificationType.mitraRejected:
        return Icons.report_gmailerrorred_rounded;
    }
  }

  Color get color {
    switch (this) {
      case AppNotificationType.reminderFeeding:
        return const Color(0xFFFF7A45);
      case AppNotificationType.reminderBathing:
        return AppColors.bathing;
      case AppNotificationType.reminderVaccine:
        return AppColors.success;
      case AppNotificationType.reminderWeight:
        return AppColors.weightAccent;
      case AppNotificationType.bookingNew:
        return AppColors.petshop;
      case AppNotificationType.bookingConfirmed:
        return AppColors.success;
      case AppNotificationType.bookingRejected:
        return AppColors.danger;
      case AppNotificationType.bookingCompleted:
        return AppColors.primary;
      case AppNotificationType.mitraApproved:
        return AppColors.success;
      case AppNotificationType.mitraRejected:
        return AppColors.danger;
    }
  }

  /// Label kecil di halaman detail.
  String get label {
    switch (this) {
      case AppNotificationType.reminderFeeding:
        return 'Pengingat makan';
      case AppNotificationType.reminderBathing:
        return 'Pengingat mandi';
      case AppNotificationType.reminderVaccine:
        return 'Pengingat vaksin';
      case AppNotificationType.reminderWeight:
        return 'Pengingat berat badan';
      case AppNotificationType.bookingNew:
        return 'Booking baru';
      case AppNotificationType.bookingConfirmed:
        return 'Booking dikonfirmasi';
      case AppNotificationType.bookingRejected:
        return 'Booking ditolak';
      case AppNotificationType.bookingCompleted:
        return 'Booking selesai';
      case AppNotificationType.mitraApproved:
        return 'Pengajuan disetujui';
      case AppNotificationType.mitraRejected:
        return 'Pengajuan ditolak';
    }
  }
}

class AppNotification {
  final String id;
  final AppNotificationType type;
  final String title;

  /// Ringkasan (maks. 2 baris di daftar, utuh di halaman detail).
  final String body;
  final DateTime createdAt;
  final bool isRead;

  /// Teks tambahan di halaman detail, mis. alasan penolakan dari Admin
  /// atau Mitra. Opsional.
  final String? detail;

  /// Label tombol di halaman detail, mis. "Perbaiki pengajuan". Opsional.
  final String? actionLabel;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    this.isRead = false,
    this.detail,
    this.actionLabel,
  });

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        createdAt: createdAt,
        isRead: isRead ?? this.isRead,
        detail: detail,
        actionLabel: actionLabel,
      );
}

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];
const _hari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "Baru saja", "5 menit lalu", "2 jam lalu", "Kemarin, 14:30", "12 Okt".
String formatNotificationTime(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final diff = n.difference(t);
  if (diff.inMinutes < 1) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (_sameDay(t, n)) return '${diff.inHours} jam lalu';
  if (_sameDay(t, n.subtract(const Duration(days: 1)))) {
    return 'Kemarin, ${_hhmm(t)}';
  }
  return '${t.day} ${_bulan[t.month - 1]}';
}

/// "Selasa, 14 Okt 2026 - 15:40" untuk halaman detail.
String formatNotificationFull(DateTime t) =>
    '${_hari[t.weekday - 1]}, ${t.day} ${_bulan[t.month - 1]} ${t.year} - ${_hhmm(t)}';