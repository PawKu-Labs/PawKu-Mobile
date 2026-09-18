import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/widgets/mitra_home_tab.dart';
import 'package:pawku/mitra/widgets/mitra_bookings_tab.dart';
import 'package:pawku/mitra/widgets/mitra_services_tab.dart';
import 'package:pawku/mitra/widgets/mitra_profile_tab.dart';

const double _kNavBarHeight = 62;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

/// Shell dashboard mitra -- struktur sama kayak HomeScreen sisi
/// Pemilik Kucing (nav mengambang), tapi isinya khusus pengelolaan toko.
class MitraDashboardScreen extends StatefulWidget {
  final Petshop petshop;
  const MitraDashboardScreen({super.key, required this.petshop});

  @override
  State<MitraDashboardScreen> createState() => _MitraDashboardScreenState();
}

class _MitraDashboardScreenState extends State<MitraDashboardScreen> {
  int _currentIndex = 0;
  late final List<Widget> _tabs = [
    MitraHomeTab(petshop: widget.petshop),
    MitraBookingsTab(petshop: widget.petshop),
    MitraServicesTab(petshop: widget.petshop),
    MitraProfileTab(petshop: widget.petshop),
  ];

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
          Padding(
            padding: EdgeInsets.only(bottom: bottomClearance),
            child: IndexedStack(index: _currentIndex, children: _tabs),
          ),
          Positioned(
            left: 20,
            right: 20,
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

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            height: _kNavBarHeight,
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            indicatorColor: AppColors.petshop,
            labelTextStyle: WidgetStateProperty.resolveWith(
              (states) => TextStyle(
                fontSize: 10.5,
                fontWeight: states.contains(WidgetState.selected)
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: states.contains(WidgetState.selected)
                    ? AppColors.petshop
                    : AppColors.textSecondary,
              ),
            ),
          ),
          child: NavigationBar(
            selectedIndex: currentIndex,
            onDestinationSelected: onSelect,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard, color: Colors.white),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.inbox_outlined),
                selectedIcon: Icon(Icons.inbox, color: Colors.white),
                label: 'Booking',
              ),
              NavigationDestination(
                icon: Icon(Icons.content_cut_outlined),
                selectedIcon: Icon(Icons.content_cut, color: Colors.white),
                label: 'Layanan',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person, color: Colors.white),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}