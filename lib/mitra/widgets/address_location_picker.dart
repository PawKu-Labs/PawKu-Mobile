import 'dart:async';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/mitra/services/geocoding_service.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

/// Bagian "Lokasi" di wizard pendaftaran Mitra: peta di atas, alamat di
/// bawah, dan keduanya saling mengikuti.
///
/// - Geser peta / ketuk    -> koordinat terisi + Alamat Lengkap terisi otomatis
///                            (pin tetap di tengah peta).
/// - Ketik koordinat       -> peta pindah + Alamat Lengkap terisi otomatis.
/// - Tulis alamat, tekan
///   "Cari alamat di peta" -> peta pindah + koordinat terisi.
///
/// Provinsi, Kota, dan Kecamatan ikut terisi otomatis kalau masih kosong,
/// dan tetap bisa diubah manual (isian manual tidak ditimpa).
///
/// Semua controller dan titik terpilih dimiliki wizard, jadi nilainya tetap
/// ada walau pengguna pindah langkah lalu kembali.
class AddressLocationPicker extends StatefulWidget {
  final TextEditingController addressController;
  final TextEditingController provinceController;
  final TextEditingController cityController;
  final TextEditingController districtController;

  /// Titik yang sudah dipilih (null kalau belum ada).
  final LatLng? location;
  final ValueChanged<LatLng> onLocationChanged;

  /// Kata untuk jenis usaha ("toko", "klinik", "hotel", ...).
  final String businessWord;

  /// Catatan opsional di atas kolom alamat.
  final String? addressNote;

  const AddressLocationPicker({
    super.key,
    required this.addressController,
    required this.provinceController,
    required this.cityController,
    required this.districtController,
    required this.location,
    required this.onLocationChanged,
    this.businessWord = 'usaha',
    this.addressNote,
  });

  @override
  State<AddressLocationPicker> createState() => _AddressLocationPickerState();
}

class _AddressLocationPickerState extends State<AddressLocationPicker> {
  final _geo = GeocodingService();

  /// Nilai terakhir yang diisi OTOMATIS ke kolom wilayah. Dipakai supaya isian
  /// manual pengguna tidak ditimpa, tapi isian otomatis lama boleh diganti.
  final Map<TextEditingController, String> _autoFilled = {};
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  /// Titik yang diteruskan ke peta. Saat berubah dari luar (cari alamat /
  /// input koordinat), peta ikut pindah ke titik itu.
  LatLng? _mapLocation;

  /// Penanda permintaan terbaru; hasil permintaan lama diabaikan.
  int _reqId = 0;
  Timer? _debounce;

  bool _reverseLoading = false;
  bool _searchLoading = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _mapLocation = widget.location;
    _setCoordText(widget.location);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Util
  // ---------------------------------------------------------------
  void _setCoordText(LatLng? ll) {
    if (ll == null) return;
    _latController.text = ll.latitude.toStringAsFixed(6);
    _lngController.text = ll.longitude.toStringAsFixed(6);
  }

