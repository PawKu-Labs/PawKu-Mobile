import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/account/about_screen.dart';
import 'package:pawku/features/account/account_security_screen.dart';
import 'package:pawku/features/account/help_screen.dart';

/// Tab Pengaturan. Notifikasi masih "nyusul"; Keamanan akun, Bantuan,
/// Tentang PawKu, dan Keluar sudah berfungsi.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  void _comingSoon(BuildContext context, String fitur) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$fitur belum tersedia, nyusul ya 👀')),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin mau keluar dari akun ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await supabase.auth.signOut();
    if (context.mounted) {
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = supabase.auth.currentUser?.email ?? '-';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text('Pengaturan', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text('Masuk sebagai $email',
            style: Theme.of(context).textTheme.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 20),
        const _GroupLabel('Akun'),
        _SettingTile(
          icon: Icons.notifications_outlined,
          title: 'Notifikasi',
          color: const Color(0xFFF59F00),
          onTap: () => _comingSoon(context, 'Pengaturan notifikasi'),
        ),
        _SettingTile(
          icon: Icons.lock_outline_rounded,
          title: 'Keamanan akun',
          color: const Color(0xFF4C6EF5),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AccountSecurityScreen()),
          ),
        ),
        const SizedBox(height: 10),
        const _GroupLabel('Dukungan'),
        _SettingTile(
          icon: Icons.help_outline_rounded,
          title: 'Bantuan',
          color: const Color(0xFF12B886),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const HelpScreen()),
          ),
        ),
        _SettingTile(
          icon: Icons.info_outline_rounded,
          title: 'Tentang PawKu',
          color: AppColors.primary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AboutScreen()),
          ),
        ),
        const SizedBox(height: 18),
        _SettingTile(
          icon: Icons.logout,
          title: 'Keluar',
          color: Colors.red,
          isDestructive: true,
          onTap: () => _logout(context),
        ),
      ],
    );
  }
}

class _GroupLabel extends StatelessWidget {
  final String text;
  const _GroupLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;
  final bool isDestructive;

  const _SettingTile({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
    this.isDestructive = false,
  });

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
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: color, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: isDestructive
                          ? Colors.red
                          : Theme.of(context).textTheme.bodyLarge?.color ??
                              Colors.black87,
                    ),
                  ),
                ),
                if (!isDestructive)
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