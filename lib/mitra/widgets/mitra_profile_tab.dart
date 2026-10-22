import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/edit_petshop_profile_screen.dart';
import 'package:pawku/mitra/edit_operating_hours_screen.dart';
import 'package:pawku/mitra/manage_mitra_photos_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

class MitraProfileTab extends StatelessWidget {
  final Petshop petshop;

  /// Dipanggil kalau layar Edit Profil / Jam Operasional / Kelola Foto pop
  /// dengan hasil true -- minta MitraDashboardScreen narik ulang data toko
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

  Future<void> _openPhotos(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ManageMitraPhotosScreen(petshop: petshop),
      ),
    );
    if (saved == true) onPetshopUpdated();
  }

  @override
  Widget build(BuildContext context) {
    // Nama & ikon jenis usaha (Pet Shop / Klinik / Hotel / Grooming)
    final info = mitraTypeInfo(petshop.mitraType);
    // Foto toko: logo dulu, lalu foto galeri pertama, lalu photo_url lama.
    final image = petshop.displayImageUrl;
    final hasAddress = petshop.address != null && petshop.address!.isNotEmpty;

    const frameSize = 112.0;

    final fallback = Container(
      width: frameSize,
      height: frameSize,
      color: AppColors.primarySoft,
      child: Icon(info.icon, size: 42, color: AppColors.primary),
    );

    return ListView(
      // Padding bawah ekstra supaya tile terakhir tidak tertutup
      // navigasi bawah yang melayang.
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 22),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: AppColors.divider),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              // Foto toko dalam bingkai
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: SizedBox(
                    width: frameSize,
                    height: frameSize,
                    child: image != null
                        ? Image.network(
                            image,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => fallback,
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return Container(
                                color: AppColors.primarySoft,
                                child: const Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  ),
                                ),
                              );
                            },
                          )
                        : fallback,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                petshop.name,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              if (hasAddress) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 2),
                      child: Icon(Icons.location_on_outlined,
                          size: 15, color: AppColors.textSecondary),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        petshop.address!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Jenis usaha (netral)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(info.icon,
                            size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          info.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Status aktif
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Aktif',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _PhotoSection(
          urls: petshop.galleryPhotoUrls,
          color: info.color,
          onManage: () => _openPhotos(context),
        ),
        const SizedBox(height: 24),
        _ProfileTile(
          icon: Icons.edit_rounded,
          iconColor: AppColors.booking,
          iconSoft: AppColors.bookingSoft,
          title: 'Edit Profil Toko',
          subtitle: 'Nama, deskripsi, aturan & lokasi',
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

/// Foto-foto usaha yang diunggah saat mendaftar, lengkap dengan tombol
/// Kelola (tambah / hapus / jadikan foto utama).
class _PhotoSection extends StatelessWidget {
  final List<String> urls;
  final Color color;
  final VoidCallback onManage;
  const _PhotoSection({
    required this.urls,
    required this.color,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.photo_library_rounded, size: 18, color: color),
              const SizedBox(width: 8),
              const Text('Foto Usaha',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${urls.length}/10',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color)),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onManage,
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('Kelola'),
                style: TextButton.styleFrom(foregroundColor: color),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: urls.isEmpty
                ? GestureDetector(
                    onTap: onManage,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.add_a_photo_rounded, color: color),
                          const SizedBox(height: 6),
                          Text('Belum ada foto. Ketuk untuk menambah.',
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  )
                : SizedBox(
                    height: 84,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: urls.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => GestureDetector(
                        onTap: onManage,
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                urls[i],
                                width: 84,
                                height: 84,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 84,
                                  height: 84,
                                  color: AppColors.dotInactive
                                      .withValues(alpha: 0.3),
                                  child: const Icon(
                                      Icons.broken_image_outlined,
                                      size: 20,
                                      color: AppColors.textSecondary),
                                ),
                              ),
                            ),
                            if (i == 0)
                              Positioned(
                                left: 5,
                                bottom: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                  child: const Text('Utama',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700)),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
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