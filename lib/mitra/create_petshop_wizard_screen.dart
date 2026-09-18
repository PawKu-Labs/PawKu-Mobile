import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

/// Wizard 3 langkah buat daftar jadi mitra (dijalankan dari dalam
/// akun yang udah ada, bukan pas Register). Sesuai spesifikasi:
/// Step 1 - Data Petshop, Step 2 - Lokasi, Step 3 - Jam Operasional.
class CreatePetshopWizardScreen extends StatefulWidget {
  final VoidCallback onSubmitted;
  const CreatePetshopWizardScreen({super.key, required this.onSubmitted});

  @override
  State<CreatePetshopWizardScreen> createState() =>
      _CreatePetshopWizardScreenState();
}

class _StepMeta {
  final String title;
  final String subtitle;
  final IconData icon;
  const _StepMeta(this.title, this.subtitle, this.icon);
}

const _kSteps = [
  _StepMeta('Data Petshop', 'Ceritain toko kamu ke calon pelanggan',
      Icons.storefront_rounded),
  _StepMeta('Lokasi', 'Biar pemilik kucing gampang nemuin tokomu',
      Icons.location_on_rounded),
  _StepMeta('Jam Operasional', 'Atur kapan tokomu buka & tutup',
      Icons.schedule_rounded),
];

class _CreatePetshopWizardScreenState extends State<CreatePetshopWizardScreen> {
  final _service = MitraService();
  final _pageController = PageController();
  int _step = 0;
  bool _isSubmitting = false;

  // ----- Step 1 -----
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _descController = TextEditingController();
  File? _logoImage;
  final List<File> _galleryImages = [];

  // ----- Step 2 -----
  final _addressController = TextEditingController();
  final _provinceController = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  LatLng? _pickedLocation;

