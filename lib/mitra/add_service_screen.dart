import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

const _kManualValue = '__manual__';

/// Halaman penuh untuk menambah ATAU mengedit layanan Mitra.
///
/// Kalau [existing] diisi, layar ini mengedit layanan tersebut. Untuk hotel
/// ada bagian tambahan: jumlah kamar, kucing per kamar, kelas kamar
/// (opsional), fasilitas, dan jam check-in / check-out.
///
/// Warna mengikuti jenis Mitra (kuning / pink / ungu / biru), sama dengan
/// kartu di tab Layanan.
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

  /// Teks isian mengikuti font tema (Montserrat), ukuran seragam.
  TextStyle get _inputStyle => Theme.of(context)
      .textTheme
      .bodyMedium!
      .copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary);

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
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final name = _selectedPreset == _kManualValue
        ? _manualNameController.text.trim()
        : _selectedPreset;
    if (name == null || name.isEmpty) {
      _snack(_isHotel
          ? 'Pilih atau isi tipe kamar dulu'
          : 'Pilih atau isi nama layanan dulu');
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
  InputDecoration _dec({
    required String label,
    String? hint,
    IconData? icon,
    String? prefixText,
  }) {
    final info = _info;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: Theme.of(context)
          .textTheme
          .bodyMedium
          ?.copyWith(fontSize: 13, color: AppColors.textSecondary),
      hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: 13,
          color: AppColors.textSecondary.withValues(alpha: 0.6)),
      prefixText: prefixText,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      filled: true,
      fillColor: Colors.white,
      floatingLabelStyle:
          TextStyle(color: info.deep, fontWeight: FontWeight.w700),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: info.color, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final isManual = _selectedPreset == _kManualValue;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Layanan' : 'Tambah Layanan'),
        backgroundColor: Colors.white,
        scrolledUnderElevation: 0,
      ),
      bottomNavigationBar: _SaveBar(
        info: info,
        saving: _isSaving,
        label: _isEdit ? 'Simpan Perubahan' : 'Simpan Layanan',
        onPressed: _isSaving ? null : _save,
      ),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Header ----
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: info.strongGradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: info.color.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 7),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(info.icon, color: info.deep, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEdit
                                ? 'Edit layanan ${info.label} kamu'
                                : info.newServiceTitle,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: info.onColor,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _isHotel
                                ? 'Atur kamar, harga, dan fasilitas'
                                : 'Atur nama, harga, dan durasi',
                            style: TextStyle(
                              fontSize: 12,
                              color: info.onColor.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ---- Nama / tipe layanan ----
              _FormCard(
                info: info,
                icon: _isHotel ? Icons.bed_rounded : Icons.label_rounded,
                title: _isHotel ? 'Info kamar' : 'Jenis layanan',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isHotel
                          ? 'Pilih tipe kamar atau isi sendiri.'
                          : 'Pilih salah satu atau isi sendiri.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in info.presets)
                          _chip(
                            label: p,
                            selected: _selectedPreset == p,
                            onSelected: (sel) => setState(
                                () => _selectedPreset = sel ? p : null),
                          ),
                        _chip(
                          label: 'Lainnya',
                          icon: Icons.edit_rounded,
                          selected: isManual,
                          onSelected: (sel) => setState(
                              () => _selectedPreset = sel ? _kManualValue : null),
                        ),
                      ],
                    ),
                    if (isManual) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _manualNameController,
                        style: _inputStyle,
                        autofocus: !_isEdit,
                        textCapitalization: TextCapitalization.words,
                        decoration: _dec(
                          label: _isHotel
                              ? 'Nama tipe kamar'
                              : 'Nama layanan',
                          hint: info.manualHint,
                          icon: Icons.edit_outlined,
                        ),
                        validator: (v) =>
                            (isManual && (v == null || v.trim().isEmpty))
                                ? 'Nama wajib diisi'
                                : null,
                      ),
                    ],

                    // ---- Kelas kamar (opsional, hotel) ----
                    if (_isHotel) ...[
                      const SizedBox(height: 20),
                      const Text('Kelas kamar (opsional)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13.5)),
                      const SizedBox(height: 3),
                      Text(
                        'Boleh dikosongkan. Tampil sebagai label di halaman pemesanan.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 12),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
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
                            onSelected: (sel) => setState(() =>
                                _roomClass = sel ? _kManualValue : null),
                          ),
                        ],
                      ),
                      if (_roomClass == _kManualValue) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _classManualController,
                          style: _inputStyle,
                          maxLength: 30,
                          decoration: _dec(
                            label: 'Nama kelas kamar',
                            hint: 'Misal: Suite',
                            icon: Icons.workspace_premium_outlined,
                          ),
                          validator: (v) => (_roomClass == _kManualValue &&
                                  (v == null || v.trim().isEmpty))
                              ? 'Isi nama kelas, atau pilih "Lainnya" lagi untuk mengosongkan'
                              : null,
                        ),
                      ],
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // ---- Kapasitas (hotel) ----
              if (_isHotel) ...[
                _FormCard(
                  info: info,
                  icon: Icons.meeting_room_rounded,
                  title: 'Kapasitas',
                  child: Column(
                    children: [
                      _CountStepper(
                        label: 'Jumlah kamar',
                        hint: 'Berapa kamar tipe ini yang kamu punya',
                        value: _rooms,
                        min: 1,
                        max: 50,
                        info: info,
                        onChanged: (v) => setState(() => _rooms = v),
                      ),
                      const SizedBox(height: 10),
                      _CountStepper(
                        label: 'Kucing per kamar',
                        hint:
                            'Maksimal kucing yang boleh menginap di satu kamar',
                        value: _perRoom,
                        min: 1,
                        max: 10,
                        info: info,
                        onChanged: (v) => setState(() => _perRoom = v),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: info.soft,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.groups_rounded,
                                size: 20, color: info.deep),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$_rooms kamar × $_perRoom kucing = '
                                    '${_rooms * _perRoom} kucing per malam',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: info.deep),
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
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // ---- Harga (+ durasi untuk non-hotel) ----
              _FormCard(
                info: info,
                icon: Icons.payments_rounded,
                title: _isHotel ? 'Harga' : 'Harga & durasi',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _priceController,
                      style: _inputStyle,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: _dec(
                        label: _isHotel
                            ? 'Harga per kucing per malam'
                            : 'Harga per kucing',
                        hint: 'Hanya angka, misal 80000',
                        prefixText: 'Rp ',
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Harga wajib diisi';
                        }
                        final n = int.tryParse(v.trim());
                        if (n == null || n <= 0) {
                          return 'Harga harus lebih dari 0';
                        }
                        return null;
                      },
                    ),
                    if (!_isHotel) ...[
                      const SizedBox(height: 16),
                      const Text('Durasi layanan (opsional)',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 13.5)),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _pickDuration,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.divider),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.timer_outlined, color: info.color),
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
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _durationMinutes = null),
                                  child: const Icon(Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.textSecondary),
                                )
                              else
                                const Icon(Icons.chevron_right_rounded,
                                    color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // ---- Fasilitas (hotel) ----
              if (_isHotel) ...[
                const SizedBox(height: 14),
                _FormCard(
                  info: info,
                  icon: Icons.checklist_rounded,
                  title: 'Fasilitas kamar',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Centang yang ada. Yang tidak dicentang dianggap tidak tersedia, '
                        'jadi pemilik kucing tahu persis isi kamarnya.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in kHotelFacilityPresets)
                            _chip(
                              label: f,
                              selected: _facilities.contains(f),
                              onSelected: (sel) {
                                if (sel &&
                                    _facilities.length >= _maxFacilities) {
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
                          for (final f in _facilities.where(
                              (f) => !kHotelFacilityPresets.contains(f)))
                            InputChip(
                              label: Text(f),
                              selected: true,
                              showCheckmark: false,
                              selectedColor: info.color.withValues(alpha: 0.2),
                              side: BorderSide(color: info.color),
                              labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: info.deep),
                              onDeleted: () =>
                                  setState(() => _facilities.remove(f)),
                              deleteIconColor: info.deep,
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _facilityController,
                              style: _inputStyle,
                              maxLength: 30,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => _addCustomFacility(),
                              decoration: _dec(
                                label: 'Fasilitas lain',
                                hint: 'Misal: Playground',
                                icon: Icons.add_circle_outline_rounded,
                              ).copyWith(counterText: ''),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                                backgroundColor: info.color,
                                foregroundColor: info.onColor,
                                minimumSize: const Size(48, 48)),
                            onPressed: _addCustomFacility,
                            icon: const Icon(Icons.check_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // ---- Jam check-in / check-out ----
                const SizedBox(height: 14),
                _FormCard(
                  info: info,
                  icon: Icons.schedule_rounded,
                  title: 'Jam check-in & check-out',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _ClockTile(
                              caption: 'Check-in',
                              value: _timeLabel(_checkIn),
                              info: info,
                              onTap: () => _pickClock(checkIn: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ClockTile(
                              caption: 'Check-out',
                              value: _timeLabel(_checkOut),
                              info: info,
                              onTap: () => _pickClock(checkIn: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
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
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
    IconData? icon,
  }) {
    final info = _info;
    return FilterChip(
      avatar: icon == null
          ? null
          : Icon(icon,
              size: 14, color: selected ? info.deep : AppColors.textSecondary),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: info.color.withValues(alpha: 0.2),
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? info.color : AppColors.dotInactive),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: selected ? info.deep : AppColors.textSecondary,
      ),
      onSelected: onSelected,
    );
  }
}

// =====================================================================
// Komponen
// =====================================================================

/// Kartu putih untuk satu bagian form, dengan judul berikon berwarna.
class _FormCard extends StatelessWidget {
  final MitraTypeInfo info;
  final IconData icon;
  final String title;
  final Widget child;
  const _FormCard({
    required this.info,
    required this.icon,
    required this.title,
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
        border: Border.all(color: info.color.withValues(alpha: 0.18)),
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
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: info.soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: info.deep),
              ),
              const SizedBox(width: 10),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Bar tombol simpan di bawah layar, aman dari navigasi HP.
class _SaveBar extends StatelessWidget {
  final MitraTypeInfo info;
  final bool saving;
  final String label;
  final VoidCallback? onPressed;
  const _SaveBar({
    required this.info,
    required this.saving,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: info.color,
                foregroundColor: info.onColor,
                disabledBackgroundColor: info.color.withValues(alpha: 0.7),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: saving
                  ? PawLoader(size: 14, color: info.onColor)
                  : Text(
                      label,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15),
                    ),
            ),
          ),
        ),
      ),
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
  final MitraTypeInfo info;
  final ValueChanged<int> onChanged;

  const _CountStepper({
    required this.label,
    required this.hint,
    required this.value,
    required this.min,
    required this.max,
    required this.info,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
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
            color: info.deep,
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
            color: info.deep,
          ),
        ],
      ),
    );
  }
}

class _ClockTile extends StatelessWidget {
  final String caption;
  final String value;
  final MitraTypeInfo info;
  final VoidCallback onTap;

  const _ClockTile({
    required this.caption,
    required this.value,
    required this.info,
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
          color: info.soft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(Icons.schedule_rounded, color: info.deep),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(value,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: info.deep)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}