import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/home_tab.dart';
import 'package:pawku/features/home/widgets/layanan_tab.dart';
import 'package:pawku/features/home/widgets/schedule_tab.dart';
import 'package:pawku/features/home/widgets/mitra_tab.dart';
import 'package:pawku/features/home/widgets/profile_tab.dart';
import 'package:pawku/features/notifications/notification_bell.dart';

const double _kNavBarHeight = 56;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

// Tinggi tombol tengah yang menonjol ke atas dari bar.
const double _kCenterBump = 36;
const double _kCenterButtonSize = 60;

const Color _kOrange = Color(0xFFFF8A3D);
const Color _kOrangeDeep = Color(0xFFFF6B1A);

const int _kTabHome = 0;
const int _kTabSchedule = 1;
const int _kTabServices = 2; // tengah: Layanan (pencarian)
const int _kTabMitra = 3;
const int _kTabProfile = 4;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = _kTabHome;

  final _homeKey = GlobalKey<HomeTabState>();

  /// True kalau data berubah dari tab lain (Mitra: daftar baru / status
  /// berubah; Profil: username diganti). Beranda di-refresh sekali saat dibuka lagi, bukan setiap
  /// pindah tab, supaya tidak berkedip.
  bool _homeStale = false;

  late final List<Widget> _tabs = [
    HomeTab(
      key: _homeKey,
      onOpenMitraTab: () => _select(_kTabMitra),
      onOpenScheduleTab: () => _select(_kTabSchedule),
    ),
    const ScheduleTab(),
    const LayananTab(), // Layanan
    MitraTab(onChanged: () => _homeStale = true),
    ProfileTab(onChanged: () => _homeStale = true),
  ];

  void _select(int i) {
    if (i == _currentIndex) return;
    setState(() => _currentIndex = i);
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
    // gak ketutupan pil navigasi (termasuk tonjolan tombol tengah).
    final bottomClearance = _kNavBarHeight +
        _kCenterBump +
        _kNavGapAboveSystemInset +
        _kContentClearance +
        bottomSafeInset;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: 56,
        // Beranda: AppBar oranye menyatu dengan header; tab lain: krem.
        backgroundColor:
            _currentIndex == _kTabHome ? AppColors.primary : AppColors.background,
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
            child: IndexedStack(index: _currentIndex, children: _tabs),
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

  static const _left = <_NavItemData>[
    _NavItemData(_kTabHome, Icons.home_outlined, Icons.home, 'Beranda'),
    _NavItemData(_kTabSchedule, Icons.calendar_today_outlined,
        Icons.calendar_today, 'Jadwal'),
  ];
  static const _right = <_NavItemData>[
    _NavItemData(
        _kTabMitra, Icons.storefront_outlined, Icons.storefront, 'Mitra'),
    _NavItemData(_kTabProfile, Icons.person_outline, Icons.person, 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    final servicesSelected = currentIndex == _kTabServices;

    return SizedBox(
      height: _kNavBarHeight + _kCenterBump,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Bar putih melayang
          Container(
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
                    for (final item in _left) _buildItem(item),
                    // Slot tengah: hanya label, tombolnya di atas (Positioned)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => onSelect(_kTabServices),
                          // Struktur kolom sama persis dengan item lain
                          // (ikon 21 + 4 + teks + 5 + indikator 3), jadi
                          // label "Layanan" otomatis sejajar.
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(height: 21),
                              const SizedBox(height: 4),
                              Text(
                                'Layanan',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.fade,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: servicesSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: servicesSelected
                                      ? _kOrangeDeep
                                      : AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 5),
                              const SizedBox(height: 3),
                            ],
                          ),
                        ),
                      ),
                    ),
                    for (final item in _right) _buildItem(item),
                  ],
                ),
              ),
            ),
          ),

          // Tombol tengah: bulat, timbul, oranye, ikon search
          Positioned(
            top: 0,
            child: GestureDetector(
              onTap: () => onSelect(_kTabServices),
              child: AnimatedScale(
                scale: servicesSelected ? 1.08 : 1.0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutBack,
                child: Container(
                  width: _kCenterButtonSize,
                  height: _kCenterButtonSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_kOrange, _kOrangeDeep],
                    ),
                    border: Border.all(color: AppColors.surface, width: 4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.search_rounded,
                      color: Colors.white, size: 28),
                ),
              ),
            ),
          ),
        ],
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