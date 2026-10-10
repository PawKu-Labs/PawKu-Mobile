import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

const _kManualValue = '__manual__';

/// Halaman penuh untuk menambah ATAU mengedit layanan Mitra.
///
/// Kalau [existing] diisi, layar ini mengedit layanan tersebut. Untuk hotel
/// ada bagian tambahan: jumlah kamar, kucing per kamar, kelas kamar
/// (opsional), fasilitas, dan jam check-in / check-out.
class AddServiceScreen extends StatefulWidget {
  final String petshopId;

  /// Jenis Mitra (mitras.mitra_type); menentukan preset nama layanan,
  /// warna, dan apakah ini form hotel.
  final String mitraType;

  /// Layanan yang diedit. Null = buat layanan baru.
  final PetshopService? existing;

  const AddServiceScreen({
    super.key,
    required this.petshopId,
    this.mitraType = 'PAW_SHOP',
    this.existing,
  });

  @override
  State<AddServiceScreen> createState() => _AddServiceScreenState();
}

class _AddServiceScreenState extends State<AddServiceScreen> {
  final _service = MitraService();
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _classManualController = TextEditingController();
  final _facilityController = TextEditingController();

  MitraTypeInfo get _info => mitraTypeInfo(widget.mitraType);
  bool get _isHotel => widget.mitraType == 'PAW_HOTEL';
  bool get _isEdit => widget.existing != null;

  String? _selectedPreset;
  int? _durationMinutes;

  // ---- khusus hotel ----
  int _rooms = 1;
  int _perRoom = 1;
  String? _roomClass; // salah satu kRoomClassPresets, atau _kManualValue
  final Set<String> _facilities = {};
  TimeOfDay _checkIn = const TimeOfDay(hour: 14, minute: 0);
  TimeOfDay _checkOut = const TimeOfDay(hour: 12, minute: 0);

  bool _isSaving = false;

