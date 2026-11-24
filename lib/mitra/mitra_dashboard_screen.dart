import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/premium/premium_gate.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/widgets/mitra_home_tab.dart';
import 'package:pawku/mitra/widgets/mitra_bookings_tab.dart';
import 'package:pawku/mitra/widgets/mitra_services_tab.dart';
import 'package:pawku/mitra/widgets/mitra_profile_tab.dart';

const double _kNavBarHeight = 62;
const double _kNavGapAboveSystemInset = 16;
const double _kContentClearance = 14;

/// Satu item navigasi bawah.
typedef _NavSpec = ({IconData icon, IconData selectedIcon, String label});

/// Navigasi OWNER mitra: Beranda, Booking, Layanan, Profil.
const List<_NavSpec> _ownerNav = [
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

/// Navigasi ADMIN KLINIK: tanpa tab Layanan (layanan dikelola owner).
const List<_NavSpec> _clinicAdminNav = [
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
    icon: Icons.person_outline_rounded,
    selectedIcon: Icons.person_rounded,
    label: 'Profil',
  ),
];

/// Shell dashboard mitra. Satu shell untuk semua jenis mitra
/// (PAW_SHOP / PAW_HEALTH / PAW_HOTEL / PAW_GROOMING); isi tab menyesuaikan
/// mitra yang sedang dikelola.
///
/// Data [Petshop] disimpan di state sendiri supaya begitu mitra pulang dari
/// Edit Profil / Jam Operasional, semua tab langsung menampilkan versi baru.
///
/// [onSwitchMitra] opsional. Kalau diisi, muncul bar tipis di atas dengan
/// nama mitra dan tombol "Ganti" -- dipakai nanti saat 1 akun punya banyak
/// mitra. Kalau null, tampilan sama seperti sebelumnya (tanpa bar).
///
/// [clinicAdmin] true = dibuka oleh ADMIN KLINIK (staf klinik, bukan pemilik):
/// hanya tab Beranda, Booking, dan Profil; tanpa gerbang premium (premium
/// adalah langganan owner); tanpa pendapatan dan rating.
class MitraDashboardScreen extends StatefulWidget {
  final Petshop petshop;
  final VoidCallback? onSwitchMitra;
  final bool clinicAdmin;
  const MitraDashboardScreen({
    super.key,
    required this.petshop,
    this.onSwitchMitra,
    this.clinicAdmin = false,
  });

  @override
  State<MitraDashboardScreen> createState() => _MitraDashboardScreenState();
}

class _MitraDashboardScreenState extends State<MitraDashboardScreen> {
  final _service = MitraService();
  late Petshop _petshop;
  int _currentIndex = 0;
  late List<Widget> _tabs;

  /// Dinaikkan saat status premium berubah, supaya PremiumGate dibuat ulang
  /// dan memuat status terbaru.
  int _premiumVersion = 0;

  @override
  void initState() {
    super.initState();
    _petshop = widget.petshop;
    _buildTabs();
  }

  void _buildTabs() {
    if (widget.clinicAdmin) {
      _tabs = [
        ClinicAdminHomeTab(
          petshop: _petshop,
          onOpenBookings: () => _select(1),
        ),
        MitraBookingsTab(petshop: _petshop, clinicAdmin: true),
        MitraProfileTab(
          petshop: _petshop,
          onPetshopUpdated: _refreshPetshop,
          clinicAdmin: true,
        ),
      ];
      return;
    }

    _tabs = [
      MitraHomeTab(
        petshop: _petshop,
        onOpenBookings: () => _select(1),
        onOpenServices: () => _select(2),
        onPremiumChanged: _onPremiumChanged,
      ),
      PremiumGate(
        key: ValueKey(_premiumVersion),
        mitraId: _petshop.id,
        child: MitraBookingsTab(petshop: _petshop),
      ),
      MitraServicesTab(petshop: _petshop),
      MitraProfileTab(petshop: _petshop, onPetshopUpdated: _refreshPetshop),
    ];
  }

  void _onPremiumChanged() {
    setState(() {
      _premiumVersion++;
      _buildTabs();
    });
  }

  /// Dipanggil MitraProfileTab setelah balik dari Edit Profil atau
  /// Jam Operasional dengan hasil sukses (true).
  /// Memakai id Mitra yang sedang dibuka (bukan "Mitra terbaru milik akun"),
  /// supaya benar untuk owner dengan banyak Mitra maupun untuk admin klinik.
  Future<void> _refreshPetshop() async {
    try {
      final updated = await _service.getMitraById(_petshop.id);
      if (updated != null && mounted) {
        setState(() {
          _petshop = updated;
          _buildTabs();
        });
      }
    } catch (_) {
      // Gagal refresh diam-diam tidak masalah -- data lama masih valid.
    }
  }

  void _select(int i) {
    if (i == _currentIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = i);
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
              child: Column(
                children: [
                  if (widget.onSwitchMitra != null)
                    _MitraContextBar(
                      name: _petshop.name,
                      onSwitch: widget.onSwitchMitra!,
                    ),
                  Expanded(
                    child: IndexedStack(index: _currentIndex, children: _tabs),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomSafeInset + _kNavGapAboveSystemInset,
            child: _MitraFloatingNav(
              items: widget.clinicAdmin ? _clinicAdminNav : _ownerNav,
              currentIndex: _currentIndex,
              onSelect: _select,
            ),
          ),
        ],
      ),
    );
  }
}

class _MitraContextBar extends StatelessWidget {
  final String name;
  final VoidCallback onSwitch;
  const _MitraContextBar({required this.name, required this.onSwitch});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onSwitch,
            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
            label: const Text('Ganti'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MitraFloatingNav extends StatelessWidget {
  final List<_NavSpec> items;
  final int currentIndex;
  final ValueChanged<int> onSelect;
  const _MitraFloatingNav({
    required this.items,
    required this.currentIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _kNavBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: List.generate(items.length, (i) {
          final item = items[i];
          return Expanded(
            // Item terpilih melebar sedikit dan menampilkan label di
            // samping ikon; item lain cuma ikon.
            flex: i == currentIndex ? 5 : 3,
            child: _NavItem(
              icon: item.icon,
              selectedIcon: item.selectedIcon,
              label: item.label,
              selected: i == currentIndex,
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            height: 44,
            padding: EdgeInsets.symmetric(horizontal: selected ? 14 : 10),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? selectedIcon : icon,
                  size: 22,
                  color: selected ? Colors.white : AppColors.textSecondary,
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}