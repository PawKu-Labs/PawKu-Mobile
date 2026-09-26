import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// Preset nama layanan yang paling umum dipakai petshop -- mitra
/// tinggal pilih, atau pilih "Lainnya" buat isi nama sendiri.
const _kPresetServices = [
  'Vaksin',
  'Grooming',
  'Mandi',
  'Potong Kuku',
  'Konsultasi',
  'Penitipan',
  'Vitamin / Suplemen',
];
const _kManualValue = '__manual__';

/// Halaman penuh buat nambah layanan baru (bukan popup/bottom sheet).
/// Nama layanan pakai dropdown + opsi isi manual, dan durasi diisi
/// lewat time picker (dial) -- bukan ngetik angka menit manual.
class AddServiceScreen extends StatefulWidget {
  final String petshopId;
  const AddServiceScreen({super.key, required this.petshopId});

  @override
  State<AddServiceScreen> createState() => _AddServiceScreenState();
}

class _AddServiceScreenState extends State<AddServiceScreen> {
  final _service = MitraService();
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _manualNameController = TextEditingController();

  String? _selectedPreset;
  int? _durationMinutes;
  bool _isSaving = false;

  @override
  void dispose() {
    _priceController.dispose();
    _manualNameController.dispose();
    super.dispose();
  }

  String _durationLabel() {
    if (_durationMinutes == null) return 'Pilih durasi (opsional)';
    final h = _durationMinutes! ~/ 60;
    final m = _durationMinutes! % 60;
    if (h > 0 && m > 0) return '$h jam $m menit';
    if (h > 0) return '$h jam';
    return '$m menit';
  }

  Future<void> _pickDuration() async {
    final total = _durationMinutes ?? 30;
    final picked = await showTimePicker(
      context: context,
      helpText: 'PILIH DURASI LAYANAN',
      initialTime: TimeOfDay(hour: total ~/ 60, minute: total % 60),
    );
    if (picked != null) {
      setState(() => _durationMinutes = picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _selectedPreset == _kManualValue
        ? _manualNameController.text.trim()
        : _selectedPreset;
    if (name == null || name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih atau isi nama layanan dulu')),
      );
      return;
    }
    final price = double.tryParse(_priceController.text.trim());
    if (price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Harga wajib diisi dengan angka')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _service.addService(
        petshopId: widget.petshopId,
        name: name,
        price: price,
        durationMinutes: _durationMinutes,
      );
      if (mounted) Navigator.of(context).pop(true);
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
    final isManual = _selectedPreset == _kManualValue;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Tambah Layanan')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: AppColors.petshopSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.add_business_rounded,
                          color: AppColors.petshop),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Layanan baru buat tokomu',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPreset,
                  decoration: const InputDecoration(
                    labelText: 'Nama Layanan',
                    prefixIcon: Icon(Icons.label_outline_rounded),
                  ),
                  hint: const Text('Pilih jenis layanan'),
                  items: [
                    ..._kPresetServices.map(
                      (s) => DropdownMenuItem(value: s, child: Text(s)),
                    ),
                    const DropdownMenuItem(
                      value: _kManualValue,
                      child: Text('Lainnya (isi manual)'),
                    ),
                  ],
                  validator: (v) =>
                      v == null ? 'Pilih salah satu layanan' : null,
                  onChanged: (v) => setState(() => _selectedPreset = v),
                ),
                if (isManual) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _manualNameController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Nama Layanan (manual)',
                      hintText: 'Misal: Cukur Bulu Musiman',
                      prefixIcon: Icon(Icons.edit_outlined),
                    ),
                    validator: (v) => (isManual && (v == null || v.trim().isEmpty))
                        ? 'Nama wajib diisi'
                        : null,
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga (Rp)',
                    prefixIcon: Icon(Icons.payments_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Harga wajib diisi'
                      : null,
                ),
                const SizedBox(height: 14),
                Text('Durasi Layanan (opsional)',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontSize: 13)),
                const SizedBox(height: 8),
                InkWell(
                  onTap: _pickDuration,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.dotInactive),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined,
                            color: AppColors.booking),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _durationLabel(),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _durationMinutes == null
                                  ? AppColors.textSecondary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                        if (_durationMinutes != null)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () =>
                                setState(() => _durationMinutes = null),
                          )
                        else
                          const Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Simpan Layanan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}