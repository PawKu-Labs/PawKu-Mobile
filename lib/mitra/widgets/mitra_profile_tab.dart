import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/edit_petshop_profile_screen.dart';
import 'package:pawku/mitra/edit_operating_hours_screen.dart';

class MitraProfileTab extends StatelessWidget {
  final Petshop petshop;
  /// Dipanggil kalau layar Edit Profil / Jam Operasional pop dengan
  /// hasil true -- minta MitraDashboardScreen narik ulang data toko
  /// biar semua tab langsung lihat versi terbaru.
  final VoidCallback onPetshopUpdated;
  const MitraProfileTab({
    super.key,
    required this.petshop,
    required this.onPetshopUpdated,
  });

  Future<void> _handleLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar'),
        content: const Text('Yakin mau keluar dari akun ini?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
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
      Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 28),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.petshopSoft,
                AppColors.petshopSoft.withValues(alpha: 0.5),
              ],
            ),
            borderRadius: BorderRadius.circular(26),
            boxShadow: [
              BoxShadow(
                color: AppColors.petshop.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.petshop, width: 2.6),
                ),
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    image: petshop.photoUrl != null
                        ? DecorationImage(
                            image: NetworkImage(petshop.photoUrl!),
                            fit: BoxFit.cover)
                        : null,
                  ),
                  child: petshop.photoUrl == null
                      ? const Icon(Icons.storefront_rounded,
                          size: 36, color: AppColors.petshop)
                      : null,
                ),
              ),
              const SizedBox(height: 14),
              Text(petshop.name,
                  style: Theme.of(context).textTheme.headlineSmall),
              if (petshop.address != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(petshop.address!,
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center),
                  ),
                ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.weightAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Mitra Petshop — Aktif',
                      style: TextStyle(
                          color: AppColors.weightAccent,
                          fontWeight: FontWeight.w600,
                          fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _ProfileTile(
          icon: Icons.edit_rounded,
          iconColor: AppColors.booking,
          iconSoft: AppColors.bookingSoft,
          title: 'Edit Profil Toko',
          subtitle: 'Nama, kontak, & deskripsi toko',
          onTap: () async {
            final saved = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => EditPetshopProfileScreen(petshop: petshop),
              ),
            );
            if (saved == true) onPetshopUpdated();
          },
        ),
        const SizedBox(height: 12),
        _ProfileTile(
          icon: Icons.schedule_rounded,
          iconColor: AppColors.feeding,
          iconSoft: AppColors.feedingSoft,
          title: 'Jam Operasional',
          subtitle: 'Atur kapan tokomu buka & tutup',
          onTap: () async {
            final saved = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => EditOperatingHoursScreen(petshop: petshop),
              ),
            );
            if (saved == true) onPetshopUpdated();
          },
        ),
        const SizedBox(height: 12),
        _ProfileTile(
          icon: Icons.logout_rounded,
          iconColor: AppColors.danger,
          iconSoft: AppColors.danger.withValues(alpha: 0.1),
          title: 'Keluar',
          titleColor: AppColors.danger,
          onTap: () => _handleLogout(context),
        ),
      ],
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconSoft;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  const _ProfileTile({
    required this.icon,
    required this.iconColor,
    required this.iconSoft,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: iconColor.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: iconSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: titleColor)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              if (titleColor == null)
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}