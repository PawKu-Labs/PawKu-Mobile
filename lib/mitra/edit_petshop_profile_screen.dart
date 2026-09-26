import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// Edit info dasar toko (nama, telepon/WA, deskripsi, alamat).
/// Untuk ubah titik lokasi peta, arahkan ke Admin lewat deskripsi
/// dulu -- map picker penuh nyusul kalau dibutuhkan.
class EditPetshopProfileScreen extends StatefulWidget {
  final Petshop petshop;
  const EditPetshopProfileScreen({super.key, required this.petshop});

  @override
  State<EditPetshopProfileScreen> createState() =>
      _EditPetshopProfileScreenState();
}

class _EditPetshopProfileScreenState extends State<EditPetshopProfileScreen> {
  final _service = MitraService();
  final _formKey = GlobalKey<FormState>();
  late final _nameController =
      TextEditingController(text: widget.petshop.name);
  late final _phoneController =
      TextEditingController(text: widget.petshop.phoneNumber ?? '');
  late final _descController =
      TextEditingController(text: widget.petshop.description ?? '');
  late final _addressController =
      TextEditingController(text: widget.petshop.address ?? '');
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _descController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await _service.updatePetshop(widget.petshop.id, {
        'name': _nameController.text.trim(),
        'phone_number': _phoneController.text.trim(),
        'description': _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        'address': _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profil disimpan')));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Edit Profil Toko')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Petshop',
                    prefixIcon: Icon(Icons.storefront_rounded),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Nama wajib diisi'
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Nomor Telepon / WhatsApp',
                    prefixIcon: Icon(Icons.phone_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _addressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat',
                    prefixIcon: Icon(Icons.location_on_rounded),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _descController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi singkat (opsional)',
                    prefixIcon: Icon(Icons.notes_rounded),
                    hintText: 'Layanan unggulan, keunikan tokomu, dll',
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Simpan Perubahan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}