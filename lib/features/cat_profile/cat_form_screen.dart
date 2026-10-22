import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_limit_sheet.dart';
import 'package:pawku/features/premium/owner_premium_upgrade_screen.dart';

class CatFormScreen extends StatefulWidget {
  final Cat? existingCat;
  const CatFormScreen({super.key, this.existingCat});

  @override
  State<CatFormScreen> createState() => _CatFormScreenState();
}

const _kMonths = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Penanda khusus yang dikembalikan bottom sheet ras (bukan nama ras asli).
const _kOther = '__other__';
const _kClear = '__clear__';

String _formatDate(DateTime d) => '${d.day} ${_kMonths[d.month - 1]} ${d.year}';

String _ageText(DateTime b) {
  final now = DateTime.now();
  var m = (now.year - b.year) * 12 + now.month - b.month;
  if (now.day < b.day) m--;
  if (m < 1) return 'Baru lahir';
  if (m < 12) return '$m bulan';
  final y = m ~/ 12;
  final r = m % 12;
  return r == 0 ? '$y tahun' : '$y tahun $r bulan';
}

class _CatFormScreenState extends State<CatFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _catService = CatService();
  late final TextEditingController _nameController;
  final _customBreedController = TextEditingController();
  DateTime? _birthDate;
  String _gender = 'jantan';
  bool _isNeutered = false;
  File? _pickedImage;
  String? _existingPhotoUrl;
  bool _isSaving = false;

  // ----- Ras: dropdown dari tabel breed_weight_standards + input manual -----
  List<String> _breeds = [];
  bool _breedsLoading = true;
  String? _breedValue; // ras terpilih dari daftar
  bool _isOtherBreed = false; // true = user mengetik sendiri

  bool get _isEditing => widget.existingCat != null;

  @override
  void initState() {
    super.initState();
    final cat = widget.existingCat;
    _nameController = TextEditingController(text: cat?.name ?? '');
    _breedValue = cat?.breed;
    _birthDate = cat?.birthDate;
    _gender = cat?.gender ?? 'jantan';
    _isNeutered = cat?.isNeutered ?? false;
    _existingPhotoUrl = cat?.photoUrl;
    _loadBreeds();
    if (!_isEditing) _checkQuota();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _customBreedController.dispose();
    super.dispose();
  }

  /// Kalau akun free sudah penuh, jangan biarkan user mengisi form sia-sia:
  /// tampilkan popup lalu tutup form.
  Future<void> _checkQuota() async {
    final q = await _catService.getQuota();
    if (!mounted || q == null || q.canAdd) return;
    final upgrade = await showCatLimitSheet(context, limit: q.limit ?? 2);
    if (!mounted) return;
    if (upgrade) {
      final changed = await showOwnerPremiumOffer(context);
      if (!mounted) return;
      // Premium baru aktif (mis. coba gratis): tetap di form dan lanjut isi.
      if (changed == true) return;
    }
    Navigator.of(context).pop(false);
  }

  Future<void> _loadBreeds() async {
    try {
      final res = await supabase
          .from('breed_weight_standards')
          .select('breed')
          .order('breed');
      final list = (res as List)
          .map((e) => (e['breed'] as String?)?.trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList();
      if (!mounted) return;
      setState(() {
        _breeds = list;
        _resolveExistingBreed();
        _breedsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resolveExistingBreed();
        _breedsLoading = false;
      });
    }
  }

  /// Kalau ras lama tidak ada di daftar, anggap sebagai input manual.
  void _resolveExistingBreed() {
    final current = _breedValue?.trim();
    if (current == null || current.isEmpty) {
      _breedValue = null;
      return;
    }
    final match = _breeds.where((b) => b.toLowerCase() == current.toLowerCase());
    if (match.isNotEmpty) {
      _breedValue = match.first;
      _isOtherBreed = false;
    } else if (_breeds.isNotEmpty) {
      _isOtherBreed = true;
      _customBreedController.text = current;
      _breedValue = null;
    }
  }

  String? get _breedToSave {
    if (_isOtherBreed) {
      final t = _customBreedController.text.trim();
      return t.isEmpty ? null : t;
    }
    return _breedValue;
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked != null) {
      setState(() => _pickedImage = File(picked.path));
    }
  }

  Future<void> _pickBirthDate() async {
    FocusScope.of(context).unfocus();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _openBreedPicker() async {
    FocusScope.of(context).unfocus();
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BreedSheet(
        breeds: _breeds,
        selected: _isOtherBreed ? _kOther : _breedValue,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      if (result == _kOther) {
        _isOtherBreed = true;
      } else if (result == _kClear) {
        _isOtherBreed = false;
        _breedValue = null;
        _customBreedController.clear();
      } else {
        _isOtherBreed = false;
        _breedValue = result;
      }
    });
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      String? photoUrl = _existingPhotoUrl;
      if (_pickedImage != null) {
        final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
        photoUrl = await _catService.uploadPhoto(_pickedImage!.path, fileName);
      }

      final cat = Cat(
        name: _nameController.text.trim(),
        breed: _breedToSave,
        birthDate: _birthDate,
        gender: _gender,
        isNeutered: _isNeutered,
        photoUrl: photoUrl,
      );

      if (_isEditing) {
        await _catService.updateCat(widget.existingCat!.id!, cat);
      } else {
        await _catService.addCat(cat);
      }

      if (mounted) Navigator.of(context).pop(true);
    } on CatLimitReachedException catch (e) {
      if (mounted) {
        final upgrade = await showCatLimitSheet(context, limit: e.limit);
        if (upgrade && mounted) await showOwnerPremiumOffer(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handleDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Kucing'),
        content: Text(
          'Yakin mau hapus profil ${widget.existingCat!.name}? '
          'Data terkait (riwayat berat, vaksin, dll) juga ikut terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus',
                style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isSaving = true);
    try {
      await _catService.deleteCat(widget.existingCat!.id!);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  InputDecoration _decoration(String label, {String? hint, IconData? icon}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        filled: true,
        fillColor: AppColors.background,
        prefixIcon: icon == null
            ? null
            : Icon(icon, size: 20, color: AppColors.textSecondary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
      );

  /// Kartu section: ikon berwarna + judul ceria + isi.
  Widget _card({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(subtitle,
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  Widget _buildHeader() {
    ImageProvider? image;
    if (_pickedImage != null) {
      image = FileImage(_pickedImage!);
    } else if (_existingPhotoUrl != null) {
      image = NetworkImage(_existingPhotoUrl!);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: Stack(
        children: [
          // Hiasan jejak kaki
          Positioned(
            left: 4,
            top: 20,
            child: Transform.rotate(
              angle: -0.4,
              child: Icon(Icons.pets_rounded,
                  size: 38, color: Colors.white.withValues(alpha: 0.2)),
            ),
          ),
          Positioned(
            right: 8,
            top: 4,
            child: Transform.rotate(
              angle: 0.5,
              child: Icon(Icons.pets_rounded,
                  size: 52, color: Colors.white.withValues(alpha: 0.18)),
            ),
          ),
          Positioned(
            right: 40,
            bottom: 24,
            child: Transform.rotate(
              angle: -0.2,
              child: Icon(Icons.favorite_rounded,
                  size: 24, color: Colors.white.withValues(alpha: 0.3)),
            ),
          ),
          Positioned(
            left: 36,
            bottom: 10,
            child: Icon(Icons.star_rounded,
                size: 22, color: Colors.white.withValues(alpha: 0.3)),
          ),
          Center(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _isSaving ? null : _pickImage,
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.brown.withValues(alpha: 0.2),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 58,
                          backgroundColor: AppColors.primarySoft,
                          backgroundImage: image,
                          child: image == null
                              ? const Icon(Icons.pets_rounded,
                                  color: AppColors.primary, size: 44)
                              : null,
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.brown.withValues(alpha: 0.22),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.camera_alt_rounded,
                              size: 18, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  image == null
                      ? 'Pasang foto si manis yuk!'
                      : 'Ketuk foto buat ganti',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreedField() {
    final String display;
    if (_isOtherBreed) {
      display = 'Lainnya (ketik sendiri)';
    } else {
      display = _breedValue ?? '';
    }
    final hasValue = display.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isSaving ? null : _openBreedPicker,
          child: InputDecorator(
            decoration: _decoration('Ras (opsional)',
                    icon: Icons.category_rounded)
                .copyWith(
              suffixIcon: _breedsLoading
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: AppColors.primary),
                      ),
                    )
                  : const Icon(Icons.keyboard_arrow_down_rounded,
                      color: AppColors.textSecondary),
            ),
            child: Text(
              hasValue ? display : 'Pilih ras kucing',
              style: TextStyle(
                fontSize: 16,
                color: hasValue
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ),
        if (_isOtherBreed) ...[
          const SizedBox(height: 12),
          TextFormField(
            controller: _customBreedController,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(
              'Tulis ras kucingmu',
              hint: 'Contoh: Peterbald, Campuran',
              icon: Icons.edit_rounded,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildBirthDateField() {
    final hasDate = _birthDate != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isSaving ? null : _pickBirthDate,
          child: InputDecorator(
            decoration: _decoration('Tanggal Lahir', icon: Icons.cake_rounded)
                .copyWith(
              suffixIcon: const Icon(Icons.calendar_month_rounded,
                  size: 20, color: AppColors.textSecondary),
            ),
            child: Text(
              hasDate ? _formatDate(_birthDate!) : 'Pilih tanggal',
              style: TextStyle(
                fontSize: 16,
                color:
                    hasDate ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ),
        if (hasDate) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.celebration_rounded,
                      size: 16, color: AppColors.warning),
                  const SizedBox(width: 6),
                  Text(
                    'Umurnya ${_ageText(_birthDate!)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNeuteredTile() {
    const color = AppColors.success;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      decoration: BoxDecoration(
        color: _isNeutered ? AppColors.successSoft : AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _isNeutered ? color : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.verified_rounded,
            size: 24,
            color: _isNeutered ? color : AppColors.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sudah Steril',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isNeutered
                      ? 'Siap jadi kucing sehat dan bahagia!'
                      : 'Geser kalau sudah disteril',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Switch(
            value: _isNeutered,
            activeThumbColor: color,
            onChanged: _isSaving ? null : (v) => setState(() => _isNeutered = v),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.08),
            blurRadius: 18,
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
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              onPressed: _isSaving ? null : _handleSave,
              child: _isSaving
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.pets_rounded, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          _isEditing ? 'Simpan Perubahan' : 'Tambah Kucing',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Kucing' : 'Tambah Kucing'),
        actions: [
          if (_isEditing)
            IconButton(
              tooltip: 'Hapus kucing',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _isSaving ? null : _handleDelete,
            ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(),
      body: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildHeader(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
                child: Column(
                  children: [
                    _card(
                      title: 'Kenalan dulu yuk!',
                      subtitle: 'Siapa nama dan rasnya?',
                      icon: Icons.emoji_emotions_rounded,
                      color: AppColors.primary,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: _decoration(
                              'Nama Kucing',
                              hint: 'Contoh: Mochi',
                              icon: Icons.pets_rounded,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nama wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          _buildBreedField(),
                        ],
                      ),
                    ),
                    _card(
                      title: 'Hari spesial',
                      subtitle: 'Kapan si manis lahir?',
                      icon: Icons.cake_rounded,
                      color: AppColors.warning,
                      child: _buildBirthDateField(),
                    ),
                    _card(
                      title: 'Dia cowok atau cewek?',
                      subtitle: 'Pilih jenis kelaminnya',
                      icon: Icons.wc_rounded,
                      color: AppColors.info,
                      child: Row(
                        children: [
                          Expanded(
                            child: _GenderCard(
                              label: 'Jantan',
                              icon: Icons.male_rounded,
                              color: AppColors.info,
                              softColor: AppColors.infoSoft,
                              selected: _gender == 'jantan',
                              onTap: _isSaving
                                  ? null
                                  : () => setState(() => _gender = 'jantan'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _GenderCard(
                              label: 'Betina',
                              icon: Icons.female_rounded,
                              color: AppColors.primary,
                              softColor: AppColors.primarySoft,
                              selected: _gender == 'betina',
                              onTap: _isSaving
                                  ? null
                                  : () => setState(() => _gender = 'betina'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    _card(
                      title: 'Kesehatan',
                      subtitle: 'Status sterilisasi',
                      icon: Icons.favorite_rounded,
                      color: AppColors.success,
                      child: _buildNeuteredTile(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu pilihan jenis kelamin.
class _GenderCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final Color softColor;
  final bool selected;
  final VoidCallback? onTap;

  const _GenderCard({
    required this.label,
    required this.icon,
    required this.color,
    required this.softColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? softColor : AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? color : Colors.transparent,
          width: 2,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: selected ? color : Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 28,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: selected ? color : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet pemilih ras: pencarian + daftar dari database + opsi
/// "Lainnya" yang selalu terlihat di bawah.
class _BreedSheet extends StatefulWidget {
  final List<String> breeds;
  final String? selected; // nama ras, _kOther, atau null

  const _BreedSheet({required this.breeds, required this.selected});

  @override
  State<_BreedSheet> createState() => _BreedSheetState();
}

class _BreedSheetState extends State<_BreedSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final filtered = widget.breeds
        .where((b) => b.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        height: media.size.height * 0.75,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.dotInactive,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Pilih Ras Kucing',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (widget.selected != null && widget.selected != _kOther)
                    TextButton(
                      onPressed: () => Navigator.pop(context, _kClear),
                      child: const Text('Kosongkan'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Cari ras...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        const BorderSide(color: AppColors.primary, width: 2),
                  ),
                ),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          widget.breeds.isEmpty
                              ? 'Daftar ras belum bisa dimuat.\nKamu bisa ketik sendiri di bawah.'
                              : 'Ras tidak ditemukan.\nCoba "Lainnya" di bawah.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: filtered.length,
                      itemBuilder: (context, i) {
                        final b = filtered[i];
                        final isSel = widget.selected == b;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          tileColor: isSel ? AppColors.primarySoft : null,
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.pets_rounded,
                                size: 18, color: AppColors.primary),
                          ),
                          title: Text(
                            b,
                            style: TextStyle(
                              fontWeight:
                                  isSel ? FontWeight.w800 : FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          trailing: isSel
                              ? const Icon(Icons.check_circle_rounded,
                                  color: AppColors.primary)
                              : null,
                          onTap: () => Navigator.pop(context, b),
                        );
                      },
                    ),
            ),
            // Opsi manual: selalu terlihat di bawah
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.brown.withValues(alpha: 0.07),
                    blurRadius: 10,
                    offset: const Offset(0, -3),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  tileColor: widget.selected == _kOther
                      ? AppColors.primarySoft
                      : AppColors.background,
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.edit_rounded,
                        size: 18, color: Colors.white),
                  ),
                  title: const Text('Lainnya (ketik sendiri)',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary)),
                  subtitle: const Text('Ras tidak ada di daftar'),
                  onTap: () => Navigator.pop(context, _kOther),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}