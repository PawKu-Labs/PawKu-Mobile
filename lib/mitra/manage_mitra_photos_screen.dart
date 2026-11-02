import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// Batas foto galeri (sama dengan constraint database mitras_gallery_max_10).
const int _kMaxPhotos = 10;

/// Satu foto di daftar: sudah tersimpan di server (url) atau baru dipilih
/// dari HP (file) dan belum diunggah.
class _Photo {
  final String? url;
  final File? file;
  const _Photo.remote(String this.url) : file = null;
  const _Photo.local(File this.file) : url = null;
  bool get isRemote => url != null;
}

/// Kelola foto usaha setelah mendaftar: tambah, hapus, jadikan foto utama,
/// dan ganti logo. Perubahan baru tersimpan saat menekan "Simpan Perubahan".
///
/// Mengembalikan `true` lewat Navigator.pop kalau ada perubahan tersimpan.
class ManageMitraPhotosScreen extends StatefulWidget {
  final Petshop petshop;
  const ManageMitraPhotosScreen({super.key, required this.petshop});

  @override
  State<ManageMitraPhotosScreen> createState() =>
      _ManageMitraPhotosScreenState();
}

class _ManageMitraPhotosScreenState extends State<ManageMitraPhotosScreen> {
  final _service = MitraService();

  late final List<String> _origGallery;
  late final String? _origLogo;

  late List<_Photo> _gallery;
  String? _logoUrl;
  File? _logoFile;
  bool _saving = false;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  @override
  void initState() {
    super.initState();
    _origGallery = List<String>.from(widget.petshop.galleryPhotoUrls);
    _origLogo = widget.petshop.logoUrl;
    _gallery = _origGallery.map((u) => _Photo.remote(u)).toList();
    _logoUrl = _origLogo;
  }

  bool get _dirty {
    if (_logoFile != null || _logoUrl != _origLogo) return true;
    if (_gallery.length != _origGallery.length) return true;
    for (var i = 0; i < _gallery.length; i++) {
      final p = _gallery[i];
      if (!p.isRemote || p.url != _origGallery[i]) return true;
    }
    return false;
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------------------------------------------------------------
  // Aksi foto
  // ---------------------------------------------------------------
  Future<void> _addPhotos() async {
    if (_gallery.length >= _kMaxPhotos) {
      _snack('Maksimal $_kMaxPhotos foto. Hapus salah satu dulu.');
      return;
    }
    final picked = await ImagePicker().pickMultiImage(imageQuality: 70);
    if (picked.isEmpty) return;
    var overflow = false;
    setState(() {
      for (final p in picked) {
        if (_gallery.length < _kMaxPhotos) {
          _gallery.add(_Photo.local(File(p.path)));
        } else {
          overflow = true;
        }
      }
    });
    if (overflow) _snack('Maksimal $_kMaxPhotos foto, sebagian tidak ditambahkan.');
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) {
      setState(() => _logoFile = File(picked.path));
    }
  }

  void _removeLogo() {
    setState(() {
      _logoFile = null;
      _logoUrl = null;
    });
  }

  void _setMain(int index) {
    setState(() {
      final p = _gallery.removeAt(index);
      _gallery.insert(0, p);
    });
  }

  void _delete(int index) {
    if (_gallery.length <= 1) {
      _snack('Minimal 1 foto usaha. Tambah foto baru dulu sebelum menghapus ini.');
      return;
    }
    setState(() => _gallery.removeAt(index));
  }