  static const _maxFacilities = 20;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e == null) return;

    if (_info.presets.contains(e.name)) {
      _selectedPreset = e.name;
    } else {
      _selectedPreset = _kManualValue;
      _manualNameController.text = e.name;
    }
    _priceController.text = e.price.round().toString();
    _durationMinutes = e.durationMinutes;

    if (_isHotel) {
      _rooms = e.capacity ?? 1;
      _perRoom = e.catsPerRoom ?? 1;
      final rc = e.roomClass;
      if (rc != null && rc.isNotEmpty) {
        if (kRoomClassPresets.contains(rc)) {
          _roomClass = rc;
        } else {
          _roomClass = _kManualValue;
          _classManualController.text = rc;
        }
      }
      _facilities.addAll(e.facilities);
      _checkIn = _parseTime(e.checkinTime, _checkIn);
      _checkOut = _parseTime(e.checkoutTime, _checkOut);
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _manualNameController.dispose();
    _classManualController.dispose();
    _facilityController.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Helper
  // ------------------------------------------------------------------
  static TimeOfDay _parseTime(String? t, TimeOfDay fallback) {
    if (t == null) return fallback;
    final p = t.split(':');
    if (p.length < 2) return fallback;
    final h = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (h == null || m == null) return fallback;
    return TimeOfDay(hour: h, minute: m);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _timeDb(TimeOfDay t) => '${_two(t.hour)}:${_two(t.minute)}:00';
  static String _timeLabel(TimeOfDay t) => '${_two(t.hour)}.${_two(t.minute)}';

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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

  Future<void> _pickClock({required bool checkIn}) async {
    final picked = await showTimePicker(
      context: context,
      helpText: checkIn ? 'JAM CHECK-IN' : 'JAM CHECK-OUT',
      initialTime: checkIn ? _checkIn : _checkOut,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (checkIn) {
        _checkIn = picked;
      } else {
        _checkOut = picked;
      }
    });
  }

  void _addCustomFacility() {
    final text = _facilityController.text.trim();
    if (text.isEmpty) return;
    if (text.length > 30) {
      _snack('Nama fasilitas maksimal 30 huruf');
      return;
    }
    if (_facilities.length >= _maxFacilities) {
      _snack('Maksimal $_maxFacilities fasilitas');
      return;
    }
    final exists = _facilities.any((f) => f.toLowerCase() == text.toLowerCase());
    if (exists) {
      _facilityController.clear();
      return;
    }
    setState(() {
      _facilities.add(text);
      _facilityController.clear();
    });
  }

  // ------------------------------------------------------------------
  // Simpan
  // ------------------------------------------------------------------
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _selectedPreset == _kManualValue
        ? _manualNameController.text.trim()
        : _selectedPreset;
    if (name == null || name.isEmpty) {
      _snack('Pilih atau isi nama layanan dulu');
      return;
    }

    // Hanya angka, jadi "80.000" tidak bisa lagi terbaca sebagai 80.
    final price = int.tryParse(_priceController.text.trim());
    if (price == null || price <= 0) {
      _snack('Harga harus berupa angka lebih dari 0');
      return;
    }

    String? roomClass;
    if (_isHotel && _roomClass != null) {
      roomClass = _roomClass == _kManualValue
          ? _classManualController.text.trim()
          : _roomClass;
      if (roomClass != null && roomClass.isEmpty) roomClass = null;
    }

    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        await _service.updateService(
          id: widget.existing!.id,
          name: name,
          price: price.toDouble(),
          durationMinutes: _isHotel ? null : _durationMinutes,
          isHotel: _isHotel,
          capacity: _isHotel ? _rooms : null,
          catsPerRoom: _isHotel ? _perRoom : null,
          roomClass: roomClass,
          facilities: _isHotel ? _facilities.toList() : null,
          checkinTime: _isHotel ? _timeDb(_checkIn) : null,
          checkoutTime: _isHotel ? _timeDb(_checkOut) : null,
        );
      } else {
        await _service.addService(
          petshopId: widget.petshopId,
          name: name,
          price: price.toDouble(),
          durationMinutes: _isHotel ? null : _durationMinutes,
          capacity: _isHotel ? _rooms : null,
          catsPerRoom: _isHotel ? _perRoom : null,
          roomClass: roomClass,
          facilities: _isHotel ? _facilities.toList() : const [],
          checkinTime: _isHotel ? _timeDb(_checkIn) : null,
          checkoutTime: _isHotel ? _timeDb(_checkOut) : null,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ------------------------------------------------------------------
  // UI
  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final isManual = _selectedPreset == _kManualValue;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(_isEdit ? 'Edit Layanan' : 'Tambah Layanan')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---- Header ----
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _info.soft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(_info.icon, color: _info.color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isEdit
                            ? 'Edit layanan ${_info.label} kamu'
                            : _info.newServiceTitle,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // ---- Nama / tipe layanan ----
                if (_isHotel) _SectionTitle(text: 'Info kamar', color: _info.color),
                if (_isHotel) const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _selectedPreset,
                  decoration: InputDecoration(
                    labelText: _isHotel ? 'Tipe kamar' : 'Nama Layanan',
                    prefixIcon: Icon(_isHotel
                        ? Icons.bed_outlined
                        : Icons.label_outline_rounded),
                  ),
                  hint: Text(
                      _isHotel ? 'Pilih tipe kamar' : 'Pilih jenis layanan'),
                  items: [
                    ..._info.presets.map(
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
                    autofocus: !_isEdit,
                    decoration: InputDecoration(
                      labelText: _isHotel
                          ? 'Nama tipe kamar (manual)'
                          : 'Nama Layanan (manual)',
                      hintText: _info.manualHint,
                      prefixIcon: const Icon(Icons.edit_outlined),
                    ),
                    validator: (v) =>
                        (isManual && (v == null || v.trim().isEmpty))
                            ? 'Nama wajib diisi'
                            : null,
                  ),
                ],

                // ---- Kelas kamar (opsional, hotel) ----
                if (_isHotel) ...[
                  const SizedBox(height: 18),
                  Text('Kelas kamar (opsional)',
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(
                    'Boleh dikosongkan. Tampil sebagai label di halaman pemesanan.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final c in kRoomClassPresets)
                        _chip(
                          label: c,
                          selected: _roomClass == c,
                          onSelected: (sel) =>
                              setState(() => _roomClass = sel ? c : null),
                        ),
                      _chip(
                        label: 'Lainnya',
                        selected: _roomClass == _kManualValue,
                        onSelected: (sel) => setState(
                            () => _roomClass = sel ? _kManualValue : null),
                      ),
                    ],
                  ),
                  if (_roomClass == _kManualValue) ...[
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _classManualController,
                      maxLength: 30,
                      decoration: const InputDecoration(
                        labelText: 'Nama kelas kamar',
                        hintText: 'Misal: Suite',
                        prefixIcon: Icon(Icons.workspace_premium_outlined),
                      ),
                      validator: (v) => (_roomClass == _kManualValue &&
                              (v == null || v.trim().isEmpty))
                          ? 'Isi nama kelas, atau pilih "Lainnya" lagi untuk mengosongkan'
                          : null,
                    ),
                  ],
                ],

                // ---- Kapasitas (hotel) ----
                if (_isHotel) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(text: 'Kapasitas', color: _info.color),
                  const SizedBox(height: 10),
                  _CountStepper(
                    label: 'Jumlah kamar',
                    hint: 'Berapa kamar tipe ini yang kamu punya',
                    value: _rooms,
                    min: 1,
                    max: 50,
                    color: _info.color,
                    onChanged: (v) => setState(() => _rooms = v),
                  ),
                  const SizedBox(height: 10),
                  _CountStepper(
                    label: 'Kucing per kamar',
                    hint: 'Maksimal kucing yang boleh menginap di satu kamar',
                    value: _perRoom,
                    min: 1,
                    max: 10,
                    color: _info.color,
                    onChanged: (v) => setState(() => _perRoom = v),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _info.soft,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.groups_rounded,
                            size: 20, color: _info.color),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$_rooms kamar × $_perRoom kucing = '
                                '${_rooms * _perRoom} kucing per malam',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13.5),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _perRoom > 1
                                    ? 'Kucing dari pemilik berbeda bisa berbagi kamar. '
                                        'Isi 1 kalau kamu tidak mau kamar dibagi.'
                                    : 'Tiap kucing mendapat kamar sendiri.',
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    height: 1.4,
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // ---- Harga ----
                const SizedBox(height: 24),
                if (_isHotel) _SectionTitle(text: 'Harga', color: _info.color),
                if (_isHotel) const SizedBox(height: 10),
                TextFormField(
                  controller: _priceController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: _isHotel
                        ? 'Harga per kucing per malam (Rp)'
                        : 'Harga per kucing (Rp)',
                    hintText: 'Hanya angka, misal 80000',
                    prefixIcon: const Icon(Icons.payments_outlined),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Harga wajib diisi';
                    }
                    final n = int.tryParse(v.trim());
                    if (n == null || n <= 0) return 'Harga harus lebih dari 0';
                    return null;
                  },
                ),

                // ---- Fasilitas (hotel) ----
                if (_isHotel) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(text: 'Fasilitas kamar', color: _info.color),
                  const SizedBox(height: 4),
                  Text(
                    'Centang yang ada. Yang tidak dicentang dianggap tidak tersedia, '
                    'jadi pemilik kucing tahu persis isi kamarnya.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final f in kHotelFacilityPresets)
                        _chip(
                          label: f,
                          selected: _facilities.contains(f),
                          onSelected: (sel) {
                            if (sel && _facilities.length >= _maxFacilities) {
                              _snack('Maksimal $_maxFacilities fasilitas');
                              return;
                            }
                            setState(() {
                              if (sel) {
                                _facilities.add(f);
                              } else {
                                _facilities.remove(f);
                              }
                            });
                          },
                        ),
                      for (final f in _facilities
                          .where((f) => !kHotelFacilityPresets.contains(f)))
                        InputChip(
                          label: Text(f),
                          selected: true,
                          showCheckmark: false,
                          selectedColor: _info.color.withValues(alpha: 0.18),
                          labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: _info.color),
                          onDeleted: () => setState(() => _facilities.remove(f)),
                          deleteIconColor: _info.color,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _facilityController,
                          maxLength: 30,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _addCustomFacility(),
                          decoration: const InputDecoration(
                            hintText: 'Fasilitas lain, misal Playground',
                            counterText: '',
                            prefixIcon: Icon(Icons.add_circle_outline_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        style: IconButton.styleFrom(
                            backgroundColor: _info.color,
                            foregroundColor: Colors.white),
                        onPressed: _addCustomFacility,
                        icon: const Icon(Icons.check_rounded),
                      ),
                    ],
                  ),
                ],

                // ---- Jam check-in / check-out (hotel) ----
                if (_isHotel) ...[
                  const SizedBox(height: 24),
                  _SectionTitle(
                      text: 'Jam check-in & check-out', color: _info.color),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ClockTile(
                          caption: 'Check-in',
                          value: _timeLabel(_checkIn),
                          color: _info.color,
                          onTap: () => _pickClock(checkIn: true),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ClockTile(
                          caption: 'Check-out',
                          value: _timeLabel(_checkOut),
                          color: _info.color,
                          onTap: () => _pickClock(checkIn: false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Standar hotel: check-in 14.00, check-out 12.00. '
                    'Jam check-out yang lebih awal dari check-in memungkinkan '
                    'kamar dipakai tamu baru di hari yang sama.',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 11.5),
                  ),
                ],

                // ---- Durasi (non-hotel) ----
                if (!_isHotel) ...[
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
                ],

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
                      : Text(_isEdit ? 'Simpan Perubahan' : 'Simpan Layanan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
  }) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: _info.color.withValues(alpha: 0.18),
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? _info.color : AppColors.dotInactive),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? _info.color : AppColors.textSecondary,
      ),
      onSelected: onSelected,
    );
  }
}

// =====================================================================
// Komponen
// =====================================================================

class _SectionTitle extends StatelessWidget {
  final String text;
  final Color color;
  const _SectionTitle({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(text, style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}

/// Isian angka dengan tombol - dan +.
class _CountStepper extends StatelessWidget {
  final String label;
  final String hint;
  final int value;
  final int min;
  final int max;
  final Color color;
  final ValueChanged<int> onChanged;

  const _CountStepper({
    required this.label,
    required this.hint,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.dotInactive),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 2),
                Text(hint,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          IconButton(
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove_circle_outline_rounded),
            color: color,
          ),
          SizedBox(
            width: 28,
            child: Text('$value',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          ),
          IconButton(
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add_circle_outline_rounded),
            color: color,
          ),
        ],
      ),
    );
  }
}

class _ClockTile extends StatelessWidget {
  final String caption;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _ClockTile({
    required this.caption,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.dotInactive),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, color: color),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}