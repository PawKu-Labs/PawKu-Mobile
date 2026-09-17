import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late Future<Map<String, dynamic>?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _fetchProfile();
  }

  Future<Map<String, dynamic>?> _fetchProfile() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;
    return await supabase
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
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
        final tier = profile?['subscription_tier'] as String? ?? 'free';

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.dotInactive,
                    backgroundImage:
                        avatarUrl != null ? NetworkImage(avatarUrl) : null,
                    child: avatarUrl == null
                        ? const Icon(Icons.person,
                            size: 40, color: AppColors.primary)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    profile?['username'] as String? ?? 'Pengguna',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(email,
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(
                        label: Text(_roleLabel(profile?['role'] as String?)),
                        backgroundColor:
                            AppColors.primarySoft,
                      ),
                      if (tier != 'free')
                        Chip(
                          label: Text(tier.toUpperCase()),
                          backgroundColor: AppColors.petshop,
                          labelStyle: const TextStyle(color: Colors.white),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            _MenuTile(
              icon: Icons.pets,
              title: 'Kucing Saya',
              color: AppColors.weightAccent,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CatListScreen()),
              ),
            ),
            _MenuTile(
              icon: Icons.edit_outlined,
              title: 'Edit Profil',
              color: AppColors.bathing,
              onTap: () => _showComingSoon('Edit profil'),
            ),
            _MenuTile(
              icon: Icons.storefront_outlined,
              title: 'Cari Petshop',
              color: AppColors.petshop,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PetshopListScreen()),
              ),
            ),
            _MenuTile(
              icon: Icons.history,
              title: 'Riwayat Booking',
              color: AppColors.booking,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const BookingHistoryScreen()),
              ),
            ),
            _MenuTile(
              icon: Icons.workspace_premium_outlined,
              title: 'Upgrade ke Premium',
              color: AppColors.vaccine,
              onTap: () => _showComingSoon('Upgrade premium'),
            ),
            const SizedBox(height: 12),
            _MenuTile(
              icon: Icons.logout,
              title: 'Keluar',
              color: Colors.red,
              onTap: _handleLogout,
            ),
          ],
        );
      },
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final Color color;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    final isDanger = color == Colors.red;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: TextStyle(color: isDanger ? color : null)),
        trailing: isDanger ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}