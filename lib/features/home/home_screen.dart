import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/home/widgets/home_tab.dart';
import 'package:pawku/features/home/widgets/schedule_tab.dart';
import 'package:pawku/features/home/widgets/mitra_tab.dart';
import 'package:pawku/features/home/widgets/profile_tab.dart';

const double _kNavBarHeight = 56;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

const int _kTabHome = 0;
const int _kTabSchedule = 1;
const int _kTabMitra = 2;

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
    // gak ketutupan pil navigasi — dihitung presisi per device, bukan
    // angka tetap, biar gak ada gap sisa di device gesture-nav tinggi.
    final bottomClearance = _kNavBarHeight +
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
        // Judul "PawKu" & avatar profil sengaja dihapus — tiap tab
        // punya headernya sendiri, jadi bar ini cuma nyisain bell
        // notifikasi, nempel di background, bukan bar putih terpisah.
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
            child: IconButton(
              icon: const Icon(Icons.notifications_outlined,
                  size: 20, color: AppColors.primary),
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Notifikasi belum tersedia, nyusul ya 👀'),
                  ),
                );
              },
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
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItemData(this.icon, this.activeIcon, this.label);
}

class _FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const _FloatingNavBar({required this.currentIndex, required this.onSelect});

  static const _items = <_NavItemData>[
    _NavItemData(Icons.home_outlined, Icons.home, 'Beranda'),
    _NavItemData(Icons.calendar_today_outlined, Icons.calendar_today, 'Jadwal'),
    _NavItemData(Icons.storefront_outlined, Icons.storefront, 'Mitra'),
    _NavItemData(Icons.person_outline, Icons.person, 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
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
          // (selayar penuh) dan bocor keluar dari rounded corner nav bar.
          type: MaterialType.transparency,
          child: Row(
            children: List.generate(_items.length, (i) {
              final item = _items[i];
              final selected = i == currentIndex;
              final color =
                  selected ? AppColors.primary : AppColors.textSecondary;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    splashColor: AppColors.primary.withValues(alpha: 0.12),
                    highlightColor: AppColors.primary.withValues(alpha: 0.06),
                    onTap: () => onSelect(i),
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
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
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
            }),
          ),
        ),
      ),
    );
  }
}