import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/theme.dart';

/// Peta OpenStreetMap buat milih titik koordinat toko -- tap di mana
/// aja buat naro pin, drag peta buat geser. Gratis, gak butuh API key.
///
/// [readOnly] = true: dipakai buat NAMPILIN lokasi doang (mis. di Admin
/// pas review pendaftaran petshop, atau di detail petshop buat Pemilik
/// Kucing) -- pin gak bisa dipindah. Sebagai gantinya, TAP di peta
/// langsung buka Google Maps dengan rute dari lokasi HP user ke titik
/// petshop ini. [onLocationSelected] jadi opsional di mode ini.
///
/// [centerPin] = true (pendaftaran Mitra): pin TETAP di tengah peta dan
/// pengguna menggeser/zoom petanya. Begitu geseran berhenti sebentar,
/// titik tengah dilaporkan lewat [onLocationSelected]. Ketuk di peta tetap
/// bisa: petanya bergeser supaya titik itu ada di bawah pin.
///
/// Kalau [initialLat]/[initialLng] berubah dari luar (mis. hasil pencarian
/// alamat), peta ikut pindah ke titik baru tanpa dibangun ulang.
class LocationMapPicker extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final ValueChanged<LatLng>? onLocationSelected;
  final bool readOnly;
  final double height;

  /// Zoom awal peta.
  final double initialZoom;

  /// Zoom saat peta dipindah dari luar (mis. hasil pencarian alamat).
  /// Null = pertahankan zoom yang sedang dipakai.
  final double? moveZoom;

  /// Pin tetap di tengah, pengguna menggeser peta (gaya ojek online).
  final bool centerPin;

  /// Tampilkan teks "Titik dipilih ..." dan petunjuk di bawah peta
  /// (hanya saat tidak readOnly). Matikan kalau halaman pemanggil sudah
  /// menampilkan koordinatnya sendiri.
  final bool showCaption;

  const LocationMapPicker({
    super.key,
    this.initialLat,
    this.initialLng,
    this.onLocationSelected,
    this.readOnly = false,
    this.height = 280,
    this.initialZoom = 14,
    this.moveZoom,
    this.centerPin = false,
    this.showCaption = true,
  }) : assert(
          readOnly || onLocationSelected != null,
          'onLocationSelected wajib diisi kalau readOnly=false',
        );

  @override
  State<LocationMapPicker> createState() => _LocationMapPickerState();
}

class _LocationMapPickerState extends State<LocationMapPicker> {
  // Default nunjuk ke Batam Center kalau belum ada titik dipilih
  static const _defaultCenter = LatLng(1.1301, 104.0529);
  late LatLng _picked;
  final _mapController = MapController();

  /// Titik terakhir yang kita laporkan ke pemanggil. Dipakai supaya
  /// "gema" dari pemanggil (initialLat/Lng yang ikut berubah) tidak
  /// dianggap perintah pindah peta, apalagi saat pengguna masih menggeser.
  LatLng? _lastReported;
  Timer? _settleTimer;

  @override
  void initState() {
    super.initState();
    _picked = (widget.initialLat != null && widget.initialLng != null)
        ? LatLng(widget.initialLat!, widget.initialLng!)
        : _defaultCenter;
  }

  @override
  void dispose() {
    _settleTimer?.cancel();
    super.dispose();
  }

  bool _sameSpot(LatLng a, LatLng b) =>
      (a.latitude - b.latitude).abs() < 1e-6 &&
      (a.longitude - b.longitude).abs() < 1e-6;

  @override
  void didUpdateWidget(covariant LocationMapPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lat = widget.initialLat;
    final lng = widget.initialLng;
    if (lat == null || lng == null) return;
    if (lat == oldWidget.initialLat && lng == oldWidget.initialLng) return;

    final target = LatLng(lat, lng);
    final reported = _lastReported;
    if (reported != null && _sameSpot(target, reported)) return; // gema sendiri
    if (_sameSpot(target, _picked)) return; // sudah di sana

    _picked = target;
    // Menggerakkan MapController saat build tidak diperbolehkan, jadi
    // tunggu frame ini selesai.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final zoom = widget.moveZoom ?? _mapController.camera.zoom;
      _mapController.move(target, zoom);
    });
  }

  void _onTap(TapPosition tapPos, LatLng point) {
    _settleTimer?.cancel();
    setState(() => _picked = point);
    _lastReported = point;
    if (widget.centerPin) {
      // Bawa titik yang diketuk ke bawah pin di tengah.
      _mapController.move(point, _mapController.camera.zoom);
    }
    widget.onLocationSelected?.call(point);
  }

  /// Mode centerPin: titik terpilih = titik tengah peta. Dilaporkan setelah
  /// geseran/zoom berhenti ~0,45 detik. Perubahan dari kode (hasGesture =
  /// false) diabaikan.
  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!widget.centerPin || widget.readOnly) return;
    _picked = camera.center;
    if (!hasGesture) return;
    _settleTimer?.cancel();
    _settleTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      setState(() {}); // segarkan teks koordinat
      _lastReported = _picked;
      widget.onLocationSelected?.call(_picked);
    });
  }

  /// Buka Google Maps (app kalau ada, browser kalau nggak) langsung
  /// mode rute -- Google Maps otomatis pakai lokasi HP user sekarang
  /// sebagai titik awal, jadi jarak & rute langsung kehitung.
  Future<void> _openDirections() async {
    final url = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=${_picked.latitude},${_picked.longitude}'
      '&travelmode=driving',
    );
    final opened =
        await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gak bisa membuka Google Maps')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinInCenter = widget.centerPin && !widget.readOnly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _picked,
                    initialZoom: widget.initialZoom,
                    onTap: widget.readOnly ? null : _onTap,
                    onPositionChanged:
                        pinInCenter ? _onPositionChanged : null,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.pawku.app',
                    ),
                    if (!pinInCenter)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: _picked,
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_on,
                              color: AppColors.primary,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                // Mode centerPin: pin digambar tetap di tengah. Padding bawah
                // setinggi ikon supaya ujung pin pas di titik tengah peta.
                if (pinInCenter)
                  const IgnorePointer(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 40),
                        child: Icon(
                          Icons.location_on,
                          color: AppColors.primary,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                // Di mode read-only, lapisan ini nutupin seluruh peta
                // dan nangkep tap-nya -- bukan buat geser pin (emang
                // gak bisa lagi), tapi buat langsung buka rute Maps.
                if (widget.readOnly)
                  Positioned.fill(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _openDirections,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                if (widget.readOnly)
                  Positioned(
                    left: 8,
                    top: 8,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.directions_rounded,
                                size: 14, color: AppColors.primary),
                            const SizedBox(width: 4),
                            Text(
                              'Ketuk buat lihat rute',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 4, vertical: 2),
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
        if (!widget.readOnly && widget.showCaption) ...[
          const SizedBox(height: 8),
          Text(
            'Titik dipilih: ${_picked.latitude.toStringAsFixed(6)}, ${_picked.longitude.toStringAsFixed(6)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            widget.centerPin
                ? 'Geser peta sampai pin pas di lokasi tokomu'
                : 'Ketuk di peta buat pindahin pin ke lokasi tokomu',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }
}