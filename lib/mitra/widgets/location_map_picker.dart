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
class LocationMapPicker extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final ValueChanged<LatLng>? onLocationSelected;
  final bool readOnly;
  final double height;

  const LocationMapPicker({
    super.key,
    this.initialLat,
    this.initialLng,
    this.onLocationSelected,
    this.readOnly = false,
    this.height = 280,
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

  @override
  void initState() {
    super.initState();
    _picked = (widget.initialLat != null && widget.initialLng != null)
        ? LatLng(widget.initialLat!, widget.initialLng!)
        : _defaultCenter;
  }

  void _onTap(TapPosition tapPos, LatLng point) {
    setState(() => _picked = point);
    widget.onLocationSelected?.call(point);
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
                    initialZoom: 14,
                    onTap: widget.readOnly ? null : _onTap,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.pawku.app',
                    ),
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
        if (!widget.readOnly) ...[
          const SizedBox(height: 8),
          Text(
            'Titik dipilih: ${_picked.latitude.toStringAsFixed(6)}, ${_picked.longitude.toStringAsFixed(6)}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Ketuk di peta buat pindahin pin ke lokasi tokomu',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }
}