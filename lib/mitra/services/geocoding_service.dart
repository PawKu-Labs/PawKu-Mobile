import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:latlong2/latlong.dart';

/// Hasil geocoding: titik koordinat + alamat ringkas + rincian wilayah.
class GeoPlace {
  final LatLng point;

  /// Alamat ringkas siap pakai, mis. "Jl. Ahmad Yani, Baloi Indah, Lubuk Baja, Batam, Kepulauan Riau".
  final String address;

  /// Nama jalan (+ nomor kalau ada), tanpa kelurahan/kota/provinsi.
  /// Dipakai kolom "Alamat Lengkap" di pendaftaran Mitra.
  final String? street;
  final String? village;
  final String? district;
  final String? city;
  final String? province;
  final String? postcode;

  const GeoPlace({
    required this.point,
    required this.address,
    this.street,
    this.village,
    this.district,
    this.city,
    this.province,
    this.postcode,
  });

  factory GeoPlace.fromNominatim(Map<String, dynamic> json, LatLng point) {
    final raw = json['address'];
    final addr = raw is Map ? raw.cast<String, dynamic>() : <String, dynamic>{};

    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = addr[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    final road = pick(['road', 'pedestrian', 'residential']);
    final houseNo = pick(['house_number']);
    final street = road == null
        ? null
        : (houseNo == null ? road : '$road No. $houseNo');

    final village = pick(['village', 'neighbourhood', 'hamlet']);
    final district = pick(['city_district', 'district', 'suburb']);
    final city = pick(['city', 'town', 'municipality', 'county']);
    final province = pick(['state', 'region']);
    final postcode = pick(['postcode']);

    final parts = <String>[];
    for (final p in [street, village, district, city, province]) {
      if (p != null && !parts.contains(p)) parts.add(p);
    }

    var address = parts.join(', ');
    if (address.isEmpty) {
      address = (json['display_name'] as String?)?.trim() ?? '';
    }

    return GeoPlace(
      point: point,
      address: address,
      street: street,
      village: village,
      district: district,
      city: city,
      province: province,
      postcode: postcode,
    );
  }
}

/// Geocoding gratis lewat OpenStreetMap Nominatim (tanpa API key).
///
/// Aturan pemakaian Nominatim: kirim User-Agent yang jelas dan jangan
/// lebih dari 1 request per detik. Karena itu pemanggil sebaiknya
/// memakai debounce (tunggu user berhenti geser/ketik dulu).
class GeocodingService {
  static const _host = 'nominatim.openstreetmap.org';
  static const _userAgent = 'PawKu/1.0 (com.pawku.app)';

  /// Koordinat -> alamat. Mengembalikan null kalau gagal / tidak ditemukan.
  Future<GeoPlace?> reverse(LatLng p) async {
    final json = await _get(Uri.https(_host, '/reverse', {
      'lat': p.latitude.toString(),
      'lon': p.longitude.toString(),
      'format': 'jsonv2',
      'addressdetails': '1',
      'zoom': '18',
    }));
    if (json is! Map<String, dynamic> || json['error'] != null) return null;
    return GeoPlace.fromNominatim(json, p);
  }

  /// Alamat -> koordinat. Kalau alamat lengkap tidak ketemu, dicoba lagi
  /// dengan membuang bagian depan (mis. nama jalan/nomor) maksimal 2 kali,
  /// karena Nominatim sering gagal di alamat yang terlalu rinci.
  Future<GeoPlace?> search(String query) async {
    final parts = query
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;

    final attempts = parts.length < 3 ? parts.length : 3;
    for (var i = 0; i < attempts; i++) {
      if (i > 0) await Future.delayed(const Duration(milliseconds: 1100));
      final json = await _get(Uri.https(_host, '/search', {
        'q': parts.sublist(i).join(', '),
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '1',
        'countrycodes': 'id',
      }));
      if (json is List && json.isNotEmpty && json.first is Map) {
        final m = (json.first as Map).cast<String, dynamic>();
        final lat = double.tryParse('${m['lat']}');
        final lon = double.tryParse('${m['lon']}');
        if (lat != null && lon != null) {
          return GeoPlace.fromNominatim(m, LatLng(lat, lon));
        }
      }
    }
    return null;
  }

  Future<dynamic> _get(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      req.headers.set(HttpHeaders.acceptLanguageHeader, 'id');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      return jsonDecode(body);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }
}