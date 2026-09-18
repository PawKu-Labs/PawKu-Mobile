import 'package:flutter/material.dart';
import 'package:pawku/admin/widgets/admin_home_tab.dart';
import 'package:pawku/admin/widgets/petshop_approval_tab.dart';
import 'package:pawku/admin/widgets/manage_admins_tab.dart';
import 'package:pawku/admin/widgets/admin_profile_tab.dart';

/// Shell dashboard Admin / Super Admin. Tab "Kelola Admin" cuma muncul
/// buat Super Admin (FR-29, FR-30) -- perbedaan hak akses ini murni
/// diatur di parameter [role], bukan jadi 2 dashboard terpisah.
class AdminDashboardScreen extends StatefulWidget {
  final String role; // 'admin' atau 'super_admin'
  const AdminDashboardScreen({super.key, required this.role});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _currentIndex = 0;
  late final bool _isSuperAdmin = widget.role == 'super_admin';

  late final List<Widget> _tabs = [
    const AdminHomeTab(),
    PetshopApprovalTab(isSuperAdmin: _isSuperAdmin),
    if (_isSuperAdmin) const ManageAdminsTab(),
    AdminProfileTab(role: widget.role),
  ];

  @override
  Widget build(BuildContext context) {
    final destinations = <NavigationDestination>[
      const NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard, color: Colors.white),
        label: 'Monitoring',
      ),
      const NavigationDestination(
        icon: Icon(Icons.fact_check_outlined),
        selectedIcon: Icon(Icons.fact_check, color: Colors.white),
        label: 'Persetujuan',
      ),
      if (_isSuperAdmin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings, color: Colors.white),
          label: 'Kelola Admin',
        ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person, color: Colors.white),
        label: 'Profil',
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        destinations: destinations,
      ),
    );
  }
}