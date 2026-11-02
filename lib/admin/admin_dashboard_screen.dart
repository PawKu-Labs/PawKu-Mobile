import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/admin/widgets/admin_home_tab.dart';
import 'package:pawku/admin/widgets/petshop_approval_tab.dart';
import 'package:pawku/admin/widgets/manage_admins_tab.dart';
import 'package:pawku/admin/widgets/admin_profile_tab.dart';
import 'package:pawku/admin/widgets/banner_manager_tab.dart';

const double _kNavBarHeight = 56;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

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
    const BannerManagerTab(),
    if (_isSuperAdmin) const ManageAdminsTab(),
    AdminProfileTab(role: widget.role),
  ];

  static const _destinations = [
    _NavItem(Icons.dashboard_outlined, Icons.dashboard, 'Monitoring'),
    _NavItem(Icons.fact_check_outlined, Icons.fact_check, 'Persetujuan'),
    _NavItem(Icons.photo_library_outlined, Icons.photo_library, 'Banner'),
    _NavItem(Icons.admin_panel_settings_outlined,
        Icons.admin_panel_settings, 'Kelola Admin'),
    _NavItem(Icons.person_outline, Icons.person, 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    final items = [
      _destinations[0],
      _destinations[1],
      _destinations[2],
      if (_isSuperAdmin) _destinations[3],
      _destinations[4],
    ];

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
            child: _AdminFloatingNav(
              currentIndex: _currentIndex,
              items: items,
              onSelect: (i) => setState(() => _currentIndex = i),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const _NavItem(this.icon, this.selectedIcon, this.label);
}

/// Nav bar admin — disamain gayanya sama nav bar user biasa: Row
/// kustom (bukan NavigationBar Material 3 bawaan), jadi gak ada pill
/// indicator besar dan gak ada bug ripple bocor keluar rounded corner
/// (Material transparan di dalam ClipRRect nampung ripple-nya).
class _AdminFloatingNav extends StatelessWidget {
  final int currentIndex;
  final List<_NavItem> items;
  final ValueChanged<int> onSelect;
  const _AdminFloatingNav({
    required this.currentIndex,
    required this.items,
    required this.onSelect,
  });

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
          type: MaterialType.transparency,
          child: Row(
            children: List.generate(items.length, (i) {
              final item = items[i];
              final selected = i == currentIndex;
              final color =
                  selected ? AppColors.primary : AppColors.textSecondary;
              return Expanded(
                child: InkWell(
                  onTap: () => onSelect(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selected ? item.selectedIcon : item.icon,
                        size: 20,
                        color: color,
                      ),
                      const SizedBox(height: 2),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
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
              );
            }),
          ),
        ),
      ),
    );
  }
}