  void _setMessage(String? text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _message = text;
      _messageIsError = error;
    });
  }

  /// Pindahkan peta ke [ll]. Peta mendeteksi perubahan titik dan bergeser
  /// sendiri.
  void _moveMapTo(LatLng ll) {
    setState(() => _mapLocation = ll);
    _setCoordText(ll);
    widget.onLocationChanged(ll);
  }

  // ---------------------------------------------------------------
  // Peta -> alamat
  // ---------------------------------------------------------------
  /// Dipanggil peta setelah pengguna berhenti menggeser peta atau mengetuk
  /// titik. Perubahan dari kode (cari alamat / koordinat) tidak lewat sini.
  void _onMapPicked(LatLng ll) {
    _mapLocation = ll;
    _setCoordText(ll);
    widget.onLocationChanged(ll);
    _scheduleReverse(ll);
  }

  void _scheduleReverse(LatLng ll) {
    _debounce?.cancel();
    final id = ++_reqId;
    setState(() {
      _reverseLoading = true;
      _searchLoading = false;
      _message = null;
    });
    _debounce = Timer(const Duration(milliseconds: 500), () => _reverse(ll, id));
  }

  Future<void> _reverse(LatLng ll, int id) async {
    try {
      final place = await _geo.reverse(ll);
      if (!mounted || id != _reqId) return;
      if (place == null) {
        _setMessage(
            'Alamat untuk titik ini belum ketemu otomatis (atau koneksi '
            'sedang bermasalah). Isi manual ya.',
            error: true);
        return;
      }
      // Alamat Lengkap hanya jalan + kelurahan; kota/provinsi masuk kolom
      // sendiri supaya tidak dobel saat digabung waktu disimpan.
      final street = [place.street, place.village]
          .whereType<String>()
          .where((e) => e.isNotEmpty)
          .join(', ');
      widget.addressController.text =
          street.isNotEmpty ? street : place.address;
      _fillRegion(place);
      _setMessage(
          'Alamat terisi otomatis dari titik di peta. Boleh kamu ubah.');
    } finally {
      if (mounted && id == _reqId) setState(() => _reverseLoading = false);
    }
  }

  /// Isi Kecamatan/Kota/Provinsi dari hasil geocoding, hanya kalau kolomnya
  /// kosong atau masih berisi isian otomatis sebelumnya (jadi pin yang
  /// dipindah ke kota lain ikut memperbarui, tapi ketikan manual aman).
  void _fillRegion(GeoPlace p) {
    void fill(TextEditingController c, String? value) {
      final v = value?.trim();
      if (v == null || v.isEmpty) return;
      final current = c.text.trim();
      if (current.isEmpty || current == _autoFilled[c]) {
        c.text = v;
        _autoFilled[c] = v;
      }
    }

    fill(widget.districtController, p.district);
    fill(widget.cityController, p.city);
    fill(widget.provinceController, p.province);
  }

  // ---------------------------------------------------------------
  // Koordinat -> peta + alamat
  // ---------------------------------------------------------------
  void _applyCoordinates() {
    FocusScope.of(context).unfocus();
    var latText = _latController.text.trim();
    var lngText = _lngController.text.trim();

    // Tempel "1.130100, 104.052900" (format Google Maps) di kolom Latitude.
    if (lngText.isEmpty && latText.contains(',')) {
      final p = latText.split(',');
      if (p.length == 2) {
        latText = p[0].trim();
        lngText = p[1].trim();
      }
    }

    final lat = double.tryParse(latText.replaceAll(',', '.'));
    final lng = double.tryParse(lngText.replaceAll(',', '.'));
    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      _setMessage(
          'Koordinat tidak valid. Contoh: Latitude 1.130100, Longitude '
          '104.052900.',
          error: true);
      return;
    }

    final ll = LatLng(lat, lng);
    _moveMapTo(ll);
    _scheduleReverse(ll);
  }

  // ---------------------------------------------------------------
  // Alamat -> peta
  // ---------------------------------------------------------------
  Future<void> _searchAddress() async {
    final address = widget.addressController.text.trim();
    if (address.isEmpty) {
      _setMessage('Isi Alamat Lengkap dulu, lalu cari di peta.', error: true);
      return;
    }
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    final id = ++_reqId;
    setState(() {
      _searchLoading = true;
      _reverseLoading = false;
      _message = null;
    });

    try {
      // GeocodingService mencoba lagi dengan membuang bagian depan kalau
      // alamat lengkap tidak ketemu.
      final query = [
        address,
        widget.districtController.text.trim(),
        widget.cityController.text.trim(),
        widget.provinceController.text.trim(),
      ].where((e) => e.isNotEmpty).join(', ');

      final place = await _geo.search(query);
      if (!mounted || id != _reqId) return;
      if (place == null) {
        _setMessage(
            'Alamat belum ketemu di peta (atau koneksi sedang bermasalah). '
            'Coba tulis lebih singkat, atau geser petanya langsung.',
            error: true);
        return;
      }
      _moveMapTo(place.point);
      _fillRegion(place);
      _setMessage('Peta digeser ke alamat yang kamu tulis. Geser petanya '
          'kalau pin masih kurang pas.');
    } finally {
      if (mounted && id == _reqId) setState(() => _searchLoading = false);
    }
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  InputDecoration _decoration(String label, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        alignLabelWithHint: true,
        filled: true,
        fillColor: AppColors.surface,
        suffixIcon: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
            letterSpacing: 0.4,
          ),
        ),
      );

  Widget _spinner() => const Padding(
        padding: EdgeInsets.all(14),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final busy = _reverseLoading || _searchLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---------- PETA ----------
        _title('TITIK DI PETA'),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.bathingSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.touch_app_rounded,
                  size: 18, color: AppColors.bathing),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Geser peta sampai pin pas di lokasi ${widget.businessWord}mu '
                  '(atau ketuk titiknya). Alamat di bawah ikut terisi '
                  'otomatis.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: LocationMapPicker(
            initialLat: _mapLocation?.latitude,
            initialLng: _mapLocation?.longitude,
            onLocationSelected: _onMapPicked,
            centerPin: true,
            showCaption: false,
            height: 320,
            initialZoom: 15,
            moveZoom: 17,
          ),
        ),

        // ---------- KOORDINAT ----------
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _latController,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                textInputAction: TextInputAction.next,
                decoration: _decoration('Latitude'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _lngController,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true, signed: true),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _applyCoordinates(),
                decoration: _decoration('Longitude'),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.filledTonal(
              tooltip: 'Pindah ke koordinat ini',
              onPressed: busy ? null : _applyCoordinates,
              icon: const Icon(Icons.my_location_rounded),
            ),
          ],
        ),

        // ---------- ALAMAT ----------
        const SizedBox(height: 24),
        _title('ALAMAT'),
        if (widget.addressNote != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(widget.addressNote!,
                style: Theme.of(context).textTheme.bodyMedium),
          ),
        TextField(
          controller: widget.addressController,
          maxLines: 2,
          textInputAction: TextInputAction.next,
          decoration: _decoration(
            'Alamat Lengkap',
            suffix: _reverseLoading ? _spinner() : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: widget.provinceController,
          textInputAction: TextInputAction.next,
          decoration: _decoration('Provinsi'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: widget.cityController,
                textInputAction: TextInputAction.next,
                decoration: _decoration('Kota'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: widget.districtController,
                textInputAction: TextInputAction.done,
                decoration: _decoration('Kecamatan'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: busy ? null : _searchAddress,
            icon: _searchLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.travel_explore_rounded, size: 20),
            label: const Text('Cari alamat di peta',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Kecamatan, Kota, dan Provinsi terisi otomatis dari peta dan boleh '
          'kamu ubah. Kalau mencari lewat alamat, isi Kota dan Provinsi dulu '
          'supaya lebih tepat.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: (_messageIsError ? AppColors.danger : AppColors.primary)
                  .withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _messageIsError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color:
                      _messageIsError ? AppColors.danger : AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(_message!,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(height: 1.35)),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}