  // ----- Step 3 -----
  final List<_HourInput> _hours = List.generate(
    7,
    (i) => _HourInput(dayOfWeek: i),
  );

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _descController.dispose();
    _addressController.dispose();
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    super.dispose();
  }

  bool _validateStep1() {
    if (_nameController.text.trim().isEmpty) {
      _showError('Nama petshop wajib diisi');
      return false;
    }
    if (_phoneController.text.trim().isEmpty) {
      _showError('Nomor telepon/WhatsApp wajib diisi');
      return false;
    }
    if (_galleryImages.isEmpty) {
      _showError('Minimal 1 foto toko wajib diupload');
      return false;
    }
    return true;
  }

  bool _validateStep2() {
    if (_addressController.text.trim().isEmpty) {
      _showError('Alamat lengkap wajib diisi');
      return false;
    }
    if (_pickedLocation == null) {
      _showError('Pilih titik lokasi di peta dulu');
      return false;
    }
    return true;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  void _nextStep() {
    if (_step == 0 && !_validateStep1()) return;
    if (_step == 1 && !_validateStep2()) return;
    if (_step < 2) {
      setState(() => _step++);
      _pageController.animateToPage(_step,
          duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
    } else {
      _submit();
    }
  }

  void _prevStep() {
    if (_step == 0) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _step--);
    _pageController.animateToPage(_step,
        duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
  }

  Future<void> _pickLogo() async {
    final picked = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (picked != null) setState(() => _logoImage = File(picked.path));
  }

  Future<void> _pickGalleryImages() async {
    if (_galleryImages.length >= 3) {
      _showError('Maksimal 3 foto toko');
      return;
    }
    final picked = await ImagePicker()
        .pickMultiImage(imageQuality: 70);
    setState(() {
      for (final p in picked) {
        if (_galleryImages.length < 3) {
          _galleryImages.add(File(p.path));
        }
      }
    });
  }

  Future<void> _submit() async {
    setState(() => _isSubmitting = true);
    try {
      String? logoUrl;
      if (_logoImage != null) {
        logoUrl = await _service.uploadPetshopPhoto(
          _logoImage!.path,
          'logo_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
      }

      final galleryUrls = <String>[];
      for (int i = 0; i < _galleryImages.length; i++) {
        final url = await _service.uploadPetshopPhoto(
          _galleryImages[i].path,
          'gallery_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
        );
        galleryUrls.add(url);
      }

      final fullAddress = [
        _addressController.text.trim(),
        _districtController.text.trim(),
        _cityController.text.trim(),
        _provinceController.text.trim(),
      ].where((s) => s.isNotEmpty).join(', ');

      final hourModels = _hours
          .map((h) => OperatingHour(
                dayOfWeek: h.dayOfWeek,
                isClosed: h.isClosed,
                is24h: h.is24h,
                openTime: h.openTime != null
                    ? '${h.openTime!.hour.toString().padLeft(2, '0')}:${h.openTime!.minute.toString().padLeft(2, '0')}:00'
                    : null,
                closeTime: h.closeTime != null
                    ? '${h.closeTime!.hour.toString().padLeft(2, '0')}:${h.closeTime!.minute.toString().padLeft(2, '0')}:00'
                    : null,
              ))
          .toList();

      await _service.createPetshopFull(
        name: _nameController.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        description: _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        logoUrl: logoUrl,
        galleryPhotoUrls: galleryUrls,
        address: fullAddress,
        latitude: _pickedLocation!.latitude,
        longitude: _pickedLocation!.longitude,
        hours: hourModels,
      );

      widget.onSubmitted();
    } catch (e) {
      if (mounted) _showError('Gagal mengirim: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = _kSteps[_step];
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
            child: _StepDots(current: _step, steps: _kSteps),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.petshopSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(meta.icon, color: AppColors.petshop, size: 19),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meta.title,
                          style: Theme.of(context).textTheme.titleMedium),
                      Text(meta.subtitle,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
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
                _buildStep1(),
                _buildStep2(),
                _buildStep3(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.petshop),
                onPressed: _isSubmitting ? null : _nextStep,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_step < 2 ? 'Lanjut' : 'Kirim untuk Ditinjau'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      );

  Widget _buildStep1() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            decoration: InputDecoration(
              labelText: 'Nama Petshop',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Nomor Telepon/WhatsApp Bisnis',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Deskripsi Singkat Toko',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          _sectionLabel('LOGO (OPSIONAL)'),
          GestureDetector(
            onTap: _pickLogo,
            child: Container(
              height: 92,
              width: 92,
              decoration: BoxDecoration(
                color: AppColors.petshopSoft,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.petshop.withValues(alpha: 0.3)),
                image: _logoImage != null
                    ? DecorationImage(
                        image: FileImage(_logoImage!), fit: BoxFit.cover)
                    : null,
              ),
              child: _logoImage == null
                  ? const Icon(Icons.add_photo_alternate_rounded,
                      color: AppColors.petshop, size: 26)
                  : null,
            ),
          ),
          _sectionLabel('FOTO TOKO (MINIMAL 1, IDEAL 2-3)'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ..._galleryImages.asMap().entries.map((entry) {
                return Stack(
                  children: [
                    Container(
                      height: 92,
                      width: 92,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        image: DecorationImage(
                          image: FileImage(entry.value),
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: GestureDetector(
                        onTap: () => setState(
                            () => _galleryImages.removeAt(entry.key)),
                        child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close,
                              size: 14, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                );
              }),
              if (_galleryImages.length < 3)
                GestureDetector(
                  onTap: _pickGalleryImages,
                  child: Container(
                    height: 92,
                    width: 92,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: const Icon(Icons.add_a_photo_rounded,
                        color: AppColors.primary),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _addressController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Alamat Lengkap',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _provinceController,
            decoration: InputDecoration(
              labelText: 'Provinsi',
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _cityController,
                  decoration: InputDecoration(
                    labelText: 'Kota',
                    filled: true,
                    fillColor: AppColors.surface,
                    border:
                        OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _districtController,
                  decoration: InputDecoration(
                    labelText: 'Kecamatan',
                    filled: true,
                    fillColor: AppColors.surface,
                    border:
                        OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
          _sectionLabel('TITIK KOORDINAT'),
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: AppColors.bathingSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_rounded, size: 18, color: AppColors.bathing),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Penting buat fitur "cari petshop terdekat" — tap di peta buat naro pin persis di lokasi tokomu',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: LocationMapPicker(
              initialLat: _pickedLocation?.latitude,
              initialLng: _pickedLocation?.longitude,
              onLocationSelected: (latLng) =>
                  setState(() => _pickedLocation = latLng),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: _hours.map((h) {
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
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
                  Text('Libur', style: Theme.of(context).textTheme.bodyMedium),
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
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: context,
                              initialTime:
                                  h.openTime ?? const TimeOfDay(hour: 9, minute: 0),
                            );
                            if (t != null) setState(() => h.openTime = t);
                          },
                          child: Text(h.openTime == null
                              ? 'Jam Buka'
                              : h.openTime!.format(context)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final t = await showTimePicker(
                              context: context,
                              initialTime: h.closeTime ??
                                  const TimeOfDay(hour: 17, minute: 0),
                            );
                            if (t != null) setState(() => h.closeTime = t);
                          },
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
      }).toList(),
    );
  }
}

/// Indikator langkah: bulatan bernomor + garis penghubung, warna
/// menyala kalau sudah dilewati/aktif — ganti progress bar polos.
class _StepDots extends StatelessWidget {
  final int current;
  final List<_StepMeta> steps;
  const _StepDots({required this.current, required this.steps});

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
                color: leftDone ? AppColors.petshop : AppColors.dotInactive,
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
            color: done || active ? AppColors.petshop : AppColors.dotInactive,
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

class _HourInput {
  final int dayOfWeek;
  bool isClosed;
  bool is24h;
  TimeOfDay? openTime;
  TimeOfDay? closeTime;

  _HourInput({
    required this.dayOfWeek,
    this.isClosed = false,
    this.is24h = false,
    this.openTime,
    this.closeTime,
  });
}