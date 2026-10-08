import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/models/mitra_type.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/widgets/map_picker_page.dart';

/// Batas foto galeri (sama dengan constraint database mitras_gallery_max_10).
const int kMaxGalleryPhotos = 10;

/// Wizard 4 langkah pendaftaran Mitra:
/// 0 Jenis Usaha, 1 Data Usaha, 2 Lokasi, 3 Jam Operasional.
///
/// Tidak ada input nomor telepon/WhatsApp khusus (arahan dosen). Mitra bebas
/// menulis tarif dan informasi lain di kolom aturan.
class CreateMitraWizardScreen extends StatefulWidget {
  final VoidCallback onSubmitted;

  /// Mitra yang sudah dimiliki (kalau ada). Dipakai untuk tombol
  /// "salin jam operasional dari Mitra sebelumnya" (alamat TIDAK disalin,
  /// karena tiap Mitra bisa berada di lokasi berbeda).
  final Petshop? prefillFrom;

  const CreateMitraWizardScreen({
    super.key,
    required this.onSubmitted,
    this.prefillFrom,
  });

  @override
  State<CreateMitraWizardScreen> createState() =>
      _CreateMitraWizardScreenState();
}

class _StepMeta {
  final String title;
  final IconData icon;
  const _StepMeta(this.title, this.icon);
}

const _kSteps = [
  _StepMeta('Jenis Usaha', Icons.category_rounded),
  _StepMeta('Data Usaha', Icons.storefront_rounded),
  _StepMeta('Lokasi', Icons.location_on_rounded),
  _StepMeta('Jam Operasional', Icons.schedule_rounded),
];

TimeOfDay? _parseTime(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final p = raw.split(':');
  if (p.length < 2) return null;
  return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
}

String? _fmtTime(TimeOfDay? t) => t == null
    ? null
    : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

class _CreateMitraWizardScreenState extends State<CreateMitraWizardScreen> {
  final _service = MitraService();
  final _pageController = PageController();
  int _step = 0;
  bool _isSubmitting = false;

  // ----- Akun pemilik (hanya dilihat, otomatis dari akun yang login) -----
  Map<String, dynamic>? _owner;
  bool _ownerLoading = true;

  // ----- Step 0 -----
  MitraType? _type;

  // ----- Step 1 -----
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  final _rulesController = TextEditingController();
  File? _logoImage;
  final List<File> _galleryImages = [];
  bool _prefillApplied = false;
  bool _prefillLoading = false;

  // ----- Step 2 -----
  final _addressController = TextEditingController();
  final _provinceController = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  LatLng? _pickedLocation;

  // ----- Step 3 -----
  final List<_HourInput> _hours =
      List.generate(7, (i) => _HourInput(dayOfWeek: i));

  @override
  void initState() {
    super.initState();
    _loadOwner();
  }

