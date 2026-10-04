import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/petshop_gate.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _mitraService = MitraService();
  late Future<_ProfileData> _profileFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _profileFuture = _fetchData();
    });
  }

  Future<_ProfileData> _fetchData() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return _ProfileData(profile: null, mitras: const []);
    final profile = await supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    final mitras = await _mitraService.getMyMitras();
    return _ProfileData(profile: profile, mitras: mitras);
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'pemilik_kucing':
        return 'Pemilik Kucing';
      case 'petshop':
        return 'Mitra Petshop';
      case 'admin':
        return 'Admin';
      case 'super_admin':
        return 'Super Admin';
      default:
        return 'Pengguna';
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin mau keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await supabase.auth.signOut();
    if (mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  void _showComingSoon(String fitur) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$fitur belum tersedia, nyusul ya 👀')),
    );
  }

  Future<void> _openMitraGate() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PetshopGate()),
    );
    _load();
  }

  /// Menu Mitra di Profil: judul, warna, dan subtitle berubah sesuai jumlah
  /// dan status Mitra milik akun ini (tabel mitras), bukan teks statis.
  _MenuItemData _buildMitraMenuItem(List<Petshop> mitras) {
    if (mitras.isEmpty) {
      return _MenuItemData(
        icon: Icons.storefront_outlined,
        title: 'Daftar Jadi Mitra',
        subtitle: 'Punya usaha untuk kucing? Gabung di PawKu',
        color: const Color(0xFFE64980),
        onTap: _openMitraGate,
      );
    }

    final pending = mitras.where((m) => m.status == 'pending').length;
    final approved = mitras.where((m) => m.status == 'approved').length;
    final rejected = mitras.where((m) => m.status == 'rejected').length;

    late String subtitle;
    late Color color;
    if (pending > 0) {
      subtitle = '$pending menunggu persetujuan Admin';
      color = const Color(0xFFF59F00); // amber, senada sama Riwayat Booking
    } else if (approved == 0 && rejected > 0) {
      subtitle = 'Pendaftaran ditolak Admin';
      color = const Color(0xFFE03131); // merah tegas
    } else {
      subtitle = '$approved aktif — ketuk buat kelola';
      color = const Color(0xFF12B886); // teal, senada sama Cari Petshop
    }

    return _MenuItemData(
      icon: Icons.storefront,
      title: 'Mitra Saya (${mitras.length})',
      subtitle: subtitle,
      color: color,
      onTap: _openMitraGate,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProfileData>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data?.profile;
        final mitras = snapshot.data?.mitras ?? const <Petshop>[];
        final email = supabase.auth.currentUser?.email ?? '-';
        final avatarUrl = profile?['avatar_url'] as String?;
        final tier = profile?['subscription_tier'] as String? ?? 'free';
        final username = profile?['username'] as String? ?? 'Pengguna';

        final menuItems = <_MenuItemData>[
          _MenuItemData(
            icon: Icons.pets,
            title: 'Kucing Saya',
            color: const Color(0xFFFF7A45),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CatListScreen()),
            ),
          ),
          _MenuItemData(
            icon: Icons.edit_outlined,
            title: 'Edit Profil',
            color: const Color(0xFF4C6EF5),
            onTap: () => _showComingSoon('Edit profil'),
          ),
          _MenuItemData(
            icon: Icons.storefront_outlined,
            title: 'Cari Petshop',
            color: const Color(0xFF12B886),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PetshopListScreen()),
            ),
          ),
          _MenuItemData(
            icon: Icons.history,
            title: 'Riwayat Booking',
            color: const Color(0xFFF59F00),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BookingHistoryScreen()),
            ),
          ),
          _buildMitraMenuItem(mitras),
          _MenuItemData(
            icon: Icons.workspace_premium_outlined,
            title: 'Upgrade ke Premium',
            color: const Color(0xFF7048E8),
            onTap: () => _showComingSoon('Upgrade premium'),
          ),
        ];

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, const Color(0xFF9775FA)],
                ),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 42,
                      backgroundColor: AppColors.dotInactive,
                      backgroundImage:
                          avatarUrl != null ? NetworkImage(avatarUrl) : null,
                      child: avatarUrl == null
                          ? const Icon(Icons.person,
                              size: 38, color: AppColors.primary)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    username,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _roleLabel(profile?['role'] as String?),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (tier != 'free')
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFD43B),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            tier.toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFF7A4E00),
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  for (final item in menuItems) _MenuTile(item: item),
                  const SizedBox(height: 8),
                  _MenuTile(
                    item: _MenuItemData(
                      icon: Icons.logout,
                      title: 'Keluar',
                      color: Colors.red,
                      onTap: _handleLogout,
                      isDestructive: true,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ProfileData {
  final Map<String, dynamic>? profile;
  final List<Petshop> mitras;
  _ProfileData({required this.profile, required this.mitras});
}

class _MenuItemData {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;
  final bool isDestructive;

  const _MenuItemData({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.color,
    required this.onTap,
    this.isDestructive = false,
  });
}

class _MenuTile extends StatelessWidget {
  final _MenuItemData item;
  const _MenuTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: item.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(item.icon, color: item.color, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: item.isDestructive
                              ? Colors.red
                              : Theme.of(context).textTheme.bodyLarge?.color ??
                                  Colors.black87,
                        ),
                      ),
                      if (item.subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: item.color,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!item.isDestructive)
                  Icon(Icons.chevron_right,
                      color: AppColors.textSecondary.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}