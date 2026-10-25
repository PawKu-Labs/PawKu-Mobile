import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/models/mitra_type.dart';
import 'package:pawku/mitra/services/geocoding_service.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// Edit profil usaha Mitra: nama, deskripsi, alamat + titik lokasi di peta.
///
/// - Geser peta -> pin (tetap di tengah) pindah, alamat & keterangan lokasi
///   terisi otomatis.
/// - Ketik alamat -> peta ikut bergeser ke alamat tersebut.
/// Tidak ada nomor telepon.
///
/// Warna UI (tombol, pin, fokus input, kartu) mengikuti jenis Mitra
/// (kuning / pink / ungu / biru), sama dengan kartu di tab Layanan.
class EditPetshopProfileScreen extends StatefulWidget {
  final Petshop petshop;
  const EditPetshopProfileScreen({super.key, required this.petshop});

  @override
  State<EditPetshopProfileScreen> createState() =>
      _EditPetshopProfileScreenState();
}

class _EditPetshopProfileScreenState extends State<EditPetshopProfileScreen> {
  // Default nunjuk ke Batam Center kalau usaha belum punya titik koordinat
  static const _defaultCenter = LatLng(1.1301, 104.0529);

  final _service = MitraService();
  final _geo = GeocodingService();
  final _formKey = GlobalKey<FormState>();
  final _map = MapController();

  late final _nameController =
      TextEditingController(text: widget.petshop.name);
  late final _descController =
      TextEditingController(text: widget.petshop.description ?? '');
  late final _addressController =
      TextEditingController(text: widget.petshop.address ?? '');

  late LatLng _center;
  late final bool _hasInitialCoords;
  GeoPlace? _place;

  bool _mapReady = false;
  bool _touched = false; // titik lokasi sudah diubah user
  bool _moving = false; // peta sedang digeser
  bool _mapTouching = false; // jari menyentuh peta (kunci scroll halaman)
  bool _lookingUp = false; // cari alamat dari titik peta
  bool _searching = false; // cari titik peta dari alamat
  bool _lookupFailed = false;
  bool _searchFailed = false;
  bool _isSaving = false;