  void _preview(_Photo p) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(12),
          child: InteractiveViewer(
            child: p.isRemote
                ? Image.network(p.url!, fit: BoxFit.contain)
                : Image.file(p.file!, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Future<void> _openTileMenu(int index) async {
    final p = _gallery[index];
    final info = _info;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.dotInactive,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Icon(Icons.zoom_in_rounded, color: info.deep),
                title: const Text('Lihat foto'),
                onTap: () => Navigator.pop(ctx, 'view'),
              ),
              if (index != 0)
                ListTile(
                  leading: const Icon(Icons.star_rounded,
                      color: AppColors.warning),
                  title: const Text('Jadikan foto utama'),
                  onTap: () => Navigator.pop(ctx, 'main'),
                ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
                title: const Text('Hapus foto',
                    style: TextStyle(color: Colors.red)),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (action == 'view') {
      _preview(p);
    } else if (action == 'main') {
      _setMain(index);
    } else if (action == 'delete') {
      _delete(index);
    }
  }

  // ---------------------------------------------------------------
  // Simpan
  // ---------------------------------------------------------------
  Future<void> _save() async {
    if (_gallery.isEmpty) {
      _snack('Minimal 1 foto usaha.');
      return;
    }
    setState(() => _saving = true);
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;

      String? logoUrl = _logoUrl;
      if (_logoFile != null) {
        logoUrl = await _service.uploadPetshopPhoto(
            _logoFile!.path, 'logo_$stamp.jpg');
      }

      // Unggah foto baru bersamaan, lalu susun ulang sesuai urutan di layar.
      final locals = <int>[
        for (var i = 0; i < _gallery.length; i++)
          if (!_gallery[i].isRemote) i,
      ];
      final uploaded = await Future.wait([
        for (final i in locals)
          _service.uploadPetshopPhoto(
              _gallery[i].file!.path, 'gallery_${stamp}_$i.jpg'),
      ]);
      final uploadedByIndex = {
        for (var k = 0; k < locals.length; k++) locals[k]: uploaded[k],
      };
      final finalUrls = <String>[
        for (var i = 0; i < _gallery.length; i++)
          _gallery[i].isRemote ? _gallery[i].url! : uploadedByIndex[i]!,
      ];

      await _service.updateMitraPhotos(
        widget.petshop.id,
        logoUrl: logoUrl,
        galleryPhotoUrls: finalUrls,
      );

      // Foto yang sudah tidak dipakai dihapus dari penyimpanan (best effort).
      final removed = <String>[
        ..._origGallery.where((u) => !finalUrls.contains(u)),
        if (_origLogo != null && _origLogo != logoUrl) _origLogo,
      ];
      await _service.removeStoredPhotos(removed);

      if (!mounted) return;
      _snack('Foto usaha diperbarui');
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan foto belum disimpan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lanjut edit')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buang', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final info = _info;

    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Kelola Foto Usaha'),
          backgroundColor: AppColors.background,
          scrolledUnderElevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            // ---- Logo ----
            _SectionCard(
              title: 'Logo',
              trailing: 'Opsional',
              info: info,
              child: Row(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: info.soft,
                      border: Border.all(
                          color: info.color.withValues(alpha: 0.5), width: 2),
                      image: _logoFile != null
                          ? DecorationImage(
                              image: FileImage(_logoFile!), fit: BoxFit.cover)
                          : (_logoUrl != null
                              ? DecorationImage(
                                  image: NetworkImage(_logoUrl!),
                                  fit: BoxFit.cover)
                              : null),
                    ),
                    child: (_logoFile == null && _logoUrl == null)
                        ? Icon(info.icon, color: info.color, size: 30)
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _pickLogo,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: info.deep,
                            side: BorderSide(color: info.color),
                          ),
                          icon: const Icon(Icons.image_outlined, size: 18),
                          label: Text(_logoFile == null && _logoUrl == null
                              ? 'Pilih logo'
                              : 'Ganti logo'),
                        ),
                        if (_logoFile != null || _logoUrl != null)
                          TextButton(
                            onPressed: _saving ? null : _removeLogo,
                            style: TextButton.styleFrom(
                                foregroundColor: AppColors.danger),
                            child: const Text('Hapus'),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ---- Foto usaha ----
            _SectionCard(
              title: 'Foto Usaha',
              trailing: '${_gallery.length}/$_kMaxPhotos',
              info: info,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ketuk foto untuk melihat, menjadikannya foto utama, atau '
                    'menghapusnya. Foto pertama tampil sebagai foto utama '
                    '(kalau tidak ada logo). Minimal 1, maksimal $_kMaxPhotos.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    children: [
                      for (var i = 0; i < _gallery.length; i++) _tile(i),
                      if (_gallery.length < _kMaxPhotos) _addTile(),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(
              20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
          decoration: BoxDecoration(
            color: AppColors.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 14,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: info.color,
                foregroundColor: info.onColor,
                disabledBackgroundColor: info.color.withValues(alpha: 0.5),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: (_saving || !_dirty) ? null : _save,
              child: _saving
                  ? PawLoader(size: 14, color: info.onColor)
                  : const Text('Simpan Perubahan',
                      style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tile(int index) {
    final p = _gallery[index];
    return GestureDetector(
      onTap: _saving ? null : () => _openTileMenu(index),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: p.isRemote
                ? Image.network(
                    p.url!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: AppColors.dotInactive.withValues(alpha: 0.3),
                      child: const Icon(Icons.broken_image_outlined,
                          color: AppColors.textSecondary),
                    ),
                  )
                : Image.file(p.file!, fit: BoxFit.cover),
          ),
          if (index == 0)
            Positioned(
              left: 6,
              bottom: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Utama',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          if (!p.isRemote)
            Positioned(
              left: 6,
              top: 6,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.success,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Baru',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          Positioned(
            right: 5,
            top: 5,
            child: GestureDetector(
              onTap: _saving ? null : () => _delete(index),
              child: const CircleAvatar(
                radius: 11,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close, size: 14, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addTile() {
    final info = _info;
    return GestureDetector(
      onTap: _saving ? null : _addPhotos,
      child: Container(
        decoration: BoxDecoration(
          color: info.soft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: info.color.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_rounded, color: info.deep),
            const SizedBox(height: 6),
            Text('Tambah',
                style: TextStyle(
                    color: info.deep,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String trailing;
  final MitraTypeInfo info;
  final Widget child;
  const _SectionCard({
    required this.title,
    required this.trailing,
    required this.info,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: info.color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: info.color.withValues(alpha: 0.07),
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
              Expanded(
                child: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 14.5)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: info.soft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(trailing,
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                        color: info.deep)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}