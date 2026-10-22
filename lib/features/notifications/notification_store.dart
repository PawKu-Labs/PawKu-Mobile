import 'package:flutter/foundation.dart';
import 'package:pawku/features/notifications/models/app_notification.dart';

/// Penyimpan notifikasi di memori untuk tahap tampilan (front end).
///
/// Sengaja dibuat sebagai satu pintu (daftar + tandai dibaca + hapus) supaya
/// nanti tinggal mengganti isi [_seed] / [refresh] dengan data dari Supabase
/// tanpa mengubah layar atau lonceng.
class NotificationStore extends ChangeNotifier {
  NotificationStore._() {
    _items = _seed();
  }
  static final NotificationStore instance = NotificationStore._();

  late List<AppNotification> _items;

  List<AppNotification> get items => List.unmodifiable(_items);
  int get unreadCount => _items.where((n) => !n.isRead).length;

  int unreadIn(AppNotificationCategory c) =>
      _items.where((n) => !n.isRead && n.type.category == c).length;

  void markRead(String id) {
    final i = _items.indexWhere((n) => n.id == id);
    if (i < 0 || _items[i].isRead) return;
    _items[i] = _items[i].copyWith(isRead: true);
    notifyListeners();
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    _items = [for (final n in _items) n.copyWith(isRead: true)];
    notifyListeners();
  }

  void remove(String id) {
    _items.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  /// Untuk "Urungkan" setelah geser-hapus.
  void restore(AppNotification n) {
    if (_items.any((e) => e.id == n.id)) return;
    _items.add(n);
    _items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
  }

  /// Placeholder tarik-untuk-segarkan. Nanti: ambil dari Supabase.
  Future<void> refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  // ---------------------------------------------------------------
  // Data contoh (HAPUS saat backend sudah dipasang)
  // ---------------------------------------------------------------
  static List<AppNotification> _seed() {
    final now = DateTime.now();
    DateTime ago({int minutes = 0, int hours = 0, int days = 0}) => now
        .subtract(Duration(days: days, hours: hours, minutes: minutes));

    final list = <AppNotification>[
      AppNotification(
        id: 'n1',
        type: AppNotificationType.reminderFeeding,
        title: 'Waktunya makan Mochi',
        body: 'Jatah makan siang Mochi sudah tiba. Jangan lupa isi mangkuknya.',
        createdAt: ago(minutes: 12),
        actionLabel: 'Buka jadwal makan',
      ),
      AppNotification(
        id: 'n2',
        type: AppNotificationType.bookingNew,
        title: 'Booking baru masuk',
        body: 'Rina memesan Grooming Lengkap untuk 2 kucing, Sabtu pukul 10:00.',
        createdAt: ago(hours: 1),
        detail: 'Layanan: Grooming Lengkap\nJumlah kucing: 2\nJadwal: Sabtu, 10:00',
        actionLabel: 'Lihat booking',
      ),
      AppNotification(
        id: 'n3',
        type: AppNotificationType.reminderBathing,
        title: 'Jadwal mandi Luna besok',
        body: 'Luna dijadwalkan mandi besok. Siapkan sampo dan handuknya ya.',
        createdAt: ago(hours: 3),
        actionLabel: 'Buka jadwal mandi',
      ),
      AppNotification(
        id: 'n10',
        type: AppNotificationType.reminderWeight,
        title: 'Saatnya timbang Mochi',
        body: 'Sudah 2 minggu sejak catatan berat terakhir. Timbang lagi supaya perkembangannya terpantau.',
        createdAt: ago(hours: 5),
        detail: 'Berat terakhir: 4,2 kg (14 hari lalu)',
        actionLabel: 'Catat berat badan',
      ),
      AppNotification(
        id: 'n4',
        type: AppNotificationType.bookingConfirmed,
        title: 'Booking dikonfirmasi',
        body: 'Klinik Sehat Ku mengonfirmasi pemeriksaan Mochi, Sabtu pukul 09:30.',
        createdAt: ago(days: 1, hours: 2),
        isRead: true,
        actionLabel: 'Lihat riwayat booking',
      ),
      AppNotification(
        id: 'n5',
        type: AppNotificationType.reminderVaccine,
        title: 'Vaksin Luna jatuh tempo 3 hari lagi',
        body: 'Booster vaksin Luna dijadwalkan 3 hari lagi. Booking klinik sekarang supaya dapat slot.',
        createdAt: ago(days: 1, hours: 6),
        actionLabel: 'Cari klinik',
      ),
      AppNotification(
        id: 'n6',
        type: AppNotificationType.mitraApproved,
        title: 'Pengajuan Mitra disetujui',
        body: 'Selamat! Usahamu sudah aktif dan tampil di pencarian pemilik kucing.',
        createdAt: ago(days: 2, hours: 1),
        isRead: true,
        actionLabel: 'Buka dashboard Mitra',
      ),
      AppNotification(
        id: 'n7',
        type: AppNotificationType.bookingRejected,
        title: 'Booking ditolak',
        body: 'Grooming untuk Mochi ditolak oleh Mitra karena jadwal penuh.',
        createdAt: ago(days: 3),
        isRead: true,
        detail: 'Alasan Mitra: Slot hari itu sudah penuh. Coba pilih jadwal lain.',
        actionLabel: 'Pilih jadwal lain',
      ),
      AppNotification(
        id: 'n8',
        type: AppNotificationType.mitraRejected,
        title: 'Pengajuan Mitra ditolak',
        body: 'Pengajuanmu belum bisa disetujui. Baca alasan Admin lalu perbaiki datanya.',
        createdAt: ago(days: 5),
        isRead: true,
        detail: 'Foto usaha buram dan titik lokasi belum sesuai alamat. '
            'Mohon unggah foto yang lebih jelas dan geser pin ke lokasi usaha.',
        actionLabel: 'Perbaiki pengajuan',
      ),
      AppNotification(
        id: 'n9',
        type: AppNotificationType.bookingCompleted,
        title: 'Layanan selesai',
        body: 'Mandi Luna di Giga Grooming sudah selesai. Beri ulasan untuk membantu pemilik lain.',
        createdAt: ago(days: 6),
        isRead: true,
        actionLabel: 'Beri ulasan',
      ),
    ];
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }
}