  Future<void> _loadOwner() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _ownerLoading = false);
      return;
    }
    try {
      final res = await supabase
          .from('profiles')
          .select('full_name, username, phone_number, avatar_url')
          .eq('id', user.id)
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _owner = res;
        _ownerLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _ownerLoading = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _descController.dispose();
    _rulesController.dispose();
    _addressController.dispose();
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Validasi
  // ---------------------------------------------------------------
  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  bool _validateStep0() {
    if (_type == null) {
      _showError('Pilih jenis usaha dulu');
      return false;
    }
    return true;
  }

  bool _validateStep1() {
    if (_nameController.text.trim().isEmpty) {
      _showError('Nama usaha wajib diisi');
      return false;
    }
    if (_rulesController.text.trim().isEmpty) {
      _showError('Aturan & informasi layanan wajib diisi');
      return false;
    }
    if (_galleryImages.isEmpty) {
      _showError('Minimal 1 foto wajib diupload');
      return false;
    }
    return true;
  }

  bool _validateStep2() {
    if (_pickedLocation == null) {
      _showError('Pilih titik lokasi di peta dulu');
      return false;
    }
    if (_addressController.text.trim().isEmpty) {
      _showError('Alamat lengkap wajib diisi');
      return false;
    }
    return true;
  }

  List<OperatingHour> _hourModels() => _hours
      .map((h) => OperatingHour(
            dayOfWeek: h.dayOfWeek,
            isClosed: h.isClosed,
            is24h: h.is24h,
            openTime: _fmtTime(h.openTime),
            closeTime: _fmtTime(h.closeTime),
          ))
      .toList();

  bool _validateStep3() {
    final error = OperatingHour.validateWeek(_hourModels());
    if (error != null) {
      _showError(error);
      return false;
    }
    return true;
  }

  // ---------------------------------------------------------------
  // Navigasi
  // ---------------------------------------------------------------
  void _goToPage() {
    _pageController.animateToPage(_step,
        duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
  }

  void _nextStep() {
    FocusScope.of(context).unfocus();
    if (_step == 0 && !_validateStep0()) return;
    if (_step == 1 && !_validateStep1()) return;
    if (_step == 2 && !_validateStep2()) return;
    if (_step == 3) {
      if (_validateStep3()) _submit();
      return;
    }
    setState(() => _step++);
    _goToPage();
  }

  void _prevStep() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step--);
    _goToPage();
  }

  // ---------------------------------------------------------------
  // Foto
  // ---------------------------------------------------------------
  Future<void> _pickLogo() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) setState(() => _logoImage = File(picked.path));
  }

  Future<void> _pickGalleryImages() async {
    if (_galleryImages.length >= kMaxGalleryPhotos) {
      _showError('Maksimal $kMaxGalleryPhotos foto');
      return;
    }
    final picked = await ImagePicker().pickMultiImage(imageQuality: 70);
    if (picked.isEmpty) return;
    var overflow = false;
    setState(() {
      for (final p in picked) {
        if (_galleryImages.length < kMaxGalleryPhotos) {
          _galleryImages.add(File(p.path));
        } else {
          overflow = true;
        }
      }
    });
    if (overflow) _showError('Maksimal $kMaxGalleryPhotos foto');
  }

  // ---------------------------------------------------------------
  // Salin data dari Mitra sebelumnya
  // ---------------------------------------------------------------
  Future<void> _applyPrefill() async {
    final src = widget.prefillFrom;
    if (src == null) return;
    setState(() => _prefillLoading = true);
    try {
      final hours = await _service.getOperatingHours(src.id);
      if (!mounted) return;
      setState(() {
        for (final h in hours) {
          if (h.dayOfWeek < 0 || h.dayOfWeek > 6) continue;
          final t = _hours[h.dayOfWeek];
          t.isClosed = h.isClosed;
          t.is24h = h.is24h;
          t.openTime = _parseTime(h.openTime) ?? t.openTime;
          t.closeTime = _parseTime(h.closeTime) ?? t.closeTime;
        }
        _prefillApplied = true;
      });
      _showError('Jam operasional dari ${src.name} disalin. Cek lagi ya!');
    } catch (e) {
      if (mounted) _showError('Gagal mengambil data: $e');
    } finally {
      if (mounted) setState(() => _prefillLoading = false);
    }
  }

  // ---------------------------------------------------------------
  // Kirim
  // ---------------------------------------------------------------
  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;

      String? logoUrl;
      if (_logoImage != null) {
        logoUrl = await _service.uploadPetshopPhoto(
            _logoImage!.path, 'logo_$stamp.jpg');
      }

      final galleryUrls = await Future.wait(
        List.generate(
          _galleryImages.length,
          (i) => _service.uploadPetshopPhoto(
              _galleryImages[i].path, 'gallery_${stamp}_$i.jpg'),
        ),
      );

      final fullAddress = [
        _addressController.text.trim(),
        _districtController.text.trim(),
        _cityController.text.trim(),
        _provinceController.text.trim(),
      ].where((s) => s.isNotEmpty).join(', ');

      await _service.createMitra(
        mitraType: _type!.code,
        name: _nameController.text.trim(),
        description: _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        rulesText: _rulesController.text.trim(),
        logoUrl: logoUrl,
        galleryPhotoUrls: galleryUrls,
        address: fullAddress,
        latitude: _pickedLocation!.latitude,
        longitude: _pickedLocation!.longitude,
        hours: _hourModels(),
      );

      widget.onSubmitted();
    } catch (e) {
      if (mounted) _showError('Gagal mengirim: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  String get _word => _type?.businessWord ?? 'usaha';

  String _subtitle() {
    switch (_step) {
      case 0:
        return 'Pilih yang paling sesuai dengan usahamu';
      case 1:
        return 'Ceritakan ${_word}mu ke calon pelanggan';
      case 2:
        return 'Biar pemilik kucing gampang nemuin ${_word}mu';
      default:
        return 'Atur kapan ${_word}mu buka & tutup';
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _kSteps[_step];
    final accent = _type?.color ?? AppColors.primary;
    final accentSoft = _type?.colorSoft ?? AppColors.primarySoft;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Daftar Jadi Mitra'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _isSubmitting ? null : _prevStep,
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: _StepDots(current: _step, steps: _kSteps, color: accent),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(meta.icon, color: accent, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meta.title,
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(_subtitle(),
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                Text(
                  '${_step + 1}/${_kSteps.length}',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildStep0(),
                _buildStep1(),
                _buildStep2(),
                _buildStep3(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(accent),
    );
  }

  /// Bar tombol bawah: aman dari tombol navigasi HP (SafeArea) dan diberi
  /// jarak ekstra supaya tidak menempel ke tepi layar.
  Widget _buildBottomBar(Color accent) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: _isSubmitting ? null : _nextStep,
              child: _isSubmitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : Text(
                      _step < 3 ? 'Lanjut' : 'Kirim untuk Ditinjau',
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, {String? trailing}) {
    final accent = _type?.color ?? AppColors.primary;
    final soft = _type?.colorSoft ?? AppColors.primarySoft;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12.5,
                letterSpacing: 0.4,
              ),
            ),
          ),
          if (trailing != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                trailing,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 11.5,
                  color: accent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        alignLabelWithHint: true,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      );

  // ----- Step 0: pilih jenis -----
  Widget _buildStep0() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        for (final t in MitraType.values)
          _TypeCard(
            type: t,
            selected: _type == t,
            onTap: () => setState(() => _type = t),
          ),
        const SizedBox(height: 4),
        _InfoBox(
          icon: Icons.info_rounded,
          color: AppColors.primary,
          background: AppColors.primarySoft,
          text: 'Jenis usaha tidak bisa diubah setelah disetujui Admin. '
              'Punya usaha lain? Daftarkan sebagai Mitra baru kapan saja.',
        ),
      ],
    );
  }

  // ----- Step 1: data usaha -----
  Widget _buildStep1() {
    final t = _type ?? MitraType.shop;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('INFORMASI PEMILIK'),
          _OwnerCard(
            owner: _owner,
            email: supabase.auth.currentUser?.email,
            loading: _ownerLoading,
          ),
          const SizedBox(height: 24),
          Center(child: _buildLogoPicker(t)),
          const SizedBox(height: 24),
          _sectionTitle('INFORMASI USAHA'),
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(t.nameLabel, hint: t.nameHint),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descController,
            maxLines: 3,
            decoration: _decoration('Deskripsi Singkat', hint: t.descHint),
          ),
          const SizedBox(height: 24),
          _sectionTitle('ATURAN & INFORMASI LAYANAN'),
          TextField(
            controller: _rulesController,
            maxLines: 7,
            minLines: 5,
            decoration: _decoration('Aturan & Informasi', hint: t.rulesHint),
          ),
          const SizedBox(height: 10),
          _InfoBox(
            icon: Icons.chat_bubble_outline_rounded,
            color: AppColors.bathing,
            background: AppColors.bathingSoft,
            text: 'Tampil ke calon pelanggan di halaman ${_word}mu. '
                'Tulis tarif, syarat, dan aturan penting sesukamu.',
          ),
          const SizedBox(height: 24),
          _sectionTitle(
            t.photoLabel,
            trailing: '${_galleryImages.length}/$kMaxGalleryPhotos',
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '${t.photoHint} Minimal 1, maksimal $kMaxGalleryPhotos. '
              'Foto pertama jadi foto utama.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (var i = 0; i < _galleryImages.length; i++) _photoTile(i),
              if (_galleryImages.length < kMaxGalleryPhotos)
                _addPhotoTile(t),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLogoPicker(MitraType t) {
    return Column(
      children: [
        GestureDetector(
          onTap: _pickLogo,
          child: Stack(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: t.colorSoft,
                  border: Border.all(
                      color: t.color.withValues(alpha: 0.35), width: 2),
                  image: _logoImage != null
                      ? DecorationImage(
                          image: FileImage(_logoImage!), fit: BoxFit.cover)
                      : null,
                ),
                child: _logoImage == null
                    ? Icon(t.icon, color: t.color, size: 36)
                    : null,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: t.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.camera_alt_rounded,
                      size: 14, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text('Logo (opsional)', style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }

  Widget _photoTile(int index) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.file(_galleryImages[index], fit: BoxFit.cover),
        ),
        Positioned(
          right: 5,
          top: 5,
          child: GestureDetector(
            onTap: () => setState(() => _galleryImages.removeAt(index)),
            child: const CircleAvatar(
              radius: 11,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
        if (index == 0)
          Positioned(
            left: 6,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Utama',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }

  Widget _addPhotoTile(MitraType t) {
    return GestureDetector(
      onTap: _pickGalleryImages,
      child: Container(
        decoration: BoxDecoration(
          color: t.colorSoft,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.color.withValues(alpha: 0.35)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_a_photo_rounded, color: t.color),
            const SizedBox(height: 6),
            Text(
              'Tambah',
              style: TextStyle(
                  color: t.color, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  // ----- Step 2: lokasi -----

  /// Buka peta full-screen. Setelah user menekan "Pilih Lokasi Ini",
  /// alamat, provinsi, kota, kecamatan, dan koordinat terisi otomatis.
  /// Field yang tidak berhasil ditemukan geocoder dibiarkan apa adanya
  /// supaya isian manual user tidak terhapus.
  Future<void> _openMapPicker() async {
    FocusScope.of(context).unfocus();
    final accent = _type?.color ?? AppColors.primary;
    final result = await Navigator.of(context).push<PickedPlace>(
      MaterialPageRoute(
        builder: (_) =>
            MapPickerPage(initial: _pickedLocation, accent: accent),
      ),
    );
    if (result == null || !mounted) return;

    void fill(TextEditingController c, String v) {
      if (v.trim().isNotEmpty) c.text = v.trim();
    }

    setState(() {
      _pickedLocation = result.latLng;
      fill(_addressController, result.address);
      fill(_provinceController, result.province);
      fill(_cityController, result.city);
      fill(_districtController, result.district);
    });
  }

  Widget _buildMapPreview(Color accent) {
    final hasPin = _pickedLocation != null;
    return GestureDetector(
      onTap: _openMapPicker,
      child: Container(
        height: 200,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: hasPin ? accent : AppColors.divider,
            width: hasPin ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: FlutterMap(
                key: ValueKey(_pickedLocation),
                options: MapOptions(
                  initialCenter:
                      _pickedLocation ?? const LatLng(1.1301, 104.0529),
                  initialZoom: hasPin ? 16 : 12,
                  interactionOptions:
                      const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.pawku.app',
                  ),
                ],
              ),
            ),
            if (hasPin)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 38),
                  child:
                      Icon(Icons.location_on_rounded, size: 40, color: accent),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.edit_location_alt_rounded,
                        size: 18, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      hasPin ? 'Ubah titik lokasi' : 'Pilih lokasi di peta',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 6,
              top: 6,
              child: IgnorePointer(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  color: Colors.white.withValues(alpha: 0.85),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 8, color: Colors.black54),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2() {
    final t = _type ?? MitraType.shop;
    final accent = t.color;
    final hasPin = _pickedLocation != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('ALAMAT LENGKAP'),
          if (widget.prefillFrom != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'Setiap Mitra punya alamat sendiri — isi alamat usaha ini.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          TextField(
            controller: _addressController,
            maxLines: 2,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(
              'Alamat Lengkap',
              hint: 'Terisi otomatis dari peta, boleh kamu edit',
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle('TITIK LOKASI',
              trailing: hasPin ? 'Sudah dipilih' : null),
          _buildMapPreview(accent),
          if (hasPin)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(Icons.my_location_rounded, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    '${_pickedLocation!.latitude.toStringAsFixed(6)}, '
                    '${_pickedLocation!.longitude.toStringAsFixed(6)}',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          _InfoBox(
            icon: Icons.info_rounded,
            color: AppColors.bathing,
            background: AppColors.bathingSoft,
            text: 'Penting buat fitur "cari terdekat". Tap peta, lalu geser '
                'sampai pin pas di lokasi ${t.businessWord}mu. Alamat dan '
                'wilayah di bawah akan terisi otomatis.',
          ),
          const SizedBox(height: 24),
          _sectionTitle('WILAYAH'),
          TextField(
            controller: _provinceController,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Provinsi'),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cityController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _decoration('Kota'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _districtController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _decoration('Kecamatan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ----- Step 3: jam operasional -----
  void _copyMondayToAll() {
    final m = _hours[0];
    setState(() {
      for (var i = 1; i < 7; i++) {
        _hours[i].isClosed = m.isClosed;
        _hours[i].is24h = m.is24h;
        _hours[i].openTime = m.openTime;
        _hours[i].closeTime = m.closeTime;
      }
    });
  }

  Future<void> _pickTime(_HourInput h, {required bool open}) async {
    final t = await showTimePicker(
      context: context,
      initialTime: (open ? h.openTime : h.closeTime) ??
          (open
              ? const TimeOfDay(hour: 9, minute: 0)
              : const TimeOfDay(hour: 17, minute: 0)),
    );
    if (t == null) return;
    setState(() {
      if (open) {
        h.openTime = t;
      } else {
        h.closeTime = t;
      }
    });
  }

  Widget _buildStep3() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        if (widget.prefillFrom != null && !_prefillApplied) ...[
          _PrefillBanner(
            name: widget.prefillFrom!.name,
            loading: _prefillLoading,
            onTap: _applyPrefill,
          ),
          const SizedBox(height: 12),
        ],
        _InfoBox(
          icon: Icons.schedule_rounded,
          color: AppColors.weightAccent,
          background: AppColors.weightAccentSoft,
          text: 'Jadwal layanan hanya bisa dibuat di dalam jam operasional. '
              'Jam ini bisa kamu ubah kapan saja nanti.',
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _copyMondayToAll,
            icon: const Icon(Icons.copy_all_rounded, size: 18),
            label: const Text('Samakan semua hari dengan Senin'),
          ),
        ),
        ..._hours.map((h) {
          final dayName = OperatingHour(dayOfWeek: h.dayOfWeek).dayName;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: h.isClosed
                            ? AppColors.danger.withValues(alpha: 0.1)
                            : AppColors.weightAccentSoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        dayName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: h.isClosed
                              ? AppColors.danger
                              : AppColors.weightAccent,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text('Libur',
                        style: Theme.of(context).textTheme.bodyMedium),
                    Switch(
                      value: h.isClosed,
                      activeThumbColor: AppColors.danger,
                      onChanged: (v) => setState(() {
                        h.isClosed = v;
                        if (v) h.is24h = false;
                      }),
                    ),
                  ],
                ),
                if (!h.isClosed) ...[
                  Row(
                    children: [
                      Text('Buka 24 Jam',
                          style: Theme.of(context).textTheme.bodyMedium),
                      Switch(
                        value: h.is24h,
                        activeThumbColor: AppColors.primary,
                        onChanged: (v) => setState(() => h.is24h = v),
                      ),
                      const Spacer(),
                    ],
                  ),
                  if (!h.is24h)
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(h, open: true),
                            child: Text(h.openTime == null
                                ? 'Jam Buka'
                                : h.openTime!.format(context)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _pickTime(h, open: false),
                            child: Text(h.closeTime == null
                                ? 'Jam Tutup'
                                : h.closeTime!.format(context)),
                          ),
                        ),
                      ],
                    ),
                ],
              ],
            ),
          );
        }),
      ],
    );
  }
}

/// Kartu akun pemilik: hanya untuk dilihat (konfirmasi akun yang dipakai
/// mendaftar). Datanya otomatis dari profil + email akun yang login.
class _OwnerCard extends StatelessWidget {
  final Map<String, dynamic>? owner;
  final String? email;
  final bool loading;
  const _OwnerCard({
    required this.owner,
    required this.email,
    required this.loading,
  });

  String? _clean(dynamic v) {
    final t = (v as String?)?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  Widget _row(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 78,
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13.5),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final fullName = _clean(owner?['full_name']);
    final username = _clean(owner?['username']);
    final phone = _clean(owner?['phone_number']);
    final avatar = _clean(owner?['avatar_url']);
    final name = fullName ?? username ?? '-';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: loading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 18),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.dotInactive,
                      backgroundImage:
                          avatar != null ? NetworkImage(avatar) : null,
                      child: avatar == null
                          ? const Icon(Icons.person,
                              color: AppColors.primary)
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text('Akun yang sedang login',
                              style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ),
                    ),
                    const Icon(Icons.lock_outline_rounded,
                        size: 18, color: AppColors.textSecondary),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                _row(context, 'Nama', name),
                _row(context, 'Email', email ?? '-'),
                if (username != null && username != name)
                  _row(context, 'Username', username),
                if (phone != null) _row(context, 'No. HP', phone),
                const SizedBox(height: 2),
                Text(
                  'Data ini otomatis dari akunmu dan tidak bisa diubah di sini.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
    );
  }
}

/// Kotak informasi berwarna dengan ikon.
class _InfoBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;
  final String text;
  const _InfoBox({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// Ajakan menyalin alamat & jam dari Mitra sebelumnya.
class _PrefillBanner extends StatelessWidget {
  final String name;
  final bool loading;
  final VoidCallback onTap;
  const _PrefillBanner({
    required this.name,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.auto_fix_high_rounded,
              size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Salin jam operasional dari $name?',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          loading
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : TextButton(onPressed: onTap, child: const Text('Salin')),
        ],
      ),
    );
  }
}

/// Kartu pilihan jenis usaha di langkah 0.
class _TypeCard extends StatelessWidget {
  final MitraType type;
  final bool selected;
  final VoidCallback onTap;
  const _TypeCard({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? type.color : AppColors.divider,
          width: selected ? 2 : 1,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: type.color.withValues(alpha: 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: type.colorSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(type.icon, color: type.color, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(type.label,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(type.tagline,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? type.color : AppColors.dotInactive,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Indikator langkah: bulatan bernomor + garis penghubung.
class _StepDots extends StatelessWidget {
  final int current;
  final List<_StepMeta> steps;
  final Color color;
  const _StepDots({
    required this.current,
    required this.steps,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(steps.length * 2 - 1, (i) {
        if (i.isOdd) {
          final leftDone = (i - 1) ~/ 2 < current;
          return Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: leftDone ? color : AppColors.dotInactive,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          );
        }
        final idx = i ~/ 2;
        final done = idx < current;
        final active = idx == current;
        return Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: done || active ? color : AppColors.dotInactive,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: done
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : Text(
                  '${idx + 1}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: active ? Colors.white : AppColors.textSecondary,
                  ),
                ),
        );
      }),
    );
  }
}

/// Input jam per hari. Default 09:00-17:00 supaya tidak tersimpan kosong.
class _HourInput {
  final int dayOfWeek; // 0 = Senin ... 6 = Minggu
  bool isClosed = false;
  bool is24h = false;
  TimeOfDay? openTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay? closeTime = const TimeOfDay(hour: 17, minute: 0);

  _HourInput({required this.dayOfWeek});
}