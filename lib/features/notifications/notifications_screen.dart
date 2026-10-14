import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/notifications/models/app_notification.dart';
import 'package:pawku/features/notifications/notification_store.dart';

/// Halaman Notifikasi (tahap tampilan): pengingat makan/mandi/vaksin,
/// keputusan Admin soal pengajuan Mitra, dan kabar booking.
///
/// Data sementara dari [NotificationStore] (data contoh). Layar ini tidak
/// perlu diubah saat backend dipasang, cukup isi store-nya.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _store = NotificationStore.instance;

  /// null = Semua.
  AppNotificationCategory? _filter;

  // ---------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------
  void _snack(String msg, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), action: action));
  }

  void _dismiss(AppNotification n) {
    _store.remove(n.id);
    _snack(
      'Notifikasi dihapus',
      action: SnackBarAction(
        label: 'Urungkan',
        onPressed: () => _store.restore(n),
      ),
    );
  }

  void _open(AppNotification n) {
    _store.markRead(n.id);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => _DetailSheet(
        notification: n,
        onAction: () {
          Navigator.of(ctx).pop();
          _snack('Tombol "${n.actionLabel}" akan dihubungkan ke halaman '
              'terkait saat fiturnya dipasang.');
        },
      ),
    );
  }

  // ---------------------------------------------------------------
  // Pengelompokan per tanggal
  // ---------------------------------------------------------------
  List<_Section> _group(List<AppNotification> items) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final todayList = <AppNotification>[];
    final yesterdayList = <AppNotification>[];
    final olderList = <AppNotification>[];
    for (final n in items) {
      final d = DateTime(n.createdAt.year, n.createdAt.month, n.createdAt.day);
      if (!d.isBefore(today)) {
        todayList.add(n);
      } else if (!d.isBefore(yesterday)) {
        yesterdayList.add(n);
      } else {
        olderList.add(n);
      }
    }
    return [
      if (todayList.isNotEmpty) _Section('Hari ini', todayList),
      if (yesterdayList.isNotEmpty) _Section('Kemarin', yesterdayList),
      if (olderList.isNotEmpty) _Section('Sebelumnya', olderList),
    ];
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final all = _store.items;
        final shown = _filter == null
            ? all
            : all.where((n) => n.type.category == _filter).toList();
        final sections = _group(shown);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Notifikasi'),
            actions: [
              IconButton(
                tooltip: 'Tandai semua dibaca',
                onPressed:
                    _store.unreadCount == 0 ? null : _store.markAllRead,
                icon: const Icon(Icons.done_all_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(
            children: [
              _FilterBar(
                selected: _filter,
                totalUnread: _store.unreadCount,
                unreadOf: _store.unreadIn,
                onSelect: (c) => setState(() => _filter = c),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _store.refresh,
                  child: sections.isEmpty
                      ? _EmptyState(filter: _filter)
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            4,
                            20,
                            24 + MediaQuery.of(context).padding.bottom,
                          ),
                          children: [
                            for (final s in sections) ...[
                              _SectionHeader(s.title),
                              for (final n in s.items)
                                _NotificationTile(
                                  key: ValueKey(n.id),
                                  notification: n,
                                  onTap: () => _open(n),
                                  onDismissed: () => _dismiss(n),
                                ),
                            ],
                          ],
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section {
  final String title;
  final List<AppNotification> items;
  const _Section(this.title, this.items);
}

// =====================================================================
// Filter
// =====================================================================
class _FilterBar extends StatelessWidget {
  final AppNotificationCategory? selected;
  final int totalUnread;
  final int Function(AppNotificationCategory) unreadOf;
  final ValueChanged<AppNotificationCategory?> onSelect;

  const _FilterBar({
    required this.selected,
    required this.totalUnread,
    required this.unreadOf,
    required this.onSelect,
  });

  Widget _chip({
    required String label,
    required int unread,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        showCheckmark: false,
        selected: isSelected,
        onSelected: (_) => onTap(),
        selectedColor: AppColors.primary,
        backgroundColor: AppColors.surface,
        side: BorderSide(
          color: isSelected ? AppColors.primary : AppColors.divider,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        label: Text(
          unread > 0 ? '$label  $unread' : label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
        children: [
          _chip(
            label: 'Semua',
            unread: totalUnread,
            isSelected: selected == null,
            onTap: () => onSelect(null),
          ),
          for (final c in AppNotificationCategory.values)
            _chip(
              label: c.label,
              unread: unreadOf(c),
              isSelected: selected == c,
              onTap: () => onSelect(c),
            ),
        ],
      ),
    );
  }
}

// =====================================================================
// Daftar
// =====================================================================
class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
          letterSpacing: 0.6,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDismissed;

  const _NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
    required this.onDismissed,
  });

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final color = n.type.color;

    return Dismissible(
      key: ValueKey('dismiss_${n.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDismissed(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 22),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: AppColors.danger),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: n.isRead
              ? AppColors.surface
              : AppColors.primary.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: n.isRead
                ? AppColors.divider
                : AppColors.primary.withValues(alpha: 0.25),
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(n.type.icon, color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                n.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: n.isRead
                                      ? FontWeight.w600
                                      : FontWeight.w800,
                                ),
                              ),
                            ),
                            if (!n.isRead) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          n.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 12.5, height: 1.35),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          formatNotificationTime(n.createdAt),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =====================================================================
// Kosong
// =====================================================================
class _EmptyState extends StatelessWidget {
  final AppNotificationCategory? filter;
  const _EmptyState({required this.filter});

  @override
  Widget build(BuildContext context) {
    final text = filter == null
        ? 'Belum ada notifikasi'
        : 'Belum ada notifikasi ${filter!.label.toLowerCase()}';

    // ListView supaya tarik-untuk-segarkan tetap bisa dipakai.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.5,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.notifications_off_outlined,
                        size: 38, color: AppColors.primary),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Pengingat, kabar booking, dan keputusan pengajuan '
                    'Mitra akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// =====================================================================
// Detail (bottom sheet)
// =====================================================================
class _DetailSheet extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onAction;
  const _DetailSheet({required this.notification, required this.onAction});

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final color = n.type.color;
    final isRejection = n.type == AppNotificationType.mitraRejected ||
        n.type == AppNotificationType.bookingRejected;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(n.type.icon, color: color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          n.type.label,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        formatNotificationFull(n.createdAt),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              n.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              n.body,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontSize: 14, height: 1.45),
            ),
            if (n.detail != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (isRejection ? AppColors.danger : AppColors.primary)
                      .withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: (isRejection ? AppColors.danger : AppColors.primary)
                        .withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRejection ? 'Alasan' : 'Rincian',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color:
                            isRejection ? AppColors.danger : AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(n.detail!,
                        style: const TextStyle(fontSize: 13.5, height: 1.45)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 22),
            if (n.actionLabel != null)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: onAction,
                  child: Text(n.actionLabel!,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}