  Timer? _reverseTimer;
  Timer? _searchTimer;
  int _reverseSeq = 0;
  int _searchSeq = 0;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  /// Teks isian mengikuti font tema (Montserrat), ukuran seragam.
  TextStyle get _inputStyle => Theme.of(context)
      .textTheme
      .bodyMedium!
      .copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.textPrimary);

  @override
  void initState() {
    super.initState();
    final p = widget.petshop;
    _hasInitialCoords = p.latitude != null && p.longitude != null;
    _center = _hasInitialCoords
        ? LatLng(p.latitude!, p.longitude!)
        : _defaultCenter;
  }

  @override
  void dispose() {
    _reverseTimer?.cancel();
    _searchTimer?.cancel();
    _map.dispose();
    _nameController.dispose();
    _descController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------
  // Peta <-> alamat
  // ---------------------------------------------------------------
  void _setAddressText(String text) {
    _addressController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onMapReady() {
    _mapReady = true;
    if (_hasInitialCoords) _initialLookup();
  }

  /// Isi keterangan wilayah (kecamatan, kota, dst.) dari titik awal,
  /// tanpa menimpa alamat yang sudah tersimpan.
  Future<void> _initialLookup() async {
    final place = await _geo.reverse(_center);
    if (!mounted || _touched) return;
    setState(() => _place = place);
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    // Abaikan pergerakan yang dipicu kode (mis. peta digeser karena
    // user mengetik alamat), supaya tidak terjadi saling timpa.
    if (!hasGesture) return;

    _center = camera.center;
    _touched = true;
    _searchTimer?.cancel();
    if (!_moving) setState(() => _moving = true);

    _reverseTimer?.cancel();
    _reverseTimer = Timer(const Duration(milliseconds: 700), _reverseLookup);
  }

  Future<void> _reverseLookup() async {
    final point = _center;
    final seq = ++_reverseSeq;
    setState(() {
      _moving = false;
      _lookingUp = true;
      _lookupFailed = false;
      _searchFailed = false;
    });

    final place = await _geo.reverse(point);
    if (!mounted || seq != _reverseSeq) return;

    setState(() {
      _lookingUp = false;
      if (place == null) {
        _lookupFailed = true;
      } else {
        _place = place;
        if (place.address.isNotEmpty) _setAddressText(place.address);
      }
    });
  }

  void _onAddressChanged(String value) {
    _searchTimer?.cancel();
    if (value.trim().length < 5) return;
    _searchTimer = Timer(const Duration(milliseconds: 1300), _searchAddress);
  }

  Future<void> _searchAddress() async {
    _searchTimer?.cancel();
    final query = _addressController.text.trim();
    if (query.isEmpty) return;

    final seq = ++_searchSeq;
    setState(() {
      _searching = true;
      _searchFailed = false;
    });

    final place = await _geo.search(query);
    if (!mounted || seq != _searchSeq) return;

    if (place == null) {
      setState(() {
        _searching = false;
        _searchFailed = true;
      });
      return;
    }

    // Batalkan pencarian alamat dari peta yang masih menunggu
    _reverseTimer?.cancel();
    _reverseSeq++;

    _center = place.point;
    _touched = true;
    if (_mapReady) _map.move(place.point, 17);

    setState(() {
      _searching = false;
      _lookingUp = false;
      _moving = false;
      _lookupFailed = false;
      _place = place;
    });
  }

  void _zoom(double delta) {
    if (!_mapReady) return;
    final cam = _map.camera;
    _map.move(cam.center, (cam.zoom + delta).clamp(5.0, 19.0).toDouble());
  }

  // ---------------------------------------------------------------
  // Simpan
  // ---------------------------------------------------------------
  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await _service.updatePetshop(widget.petshop.id, {
        'name': _nameController.text.trim(),
        'description': _descController.text.trim().isEmpty
            ? null
            : _descController.text.trim(),
        'address': _addressController.text.trim().isEmpty
            ? null
            : _addressController.text.trim(),
        if (_touched) 'latitude': _center.latitude,
        if (_touched) 'longitude': _center.longitude,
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

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  InputDecoration _decoration(
    String label, {
    String? hint,
    IconData? icon,
    Widget? suffix,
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
      alignLabelWithHint: true,
      filled: true,
      fillColor: Colors.white,
      prefixIcon: icon == null ? null : Icon(icon, size: 20),
      suffixIcon: suffix,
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

  /// Kartu putih untuk satu bagian form, dengan judul berikon berwarna.
  Widget _sectionCard({
    required IconData icon,
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    final info = _info;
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
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: info.soft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 18, color: info.deep),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15)),
                    if (subtitle != null)
                      Text(subtitle,
                          style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildHeader(MitraTypeInfo info) {
    final p = widget.petshop;
    final imageUrl = p.logoUrl ??
        p.displayImageUrl ??
        (p.galleryPhotoUrls.isNotEmpty ? p.galleryPhotoUrls.first : null);

    return Container(
      padding: const EdgeInsets.all(16),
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
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 30,
              backgroundColor: info.soft,
              backgroundImage:
                  imageUrl != null ? NetworkImage(imageUrl) : null,
              child: imageUrl == null
                  ? Icon(info.icon, color: info.color, size: 26)
                  : null,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: info.onColor,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(info.icon, size: 13, color: info.deep),
                      const SizedBox(width: 5),
                      Text(
                        info.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: info.deep,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPin() {
    final info = _info;
    return Stack(
      alignment: Alignment.center,
      children: [
        // bayangan kecil tepat di titik tengah
        Container(
          width: _moving ? 6 : 10,
          height: _moving ? 3 : 4,
          decoration: BoxDecoration(
            color: AppColors.brown.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        // ujung pin tepat di titik tengah peta, naik sedikit saat digeser
        AnimatedPadding(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: _moving ? 70 : 46),
          child: Icon(Icons.location_on, size: 46, color: info.deep),
        ),
      ],
    );
  }

  Widget _mapButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  Widget _buildMap() {
    final info = _info;
    return Listener(
      // Saat jari menyentuh peta, halaman berhenti scroll supaya peta
      // bisa digeser ke segala arah.
      onPointerDown: (_) {
        if (!_mapTouching) setState(() => _mapTouching = true);
      },
      onPointerUp: (_) {
        if (_mapTouching) setState(() => _mapTouching = false);
      },
      onPointerCancel: (_) {
        if (_mapTouching) setState(() => _mapTouching = false);
      },
      child: Container(
        height: 300,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: info.color.withValues(alpha: 0.35)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: _center,
                  initialZoom: _hasInitialCoords ? 16 : 13,
                  minZoom: 5,
                  maxZoom: 19,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onMapReady: _onMapReady,
                  onPositionChanged: _onPositionChanged,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.pawku.app',
                  ),
                ],
              ),
              // Pin tetap di tengah
              Positioned.fill(
                child: IgnorePointer(child: Center(child: _buildPin())),
              ),
              // Petunjuk
              Positioned(
                left: 10,
                top: 10,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.brown.withValues(alpha: 0.14),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.open_with_rounded,
                            size: 14, color: info.deep),
                        const SizedBox(width: 5),
                        Text(
                          _moving
                              ? 'Lepas untuk mencari alamat'
                              : 'Geser peta untuk memindah pin',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: info.deep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Tombol zoom
              Positioned(
                right: 10,
                bottom: 26,
                child: Column(
                  children: [
                    _mapButton(Icons.add_rounded, () => _zoom(1)),
                    const SizedBox(height: 8),
                    _mapButton(Icons.remove_rounded, () => _zoom(-1)),
                  ],
                ),
              ),
              // Atribusi OSM
              Positioned(
                left: 6,
                bottom: 6,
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
      ),
    );
  }

  Widget _detailRow(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 104,
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildLocationDetail() {
    final info = _info;
    final place = _place;
    final village = place?.village;
    final district = place?.district;
    final city = place?.city;
    final province = place?.province;
    final postcode = place?.postcode;
    final busy = _moving || _lookingUp || _searching;

    String status;
    if (_moving) {
      status = 'Lepas peta untuk mencari alamat...';
    } else if (_lookingUp) {
      status = 'Mencari alamat...';
    } else if (_searching) {
      status = 'Mencari lokasi di peta...';
    } else if (_lookupFailed) {
      status = 'Alamat tidak ditemukan, isi manual di atas';
    } else if (place != null) {
      status = 'Terdeteksi otomatis dari peta';
    } else {
      status = 'Geser peta untuk memilih titik';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: info.soft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.place_rounded, color: info.deep, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Keterangan lokasi',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                            color: AppColors.textPrimary)),
                    const SizedBox(height: 1),
                    Text(status, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              if (busy) PawLoader(size: 12, color: info.color),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: info.color.withValues(alpha: 0.25)),
          const SizedBox(height: 12),
          if (village != null) _detailRow('Kelurahan/Desa', village),
          if (district != null) _detailRow('Kecamatan', district),
          if (city != null) _detailRow('Kota/Kabupaten', city),
          if (province != null) _detailRow('Provinsi', province),
          if (postcode != null) _detailRow('Kode pos', postcode),
          _detailRow(
            'Koordinat',
            '${_center.latitude.toStringAsFixed(6)}, '
                '${_center.longitude.toStringAsFixed(6)}',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // t: teks per jenis mitra (label, hint). info: tampilan (ikon, warna).
    final t = MitraTypeX.fromCode(widget.petshop.mitraType);
    final info = _info;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Edit Profil ${_capitalize(t.businessWord)}'),
        backgroundColor: Colors.white,
        scrolledUnderElevation: 0,
      ),
      bottomNavigationBar: _BottomActionBar(
        label: 'Simpan Perubahan',
        info: info,
        loading: _isSaving,
        onPressed: _isSaving ? null : _save,
      ),
      body: SingleChildScrollView(
        physics: _mapTouching ? const NeverScrollableScrollPhysics() : null,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(info),
              const SizedBox(height: 18),

              _sectionCard(
                icon: Icons.storefront_rounded,
                title: 'Informasi usaha',
                subtitle: 'Nama dan deskripsi yang dilihat pemilik kucing',
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nameController,
                      style: _inputStyle,
                      textCapitalization: TextCapitalization.words,
                      decoration: _decoration(
                        t.nameLabel,
                        hint: t.nameHint,
                        icon: Icons.badge_outlined,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descController,
                      style: _inputStyle,
                      maxLines: 4,
                      decoration: _decoration(
                        'Deskripsi Singkat',
                        hint: t.descHint,
                        icon: Icons.notes_rounded,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              _sectionCard(
                icon: Icons.map_rounded,
                title: 'Lokasi',
                subtitle: 'Ketik alamat atau geser pin di peta',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _addressController,
                      style: _inputStyle,
                      maxLines: 2,
                      keyboardType: TextInputType.streetAddress,
                      textInputAction: TextInputAction.search,
                      onChanged: _onAddressChanged,
                      onFieldSubmitted: (_) => _searchAddress(),
                      decoration: _decoration(
                        'Alamat Lengkap',
                        icon: Icons.location_on_rounded,
                        suffix: _searching
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: PawLoader(size: 10, color: info.color),
                              )
                            : IconButton(
                                tooltip: 'Cari di peta',
                                icon: Icon(Icons.search_rounded,
                                    color: info.deep),
                                onPressed: _searchAddress,
                              ),
                      ),
                    ),
                    Padding(
                      padding:
                          const EdgeInsets.only(top: 8, bottom: 14, left: 4),
                      child: _searchFailed
                          ? const Text(
                              'Alamat belum ditemukan di peta. Coba tulis lebih '
                              'ringkas (jalan, kecamatan, kota) atau geser peta '
                              'manual.',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.danger,
                                  height: 1.35),
                            )
                          : Text(
                              'Ketik alamat, peta ikut bergeser. Atau geser peta, '
                              'alamat terisi otomatis.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                    ),
                    _buildMap(),
                    const SizedBox(height: 14),
                    _buildLocationDetail(),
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

/// Bar tombol bawah: aman dari tombol navigasi HP (SafeArea) dan diberi
/// jarak supaya tidak menempel ke tepi layar.
class _BottomActionBar extends StatelessWidget {
  final String label;
  final MitraTypeInfo info;
  final bool loading;
  final VoidCallback? onPressed;

  const _BottomActionBar({
    required this.label,
    required this.info,
    required this.loading,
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
              child: loading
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