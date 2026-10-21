import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';
import 'package:pawku/features/account/edit_profile_screen.dart';
import 'package:pawku/features/home/widgets/settings_tab.dart';
import 'package:pawku/features/premium/premium_entry.dart';

/// Tab Profil: identitas akun, pintasan data pribadi, dan Pengaturan.
class ProfileTab extends StatefulWidget {
  /// Dipanggil setelah profil berhasil diubah, supaya Beranda (yang
  /// menyapa pakai username) ikut menyegarkan diri.
  final VoidCallback? onChanged;
  const ProfileTab({super.key, this.onChanged});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late Future<Map<String, dynamic>?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _fetchData();
  }

  Future<Map<String, dynamic>?> _fetchData() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;
    return supabase.from('profiles').select().eq('id', userId).maybeSingle();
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

  /// Langganan dianggap aktif hanya kalau belum kedaluwarsa (sama seperti
  /// aturan is_premium / is_owner_premium di database).
  bool _isActive(String? tier, dynamic expiresRaw) {
    if (tier == null || tier == 'free') return false;
    final exp = expiresRaw is String ? DateTime.tryParse(expiresRaw) : null;
    return exp != null && exp.isAfter(DateTime.now());
  }

  Future<void> _openEditProfile() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    if (!mounted) return;
    // Foto profil tersimpan sendiri tanpa tombol Simpan, jadi selalu segarkan.
    setState(() => _profileFuture = _fetchData());
    if (changed == true) widget.onChanged?.call();
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Pengaturan')),
          body: const SettingsTab(),
        ),
      ),
    );
  }

  Future<void> _openPremium({
    required bool ownerActive,
    required bool mitraActive,
  }) async {
    final changed = await openPremiumFromProfile(
      context,
      ownerActive: ownerActive,
      mitraActive: mitraActive,
    );
    if (!mounted) return;
    // Status premium berubah (mis. percobaan gratis dimulai) -> segarkan
    // badge premium di header profil.
    if (changed == true) setState(() => _profileFuture = _fetchData());
  }

  Widget _badge(String text, {required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final profile = snapshot.data;
        final email = supabase.auth.currentUser?.email ?? '-';
        final avatarUrl = profile?['avatar_url'] as String?;
        final username = profile?['username'] as String? ?? 'Pengguna';

        // Dua langganan terpisah: Mitra dan Pemilik Kucing.
        final mitraTier = profile?['subscription_tier'] as String? ?? 'free';
        final ownerTier =
            profile?['owner_subscription_tier'] as String? ?? 'free';
        final mitraActive =
            _isActive(mitraTier, profile?['subscription_expires_at']);
        final ownerActive =
            _isActive(ownerTier, profile?['owner_subscription_expires_at']);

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
            onTap: _openEditProfile,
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
          _MenuItemData(
            icon: Icons.workspace_premium_outlined,
            title: (ownerActive && mitraActive)
                ? 'Kelola Premium'
                : 'Upgrade ke Premium',
            color: const Color(0xFF7048E8),
            onTap: () => _openPremium(
              ownerActive: ownerActive,
              mitraActive: mitraActive,
            ),
          ),
          _MenuItemData(
            icon: Icons.settings_outlined,
            title: 'Pengaturan',
            color: const Color(0xFF868E96),
            onTap: _openSettings,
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
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _badge(
                        _roleLabel(profile?['role'] as String?),
                        bg: Colors.white.withValues(alpha: 0.22),
                        fg: Colors.white,
                      ),
                      if (ownerActive)
                        _badge(
                          'PEMILIK ${ownerTier.toUpperCase()}',
                          bg: const Color(0xFFFFD43B),
                          fg: const Color(0xFF7A4E00),
                        ),
                      if (mitraActive)
                        _badge(
                          'MITRA ${mitraTier.toUpperCase()}',
                          bg: const Color(0xFFFFD43B),
                          fg: const Color(0xFF7A4E00),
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
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MenuItemData {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  const _MenuItemData({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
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
                  child: Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: Theme.of(context).textTheme.bodyLarge?.color ??
                          Colors.black87,
                    ),
                  ),
                ),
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