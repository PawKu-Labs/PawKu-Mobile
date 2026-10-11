// lib/admin/widgets/banner_manager_tab.dart
import 'dart:math' show max;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pawku/admin/services/admin_service.dart';
import 'package:pawku/admin/widgets/banner_image_processor.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/promo/models/promo_banner.dart';

/// Tab admin: unggah / aktifkan / hapus banner promo untuk Beranda user.
class BannerManagerTab extends StatefulWidget {
  const BannerManagerTab({super.key});

  @override
  State<BannerManagerTab> createState() => _BannerManagerTabState();
}

class _BannerManagerTabState extends State<BannerManagerTab> {
  static const _maxBanners = 10;

  final _service = AdminService();
  final _picker = ImagePicker();
  late Future<List<PromoBanner>> _future = _service.getAllBanners();
  bool _busy = false;

  void _reload() {
    // Pakai kurung kurawal: kalau pakai =>, callback setState mengembalikan
    // Future dan Flutter melempar error.
    setState(() {
      _future = _service.getAllBanners();
    });
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _add(List<PromoBanner> current) async {
    if (current.length >= _maxBanners) {
      _toast('Maksimal $_maxBanners banner. Hapus yang lama dulu.');
      return;
    }
    final picked =
        await _picker.pickImage(source: ImageSource.gallery, maxWidth: 2400);
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      final raw = await picked.readAsBytes();
      final (bytes, error) = await compute(processBannerImage, raw);
      if (!mounted) return;
      if (bytes == null) {
        _toast(error ?? 'Foto gagal diproses.');
        return;
      }
      final ok = await _confirmPreview(bytes);
      if (ok != true) return;

      final next = current.isEmpty
          ? 0
          : current.map((b) => b.sortOrder).reduce(max) + 1;
      await _service.uploadBanner(bytes, sortOrder: next);
      _toast('Banner berhasil diunggah');
      _reload();
    } catch (e) {
      _toast('Gagal mengunggah: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmPreview(Uint8List bytes) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pratinjau banner'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: kPromoAspect,
                child: Image.memory(bytes, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Foto dipotong bagian tengahnya ke rasio 16:9. '
              'Begini tampilannya di Beranda user.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Unggah')),
        ],
      ),
    );
  }

  Future<void> _toggle(PromoBanner b, bool value) async {
    try {
      await _service.setBannerActive(b.id, value);
      _reload();
    } catch (e) {
      _toast('Gagal mengubah status: $e');
    }
  }

  Future<void> _delete(PromoBanner b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus banner ini?'),
        content: const Text(
            'Banner akan hilang dari Beranda semua user dan tidak bisa '
            'dikembalikan. Kalau cuma mau menyembunyikan sementara, '
            'matikan saklar "Tampil".'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.deleteBanner(b);
      _toast('Banner dihapus');
      _reload();
    } catch (e) {
      _toast('Gagal menghapus: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        try {
          await _future;
        } catch (_) {}
      },
      child: FutureBuilder<List<PromoBanner>>(
        future: _future,
        builder: (context, snap) {
          final banners = snap.data ?? const <PromoBanner>[];
          return ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _header(context),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: _body(snap, banners),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.of(context).padding.top + 18, 20, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Icons.photo_library_rounded,
                color: Colors.white, size: 28),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Banner Promosi',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                SizedBox(height: 3),
                Text('Tampil di Beranda user, geser tiap 3 detik',
                    style: TextStyle(color: Colors.white, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
      AsyncSnapshot<List<PromoBanner>> snap, List<PromoBanner> banners) {
    if (snap.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (snap.hasError) {
      return Column(
        children: [
          const SizedBox(height: 24),
          Text('Gagal memuat banner:\n${snap.error}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _reload, child: const Text('Coba lagi')),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Foto otomatis dipotong ke rasio 16:9 (1280 × 720) supaya semua '
          'banner berukuran sama. Pilih foto landscape, minimal lebar 800 px. '
          'Maksimal $_maxBanners banner. Semua banner yang "Tampil" berjalan '
          'bergantian di Beranda user.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _busy ? null : () => _add(banners),
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2, color: Colors.white),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(_busy ? 'Memproses…' : 'Tambah banner'),
          ),
        ),
        const SizedBox(height: 18),
        if (banners.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'Belum ada banner.\nBeranda user tidak menampilkan bagian promo.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          )
        else
          for (var i = 0; i < banners.length; i++)
            _BannerCard(
              index: i,
              banner: banners[i],
              onToggle: (v) => _toggle(banners[i], v),
              onDelete: () => _delete(banners[i]),
            ),
      ],
    );
  }
}

class _BannerCard extends StatelessWidget {
  final int index;
  final PromoBanner banner;
  final ValueChanged<bool> onToggle;
  final VoidCallback onDelete;

  const _BannerCard({
    required this.index,
    required this.banner,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: AspectRatio(
              aspectRatio: kPromoAspect,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    banner.imageUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 1080,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.primarySoft,
                      alignment: Alignment.center,
                      child: const Icon(Icons.image_not_supported_outlined),
                    ),
                  ),
                  if (!banner.isActive)
                    Container(
                      color: Colors.black.withValues(alpha: 0.5),
                      alignment: Alignment.center,
                      child: const Text('Disembunyikan',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Row(
              children: [
                Text('Banner ${index + 1}',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13.5)),
                const Spacer(),
                const Text('Tampil', style: TextStyle(fontSize: 12.5)),
                const SizedBox(width: 6),
                Switch(
                  value: banner.isActive,
                  activeTrackColor: AppColors.primary,
                  onChanged: onToggle,
                ),
                IconButton(
                  tooltip: 'Hapus',
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: AppColors.danger),
                  onPressed: onDelete,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}