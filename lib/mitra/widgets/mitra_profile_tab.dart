import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/paw_loader.dart';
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

  /// true = dibuka ADMIN KLINIK: foto, profil, dan jam operasional hanya
  /// dikelola owner, jadi menu edit disembunyikan.
  final bool clinicAdmin;
  const MitraProfileTab({
    super.key,
    required this.petshop,
    required this.onPetshopUpdated,
    this.clinicAdmin = false,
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
    // Nama, ikon, dan warna jenis usaha (Shop / Clinic / Hotel / Grooming)
    final info = mitraTypeInfo(petshop.mitraType);
    // Foto toko: logo dulu, lalu foto galeri pertama, lalu photo_url lama.
    final image = petshop.displayImageUrl;
    final hasAddress = petshop.address != null && petshop.address!.isNotEmpty;

    const frameSize = 96.0;

    final fallback = Container(
      width: frameSize,
      height: frameSize,
      color: info.soft,
      child: Icon(info.icon, size: 42, color: info.color),
    );

    return ListView(
      // Padding bawah ekstra supaya tile terakhir tidak tertutup
      // navigasi bawah yang melayang.
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
      children: [
        // ---- Kartu identitas usaha ----
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: info.color.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: info.color.withValues(alpha: 0.16),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              // Banner warna jenis usaha + foto yang menumpang di tepinya
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(27)),
                    child: Container(
                      height: 92,
                      width: double.infinity,
                      decoration: BoxDecoration(gradient: info.strongGradient),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -24,
                            top: -34,
                            child: Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                          Positioned(
                            left: -18,
                            bottom: -46,
                            child: Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -frameSize / 2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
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
                                      color: info.soft,
                                      child: Center(
                                        child: PawLoader(
                                            size: 14, color: info.color),
                                      ),
                                    );
                                  },
                                )
                              : fallback,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              // Ruang untuk bagian foto yang menjorok ke bawah banner
              const SizedBox(height: frameSize / 2 + 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  petshop.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              // Jenis usaha + status, sejajar dan seragam
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _StatusChip(
                    icon: info.icon,
                    text: info.label,
                    color: info.deep,
                    background: info.soft,
                  ),
                  const _StatusChip(
                    dot: true,
                    text: 'Aktif',
                    color: AppColors.success,
                    background: AppColors.successSoft,
                  ),
                ],
              ),
              if (hasAddress) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: info.soft.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.location_on_rounded,
                            size: 18, color: info.deep),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            petshop.address!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        ),
        if (!clinicAdmin) ...[
        const SizedBox(height: 16),
        _PhotoSection(
          urls: petshop.galleryPhotoUrls,
          info: info,
          onManage: () => _openPhotos(context),
        ),
        const SizedBox(height: 26),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Text('Kelola usaha',
              style: Theme.of(context).textTheme.titleMedium),
        ),
        _ProfileTile(
          icon: Icons.edit_rounded,
          iconColor: info.deep,
          iconSoft: info.soft,
          accent: info.color,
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
          iconColor: info.deep,
          iconSoft: info.soft,
          accent: info.color,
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
        ],
        if (clinicAdmin) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: info.soft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.badge_rounded, size: 20, color: info.deep),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Kamu masuk sebagai Admin Klinik. Profil, foto, jam operasional, '
                    'dan layanan klinik dikelola oleh owner.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: info.deep,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        _ProfileTile(
          icon: Icons.logout_rounded,
          iconColor: AppColors.danger,
          iconSoft: AppColors.danger.withValues(alpha: 0.1),
          accent: AppColors.danger,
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
  final MitraTypeInfo info;
  final VoidCallback onManage;
  const _PhotoSection({
    required this.urls,
    required this.info,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    final color = info.color;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: color.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.07),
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
              Icon(Icons.photo_library_rounded, size: 18, color: info.deep),
              const SizedBox(width: 8),
              const Text('Foto Usaha',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: info.soft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text('${urls.length}/10',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: info.deep)),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onManage,
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('Kelola'),
                style: TextButton.styleFrom(foregroundColor: info.deep),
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
                        color: info.soft,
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
                                  color: info.soft,
                                  child: Icon(Icons.broken_image_outlined,
                                      size: 20, color: info.color),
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
  final Color accent;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  const _ProfileTile({
    required this.icon,
    required this.iconColor,
    required this.iconSoft,
    required this.accent,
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
            border: Border.all(color: accent.withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.08),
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
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: titleColor)),
                    if (subtitle != null)
                      Text(subtitle!,
                          style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              if (titleColor == null)
                Icon(Icons.chevron_right_rounded, color: accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chip kecil seragam untuk jenis usaha dan status di kartu profil.
class _StatusChip extends StatelessWidget {
  final IconData? icon;
  final bool dot;
  final String text;
  final Color color;
  final Color background;
  const _StatusChip({
    this.icon,
    this.dot = false,
    required this.text,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) Icon(icon, size: 14, color: color),
          if (dot)
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          const SizedBox(width: 6),
          Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
          ),
        ],
      ),
    );
  }
}