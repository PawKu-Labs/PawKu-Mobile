import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/widgets/mitra_home_tab.dart';
import 'package:pawku/mitra/widgets/mitra_bookings_tab.dart';
import 'package:pawku/mitra/widgets/mitra_services_tab.dart';
import 'package:pawku/mitra/widgets/mitra_profile_tab.dart';

const double _kNavBarHeight = 58;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

/// Shell dashboard mitra -- struktur sama kayak HomeScreen sisi
/// Pemilik Kucing (nav mengambang), tapi isinya khusus pengelolaan toko.
///
/// Nyimpen data [Petshop] di state sendiri (bukan cuma diteruskan apa
/// adanya dari widget.petshop) supaya begitu mitra pulang dari layar
/// Edit Profil / Jam Operasional, data terbaru ditarik ulang dan
/// semua tab langsung nampilin versi baru -- gak perlu keluar-masuk
/// dashboard manual buat lihat perubahan.
class MitraDashboardScreen extends StatefulWidget {
  final Petshop petshop;
  const MitraDashboardScreen({super.key, required this.petshop});

  @override
  State<MitraDashboardScreen> createState() => _MitraDashboardScreenState();
}

class _MitraDashboardScreenState extends State<MitraDashboardScreen> {
  final _service = MitraService();
  late Petshop _petshop;
  int _currentIndex = 0;
  late List<Widget> _tabs;

  @override
  void initState() {
    super.initState();
    _petshop = widget.petshop;
    _buildTabs();
  }

  void _buildTabs() {
    _tabs = [
      MitraHomeTab(petshop: _petshop),
      MitraBookingsTab(petshop: _petshop),
      MitraServicesTab(petshop: _petshop),
      MitraProfileTab(petshop: _petshop, onPetshopUpdated: _refreshPetshop),
    ];
  }

  /// Dipanggil MitraProfileTab setelah balik dari layar Edit Profil
  /// atau Jam Operasional dengan hasil sukses (true).
  Future<void> _refreshPetshop() async {
    try {
      final updated = await _service.getMyPetshop();
      if (updated != null && mounted) {
        setState(() {
          _petshop = updated;
          _buildTabs();
        });
      }
    } catch (_) {
      // Diam-diam gagal refresh gapapa -- data lama masih valid,
      // tinggal buka-tutup tab lagi kalau mau lihat versi terbaru.
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomSafeInset = MediaQuery.of(context).padding.bottom;
    final bottomClearance = _kNavBarHeight +
        _kNavGapAboveSystemInset +
        _kContentClearance +
        bottomSafeInset;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(bottom: bottomClearance),
              child: IndexedStack(index: _currentIndex, children: _tabs),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: bottomSafeInset + _kNavGapAboveSystemInset,
            child: _MitraFloatingNav(
              currentIndex: _currentIndex,
              onSelect: (i) => setState(() => _currentIndex = i),
            ),
          ),
        ],
      ),
    );
  }
}

class _MitraFloatingNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const _MitraFloatingNav({required this.currentIndex, required this.onSelect});

  static const _items = [
    (
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard_rounded,
      label: 'Beranda',
    ),
    (
      icon: Icons.inbox_outlined,
      selectedIcon: Icons.inbox_rounded,
      label: 'Booking',
    ),
    (
      icon: Icons.content_cut_outlined,
      selectedIcon: Icons.content_cut_rounded,
      label: 'Layanan',
    ),
    (
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _kNavBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: List.generate(_items.length, (i) {
          final item = _items[i];
          final selected = i == currentIndex;
          return Expanded(
            child: _NavItem(
              icon: item.icon,
              selectedIcon: item.selectedIcon,
              label: item.label,
              selected: selected,
              onTap: () => onSelect(i),
            ),
          );
        }),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: selected ? AppColors.petshop : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  selected ? selectedIcon : icon,
                  size: 21,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 220),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color:
                      selected ? AppColors.petshop : AppColors.textSecondary,
                ),
                child: Text(label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}