import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';

class CatFormScreen extends StatefulWidget {
  final Cat? existingCat;
  const CatFormScreen({super.key, this.existingCat});

  @override
  State<CatFormScreen> createState() => _CatFormScreenState();
}

class _CatFormScreenState extends State<CatFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _catService = CatService();
  late final TextEditingController _nameController;
  late final TextEditingController _breedController;
  DateTime? _birthDate;
  String _gender = 'jantan';
  bool _isNeutered = false;
  File? _pickedImage;
  String? _existingPhotoUrl;
  bool _isSaving = false;

  bool get _isEditing => widget.existingCat != null;

  @override
  void initState() {
    super.initState();
    final cat = widget.existingCat;
    _nameController = TextEditingController(text: cat?.name ?? '');
    _breedController = TextEditingController(text: cat?.breed ?? '');
    _birthDate = cat?.birthDate;
    _gender = cat?.gender ?? 'jantan';
    _isNeutered = cat?.isNeutered ?? false;
    _existingPhotoUrl = cat?.photoUrl;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _breedController.dispose();
    super.dispose();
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _handleSave() async {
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
        breed: _breedController.text.trim().isEmpty
            ? null
            : _breedController.text.trim(),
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
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Kucing' : 'Tambah Kucing'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _isSaving ? null : _handleDelete,
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: _pickImage,
                    child: CircleAvatar(
                      radius: 56,
                      backgroundColor: AppColors.dotInactive,
                      backgroundImage: _pickedImage != null
                          ? FileImage(_pickedImage!) as ImageProvider
                          : (_existingPhotoUrl != null
                              ? NetworkImage(_existingPhotoUrl!)
                              : null),
                      child: (_pickedImage == null && _existingPhotoUrl == null)
                          ? const Icon(
                              Icons.add_a_photo,
                              color: AppColors.primary,
                              size: 28,
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text(
                    'Ketuk foto buat ganti',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kucing',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _breedController,
                  decoration: const InputDecoration(
                    labelText: 'Ras (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _pickBirthDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Tanggal Lahir',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(
                      _birthDate == null
                          ? 'Pilih tanggal'
                          : '${_birthDate!.day}/${_birthDate!.month}/${_birthDate!.year}',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Jantan'),
                        value: 'jantan',
                        groupValue: _gender,
                        onChanged: (v) => setState(() => _gender = v!),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<String>(
                        title: const Text('Betina'),
                        value: 'betina',
                        groupValue: _gender,
                        onChanged: (v) => setState(() => _gender = v!),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  title: const Text('Sudah Steril'),
                  value: _isNeutered,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _isNeutered = v),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isSaving ? null : _handleSave,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Tambah Kucing'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}