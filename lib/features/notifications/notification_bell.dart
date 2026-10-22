import 'package:flutter/material.dart';
import 'package:pawku/features/notifications/notification_store.dart';
import 'package:pawku/features/notifications/notifications_screen.dart';

/// Ikon lonceng dengan lencana jumlah belum dibaca. Taruh di AppBar atau
/// header Beranda; ketuk untuk membuka halaman notifikasi.
class NotificationBell extends StatelessWidget {
  final Color? color;
  final double? size;
  const NotificationBell({super.key, this.color, this.size});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: NotificationStore.instance,
      builder: (context, _) {
        final unread = NotificationStore.instance.unreadCount;
        return IconButton(
          tooltip: 'Notifikasi',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 9 ? '9+' : '$unread'),
            child: Icon(Icons.notifications_none_rounded,
                color: color, size: size),
          ),
        );
      },
    );
  }
}