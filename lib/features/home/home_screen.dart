import 'package:flutter/material.dart';
import 'package:pawku/core/reconnect_refresh.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/home_tab.dart';
import 'package:pawku/features/home/widgets/layanan_tab.dart';
import 'package:pawku/features/home/widgets/schedule_tab.dart';
import 'package:pawku/features/home/widgets/profile_tab.dart';
import 'package:pawku/features/notifications/notification_bell.dart';

const double _kNavBarHeight = 56;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

// Urutan tab: cari layanan dulu, lalu pantau jadwal booking.
const int _kTabHome = 0;
const int _kTabServices = 1;
const int _kTabSchedule = 2;
const int _kTabProfile = 3;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with ReconnectRefresh {
  int _currentIndex = _kTabHome;

  /// Tab yang sudah pernah dibuka. Tab yang belum dibuka tidak dibangun,
  /// jadi tidak ikut mengambil data saat app baru dibuka (Beranda dapat
  /// jalur jaringan lebih lega). Setelah dibuka, tab tetap hidup di
  /// IndexedStack seperti sebelumnya.
  final Set<int> _visited = {_kTabHome};

  final _homeKey = GlobalKey<HomeTabState>();

  /// True kalau data berubah dari tab lain (Profil: username diganti).
  /// Beranda di-refresh sekali saat dibuka lagi, bukan setiap pindah tab,
  /// supaya tidak berkedip.
  bool _homeStale = false;

  // Urutan list ini HARUS sama dengan nilai konstanta _kTab* di atas.
  late final List<Widget> _tabs = [
    HomeTab(
      key: _homeKey,
      // Tab Mitra sudah dihapus, jadi diarahkan ke Layanan.
      onOpenMitraTab: () => _select(_kTabServices),
      onOpenScheduleTab: () => _select(_kTabSchedule),
    ),
    const LayananTab(),
    const ScheduleTab(),
    ProfileTab(onChanged: () => _homeStale = true),
  ];

  /// Dipanggil otomatis saat koneksi pulih (offline -> online):
  /// muat ulang Beranda supaya error lama saat offline hilang.
  @override
  void onReconnected() {
    _homeKey.currentState?.refresh();
  }

  void _select(int i) {
    if (i == _currentIndex) return;
    setState(() {
      _currentIndex = i;
      _visited.add(i);
    });
    if (i == _kTabHome && _homeStale) {
      _homeStale = false;
      // Tunggu frame ini selesai dulu supaya state Beranda sudah aktif.
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _homeKey.currentState?.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafeInset = MediaQuery.of(context).padding.bottom;
    // Total ruang yang perlu disisakan di bawah konten tiap tab supaya
    // gak ketutupan pil navigasi.
    final bottomClearance = _kNavBarHeight +
        _kNavGapAboveSystemInset +
        _kContentClearance +
        bottomSafeInset;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        toolbarHeight: 56,
        // Beranda: AppBar oranye menyatu dengan header; tab lain: putih.
        backgroundColor:
            _currentIndex == _kTabHome ? AppColors.primary : Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            // Lonceng dengan lencana jumlah belum dibaca; ketuk untuk
            // membuka halaman Notifikasi.
            child: const NotificationBell(
              color: AppColors.primary,
              size: 20,
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: bottomClearance),
            child: IndexedStack(
              index: _currentIndex,
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  _visited.contains(i) ? _tabs[i] : const SizedBox.shrink(),
              ],
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomSafeInset + _kNavGapAboveSystemInset,
            child: _FloatingNavBar(
              currentIndex: _currentIndex,
              onSelect: _select,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItemData {
  final int index;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItemData(this.index, this.icon, this.activeIcon, this.label);
}

class _FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const _FloatingNavBar({required this.currentIndex, required this.onSelect});

  static const _items = <_NavItemData>[
    _NavItemData(_kTabHome, Icons.home_outlined, Icons.home, 'Beranda'),
    _NavItemData(
        _kTabServices, Icons.storefront_outlined, Icons.storefront, 'Layanan'),
    _NavItemData(_kTabSchedule, Icons.calendar_today_outlined,
        Icons.calendar_today, 'Jadwal'),
    _NavItemData(_kTabProfile, Icons.person_outline, Icons.person, 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    // Bar putih melayang
    return Container(
      height: _kNavBarHeight,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Material(
          // Tanpa ini, ripple InkWell nempel ke Material milik Scaffold
          // dan bocor keluar dari rounded corner nav bar.
          type: MaterialType.transparency,
          child: Row(
            children: [
              for (final item in _items) _buildItem(item),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildItem(_NavItemData item) {
    final selected = item.index == currentIndex;
    final color = selected ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          splashColor: AppColors.primary.withValues(alpha: 0.12),
          highlightColor: AppColors.primary.withValues(alpha: 0.06),
          onTap: () => onSelect(item.index),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? item.activeIcon : item.icon,
                size: 21,
                color: color,
              ),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
              const SizedBox(height: 5),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: selected ? 14 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}