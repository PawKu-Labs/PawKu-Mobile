import 'package:flutter/material.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/widgets/mitra_home_tab.dart';
import 'package:pawku/mitra/widgets/mitra_bookings_tab.dart';
import 'package:pawku/mitra/widgets/mitra_services_tab.dart';
import 'package:pawku/mitra/widgets/mitra_profile_tab.dart';

/// Shell dashboard mitra -- struktur sama kayak HomeScreen sisi
/// Pemilik Kucing (bottom nav 4 tab), tapi isinya khusus pengelolaan toko.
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
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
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
    );
  }
}