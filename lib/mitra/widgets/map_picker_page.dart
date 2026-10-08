import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:pawku/mitra/services/geocoding_service.dart'; // SESUAIKAN path file ini
import 'package:pawku/core/theme.dart';

/// Hasil pilihan lokasi dari [MapPickerPage].
class PickedPlace {
  final LatLng latLng;

  /// Alamat jalan saja (tanpa kecamatan/kota/provinsi).
  final String address;
  final String province;
  final String city;
  final String district;

  const PickedPlace({
    required this.latLng,
    required this.address,
    required this.province,
    required this.city,
    required this.district,
  });
}

/// Peta full-screen: pin tetap di tengah, user menggeser peta, alamat &
/// koordinat otomatis mengikuti. Tekan "Pilih Lokasi Ini" untuk kembali
/// ke wizard membawa [PickedPlace].
class MapPickerPage extends StatefulWidget {
  final LatLng? initial;
  final Color accent;

  const MapPickerPage({super.key, this.initial, required this.accent});

  @override
  State<MapPickerPage> createState() => _MapPickerPageState();
}

class _MapPickerPageState extends State<MapPickerPage> {
  // Default: Batam Center
  static const _defaultCenter = LatLng(1.1301, 104.0529);

  final _mapController = MapController();
  final _geocoder = GeocodingService();

  late LatLng _center = widget.initial ?? _defaultCenter;
  Timer? _debounce;
  int _seq = 0; // mencegah hasil request lama menimpa request baru
  bool _loading = true;
  GeoPlace? _place;

  @override
  void initState() {
    super.initState();
    _reverseGeocode();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    _center = camera.center;
    if (!hasGesture) return;
    if (!_loading) setState(() => _loading = true);
    _debounce?.cancel();
    // Nominatim membatasi 1 request/detik, jadi tunggu user berhenti geser.
    _debounce = Timer(const Duration(milliseconds: 800), _reverseGeocode);
  }

  Future<void> _reverseGeocode() async {
    final mySeq = ++_seq;
    if (mounted && !_loading) setState(() => _loading = true);
    final result = await _geocoder.reverse(_center);
    if (!mounted || mySeq != _seq) return;
    setState(() {
      _place = result;
      _loading = false;
    });
  }

  /// Ambil bagian jalan saja dari alamat ringkas GeoPlace, karena
  /// kelurahan/kecamatan/kota/provinsi punya kolom sendiri.
  String _streetOnly(GeoPlace g) {
    final skip = <String>{
      for (final s in [g.village, g.district, g.city, g.province])
        if (s != null) s,
    };
    final parts = g.address
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && !skip.contains(s))
        .toList();
    if (parts.isNotEmpty) return parts.join(', ');
    return g.village ?? g.district ?? '';
  }

  void _confirm() {
    final g = _place;
    Navigator.pop(
      context,
      PickedPlace(
        latLng: _center,
        address: g == null ? '' : _streetOnly(g),
        province: g?.province ?? '',
        city: g?.city ?? '',
        district: g?.district ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final g = _place;
    final street = g == null ? '' : _streetOnly(g);
    final region = g == null
        ? ''
        : [g.district, g.city, g.province]
            .whereType<String>()
            .where((s) => s.isNotEmpty)
            .join(', ');

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 17,
              onPositionChanged: _onPositionChanged,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.pawku.app',
              ),
            ],
          ),

          // Pin tetap di tengah (ujung bawah pin = titik koordinat)
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 44),
                child: Icon(Icons.location_on_rounded, size: 48, color: accent),
              ),
            ),
          ),

          // Tombol kembali + petunjuk
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.black87),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Text(
                        'Geser peta sampai pin pas di lokasimu',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Atribusi OSM (wajib)
          Positioned(
            right: 8,
            bottom: 230,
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

          // Kartu alamat + tombol konfirmasi
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.place_rounded,
                              color: accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 150),
                            child: _loading
                                ? const Padding(
                                    key: ValueKey('loading'),
                                    padding: EdgeInsets.only(top: 6),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Mencari alamat...',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 14)),
                                        SizedBox(height: 8),
                                        LinearProgressIndicator(minHeight: 3),
                                      ],
                                    ),
                                  )
                                : Column(
                                    key: const ValueKey('result'),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g == null
                                            ? 'Alamat tidak ditemukan'
                                            : (street.isEmpty
                                                ? 'Lokasi dipilih'
                                                : street),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        g == null
                                            ? 'Kamu bisa isi alamat manual setelah ini.'
                                            : region,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_center.latitude.toStringAsFixed(6)}, '
                      '${_center.longitude.toStringAsFixed(6)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _loading ? null : _confirm,
                        child: const Text('Pilih Lokasi Ini',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}