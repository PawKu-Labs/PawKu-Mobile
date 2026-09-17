import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';

class MitraProfileTab extends StatelessWidget {
  final Petshop petshop;
  const MitraProfileTab({super.key, required this.petshop});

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
        Center(
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                  image: petshop.photoUrl != null
                      ? DecorationImage(
                          image: NetworkImage(petshop.photoUrl!),
                          fit: BoxFit.cover)
                      : null,
                ),
                child: petshop.photoUrl == null
                    ? const Icon(Icons.storefront,
                        size: 36, color: AppColors.primary)
                    : null,
              ),
              const SizedBox(height: 12),
              Text(petshop.name,
                  style: Theme.of(context).textTheme.headlineSmall),
              if (petshop.address != null)
                Text(petshop.address!,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Chip(
                label: const Text('Mitra Petshop — Aktif'),
                backgroundColor: AppColors.success.withValues(alpha: 0.12),
                labelStyle: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                    fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.edit_outlined, color: AppColors.primary),
            title: const Text('Edit Profil Toko'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Belum tersedia, nyusul ya 👀')),
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.only(bottom: 20),
          child: ListTile(
            leading:
                const Icon(Icons.logout, color: AppColors.danger),
            title: const Text('Keluar', style: TextStyle(color: AppColors.danger)),
            onTap: () => _handleLogout(context),
          ),
        ),
      ],
    );
  }
}