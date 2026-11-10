import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart'
    show
        Geolocator,
        LocationAccuracy,
        LocationPermission,
        LocationSettings,
        Position;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/catalog/catalog_repository.dart';
import 'package:pawku/features/catalog/service_detail_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

// =====================================================================
// LOKASI PENGGUNA & JARAK
// =====================================================================

enum LocationProblem { serviceOff, denied, deniedForever, failed }

/// Pilihan radius filter jarak (meter).
const List<int> kNearbyRadii = [500, 1000, 2000, 5000, 10000];

/// 500 -> "500 m", 1000 -> "1 km".
String nearbyRadiusLabel(int meters) =>
    meters < 1000 ? '$meters m' : '${meters ~/ 1000} km';

/// Lokasi pengguna yang dipakai bersama seluruh aplikasi (satu salinan di
/// memori, dianggap segar 2 menit). Tidak ada pelacakan terus-menerus:
/// lokasi hanya diambil saat dibutuhkan, jadi hemat baterai.
class UserLocation {
  UserLocation._();
  static final UserLocation instance = UserLocation._();

  static const _fresh = Duration(minutes: 2);

  Position? _pos;
  DateTime? _at;
  Future<LocationProblem?>? _inflight;

  Position? get position => _pos;
  bool get hasPosition => _pos != null;

  /// Minta lokasi; boleh memunculkan dialog izin. null = berhasil.
  Future<LocationProblem?> request({bool force = false}) {
    final at = _at;
    if (!force &&
        _pos != null &&
        at != null &&
        DateTime.now().difference(at) < _fresh) {
      return Future.value(null);
    }
    return _inflight ??= _fetch().whenComplete(() => _inflight = null);
  }

  /// Ambil lokasi terakhir secara DIAM-DIAM (tanpa dialog izin apa pun).
  /// Dipakai Beranda supaya jarak langsung tampil kalau izin sudah pernah
  /// diberikan.
  Future<void> warmUp() async {
    if (_pos != null) return;
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final perm = await Geolocator.checkPermission();
      if (perm != LocationPermission.always &&
          perm != LocationPermission.whileInUse) {
        return;
      }
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        _pos = last;
        _at = DateTime.now();
      }
    } catch (_) {}
  }

  Future<LocationProblem?> _fetch() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return LocationProblem.serviceOff;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied) return LocationProblem.denied;
      if (perm == LocationPermission.deniedForever) {
        return LocationProblem.deniedForever;
      }
      _pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      _at = DateTime.now();
      return null;
    } catch (_) {
      // GPS lambat / timeout: pakai lokasi terakhir kalau ada.
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          _pos = last;
          _at = DateTime.now();
          return null;
        }
      } catch (_) {}
      return LocationProblem.failed;
    }
  }

  /// Jarak garis lurus (meter) ke koordinat; null kalau lokasi pengguna atau
  /// koordinat toko belum ada.
  double? distanceTo(double? lat, double? lng) {
    final p = _pos;
    if (p == null || lat == null || lng == null) return null;
    if (lat == 0 && lng == 0) return null; // koordinat belum diisi
    return Geolocator.distanceBetween(p.latitude, p.longitude, lat, lng);
  }

  double? distanceToShop(Petshop s) => distanceTo(s.latitude, s.longitude);

  /// "350 m", "1,2 km", "12 km".
  static String format(double meters) {
    final r = (meters / 10).round() * 10;
    if (r < 1000) return r < 10 ? '<10 m' : '$r m';
    final km = meters / 1000;
    return km >= 10
        ? '${km.round()} km'
        : '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  }

  static String problemText(LocationProblem p) {
    switch (p) {
      case LocationProblem.serviceOff:
        return 'GPS belum aktif. Aktifkan lokasi dulu ya.';
      case LocationProblem.denied:
        return 'Izin lokasi ditolak, jadi jarak belum bisa dihitung.';
      case LocationProblem.deniedForever:
        return 'Izin lokasi diblokir. Aktifkan di Pengaturan aplikasi.';
      case LocationProblem.failed:
        return 'Lokasimu belum terdeteksi. Coba lagi di tempat terbuka.';
    }
  }

  /// Hanya masalah yang bisa diperbaiki lewat pengaturan sistem.
  static bool canFix(LocationProblem p) =>
      p == LocationProblem.serviceOff || p == LocationProblem.deniedForever;

  static String fixLabel(LocationProblem p) =>
      p == LocationProblem.serviceOff ? 'Aktifkan' : 'Pengaturan';

  static Future<void> fix(LocationProblem p) async {
    if (p == LocationProblem.serviceOff) {
      await Geolocator.openLocationSettings();
    } else if (p == LocationProblem.deniedForever) {
      await Geolocator.openAppSettings();
    }
  }
}

/// Terapkan filter jarak pada daftar.
/// [value]: null = nonaktif (daftar apa adanya), 0 = urut dari yang terdekat,
/// >0 = hanya yang berjarak <= value meter, diurutkan dari yang terdekat.
/// Item tanpa koordinat dibuang saat radius dipilih, dan ditaruh paling
/// belakang saat hanya diurutkan.
List<T> applyNearby<T>(
  List<T> items,
  Petshop Function(T) shopOf,
  int? value,
) {
  if (value == null) return items;
  final loc = UserLocation.instance;
  final rows = <({T item, double? d, int i})>[
    for (var i = 0; i < items.length; i++)
      (item: items[i], d: loc.distanceToShop(shopOf(items[i])), i: i),
  ];
  final kept =
      value > 0 ? rows.where((e) => e.d != null && e.d! <= value).toList() : rows;
  kept.sort((a, b) {
    if (a.d == null && b.d == null) return a.i.compareTo(b.i);
    if (a.d == null) return 1;
    if (b.d == null) return -1;
    final c = a.d!.compareTo(b.d!);
    return c != 0 ? c : a.i.compareTo(b.i);
  });
  return [for (final e in kept) e.item];
}

/// Jarak terdekat (meter) di antara [items]; null kalau tak ada koordinat.
double? nearestDistance<T>(List<T> items, Petshop Function(T) shopOf) {
  double? best;
  for (final it in items) {
    final d = UserLocation.instance.distanceToShop(shopOf(it));
    if (d != null && (best == null || d < best)) best = d;
  }
  return best;
}

/// Buka layar peta rute ke toko.
Future<void> openRoute(BuildContext context, Petshop shop) async {
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => RouteMapScreen(shop: shop)),
  );
}

// =====================================================================
// KOMPONEN BERSAMA
// =====================================================================

/// Buka halaman detail layanan. [onClosed] dipanggil saat user kembali
/// (dipakai Beranda untuk menyegarkan data diam-diam).
Future<void> openServiceDetail(
  BuildContext context,
  CatalogService item, {
  VoidCallback? onClosed,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => ServiceDetailScreen(item: item)),
  );
  onClosed?.call();
}

/// "Rp 80.000" atau "Rp 150.000 / malam" untuk hotel.
String catalogPriceText(CatalogService item) {
  final s = item.service;
  return item.petshop.mitraType == 'PAW_HOTEL'
      ? '${s.priceLabel} / malam'
      : s.priceLabel;
}

/// Chip filter kategori/jarak: oranye saat dipilih, putih saat tidak.
/// Dipakai bersama layar Katalog dan Cari Petshop.
class CatalogFilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const CatalogFilterChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.divider,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon,
                  size: 16,
                  color: selected ? Colors.white : AppColors.primary),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Baris chip jarak: Terdekat, 500 m, 1 km, 2 km, 5 km, 10 km.
/// Mengurus izin & GPS sendiri; [onChanged] baru dipanggil kalau lokasi
/// berhasil didapat. Ketuk chip yang sama lagi untuk mematikan filter.
/// Nilai: null = mati, 0 = terdekat, >0 = radius meter.
class NearbyFilterBar extends StatefulWidget {
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Chip tambahan di awal baris (mis. "Siap booking" di Katalog).
  final List<Widget> leading;

  const NearbyFilterBar({
    super.key,
    required this.value,
    required this.onChanged,
    this.leading = const [],
  });

  @override
  State<NearbyFilterBar> createState() => _NearbyFilterBarState();
}

class _NearbyFilterBarState extends State<NearbyFilterBar> {
  bool _busy = false;

  Future<void> _tap(int v) async {
    if (_busy) return;
    if (widget.value == v) {
      widget.onChanged(null);
      return;
    }
    setState(() => _busy = true);
    final problem = await UserLocation.instance.request();
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      _showProblem(problem);
      return;
    }
    widget.onChanged(v);
  }

  void _showProblem(LocationProblem p) {
    final m = ScaffoldMessenger.of(context);
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        content: Text(UserLocation.problemText(p)),
        action: UserLocation.canFix(p)
            ? SnackBarAction(
                label: UserLocation.fixLabel(p),
                onPressed: () => UserLocation.fix(p),
              )
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Row(
        children: [
          ...widget.leading,
          CatalogFilterChip(
            label: 'Terdekat',
            icon: Icons.near_me_rounded,
            selected: widget.value == 0,
            onTap: () => _tap(0),
          ),
          for (final r in kNearbyRadii)
            CatalogFilterChip(
              label: nearbyRadiusLabel(r),
              icon: Icons.straighten_rounded,
              selected: widget.value == r,
              onTap: () => _tap(r),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: PawLoader(size: 20),
            ),
        ],
      ),
    );
  }
}

/// Label jarak ke toko; diketuk untuk membuka peta rute. Tidak tampil kalau
/// lokasi pengguna atau koordinat toko belum ada.
class DistancePill extends StatelessWidget {
  final Petshop shop;

  /// true = dipakai di atas foto (latar putih).
  final bool onPhoto;
  const DistancePill({super.key, required this.shop, this.onPhoto = false});

  @override
  Widget build(BuildContext context) {
    final d = UserLocation.instance.distanceToShop(shop);
    if (d == null) return const SizedBox.shrink();
    return Material(
      color: onPhoto
          ? Colors.white.withValues(alpha: 0.95)
          : AppColors.primarySoft,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => openRoute(context, shop),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.directions_rounded,
                  size: 12, color: AppColors.primary),
              const SizedBox(width: 3),
              Text(
                UserLocation.format(d),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Hari ini 13.30", "Besok 09.00", "12 Nov 13.30" (jam dinding WIB).
String formatNextSlot(DateTime t) {
  final now = ServiceSlot.nowWib;
  final days = DateTime.utc(t.year, t.month, t.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  String two(int n) => n.toString().padLeft(2, '0');
  final clock = '${two(t.hour)}.${two(t.minute)}';
  if (days <= 0) return 'Hari ini $clock';
  if (days == 1) return 'Besok $clock';
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  return '${t.day} ${m[t.month - 1]} $clock';
}

/// Layanan yang benar-benar bisa dibooking sekarang: Mitra premium dan
/// (untuk non-hotel) punya jadwal dengan kuota tersisa. Kalau data jadwal
/// tidak diketahui, layanan TIDAK disembunyikan.
bool isReadyToBook(CatalogService c) {
  if (c.isPremium == false) return false;
  if (c.petshop.mitraType == 'PAW_HOTEL') return true; // booking per tanggal
  final s = CatalogRepository.scheduleOf(c.service.id);
  return s == null || s.available > 0;
}

/// Label status jadwal layanan di katalog: "Jadwal Hari ini 13.30" (hijau),
/// "Jadwal penuh" (kuning), "Belum ada jadwal" (merah), "Booking belum aktif"
/// (abu-abu, Mitra belum premium), atau "Booking per tanggal" (biru, hotel).
/// Kalau data jadwal tidak diketahui, tanpa label. [compact] = teks lebih
/// pendek untuk kartu sempit.
class SchedulePill extends StatelessWidget {
  final CatalogService item;
  final bool compact;
  final bool onPhoto;
  const SchedulePill({
    super.key,
    required this.item,
    this.compact = false,
    this.onPhoto = false,
  });

  static ({String text, IconData icon, Color color})? _spec(
      CatalogService item, bool compact) {
    // Mitra belum premium: booking online belum aktif.
    if (item.isPremium == false) {
      return (
        text: compact ? 'Belum aktif' : 'Booking belum aktif',
        icon: Icons.lock_outline_rounded,
        color: AppColors.textSecondary,
      );
    }
    // Hotel tidak memakai jadwal: booking per tanggal menginap.
    if (item.petshop.mitraType == 'PAW_HOTEL') {
      return (
        text: compact ? 'Pilih tanggal' : 'Booking per tanggal',
        icon: Icons.calendar_month_rounded,
        color: AppColors.info,
      );
    }
    final s = CatalogRepository.scheduleOf(item.service.id);
    if (s == null) return null;
    if (s.available > 0) {
      final next = s.nextStart;
      final when = next != null ? formatNextSlot(next) : null;
      return (
        text: when != null
            ? (compact ? when : 'Jadwal $when')
            : (compact ? 'Ada jadwal' : 'Jadwal tersedia'),
        icon: Icons.event_available_rounded,
        color: AppColors.success,
      );
    }
    if (s.upcoming > 0) {
      return (
        text: 'Jadwal penuh',
        icon: Icons.event_busy_rounded,
        color: AppColors.warning,
      );
    }
    return (
      text: 'Belum ada jadwal',
      icon: Icons.event_busy_rounded,
      color: AppColors.danger,
    );
  }

  /// Apakah label ini akan tampil (supaya Wrap tidak menyisakan celah).
  static bool shows(CatalogService item) => _spec(item, false) != null;

  @override
  Widget build(BuildContext context) {
    final spec = _spec(item, compact);
    if (spec == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: onPhoto
            ? Colors.white.withValues(alpha: 0.95)
            : spec.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(spec.icon, size: 12, color: spec.color),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              spec.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: spec.color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Label "Mitra Premium". [onPhoto] = dipakai di atas foto (latar putih).
class PremiumBadge extends StatelessWidget {
  final bool onPhoto;
  const PremiumBadge({super.key, this.onPhoto = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: onPhoto
            ? Colors.white.withValues(alpha: 0.95)
            : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.workspace_premium_rounded,
              size: 13, color: AppColors.warning),
          SizedBox(width: 3),
          Text(
            'Mitra Premium',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Foto jaringan dengan latar & ikon jenis Mitra sebagai cadangan.
class CatalogImage extends StatelessWidget {
  final String? url;
  final MitraTypeInfo info;
  final double? width;
  final double? height;

  const CatalogImage({
    super.key,
    required this.url,
    required this.info,
    this.width,
    this.height,
  });

  Widget _fallback() => Container(
        width: width,
        height: height,
        color: info.soft,
        alignment: Alignment.center,
        child: Icon(info.icon, size: 30, color: info.color),
      );

  @override
  Widget build(BuildContext context) {
    if (url == null) return _fallback();
    return Image.network(
      url!,
      width: width,
      height: height,
      fit: BoxFit.cover,
      // Decode sesuai ukuran tampil (x3 untuk layar tajam) supaya hemat
      // memori; dulu semua foto didecode 600 px walau tampil 86 px.
      cacheWidth: ((width ?? 200) * 3).round(),
      errorBuilder: (_, __, ___) => _fallback(),
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : Container(width: width, height: height, color: info.soft),
    );
  }
}

/// Bintang + nilai rata-rata ("4.8" atau "4.8 (12)").
class _RatingInline extends StatelessWidget {
  final CatalogService item;
  final bool showCount;
  const _RatingInline({required this.item, this.showCount = false});

  @override
  Widget build(BuildContext context) {
    final avg = item.avgRating;
    if (avg == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 13, color: AppColors.warning),
        const SizedBox(width: 2),
        Text(
          showCount
              ? '${avg.toStringAsFixed(1)} (${item.reviewCount})'
              : avg.toStringAsFixed(1),
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final MitraTypeInfo info;
  const _CategoryPill({required this.info});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: info.soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(info.icon, size: 11, color: info.color),
          const SizedBox(width: 4),
          Text(
            info.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: info.color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu vertikal untuk daftar geser horizontal "Layanan Pilihan".
class CatalogFeaturedCard extends StatelessWidget {
  final CatalogService item;
  final VoidCallback? onClosed;
  const CatalogFeaturedCard({super.key, required this.item, this.onClosed});

  static const double cardWidth = 172;
  static const double photoHeight = 118;

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(item.petshop.mitraType);

    return SizedBox(
      width: cardWidth,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: AppColors.brown.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => openServiceDetail(context, item, onClosed: onClosed),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(18)),
                      child: CatalogImage(
                        url: item.coverUrl,
                        info: info,
                        width: cardWidth,
                        height: photoHeight,
                      ),
                    ),
                    if (item.isPremium == true)
                      const Positioned(
                        left: 8,
                        top: 8,
                        child: PremiumBadge(onPhoto: true),
                      ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: DistancePill(shop: item.petshop, onPhoto: true),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.service.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.petshop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 11.5),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(info.icon, size: 12, color: info.color),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              info.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: info.color,
                              ),
                            ),
                          ),
                          if (item.avgRating != null) ...[
                            const SizedBox(width: 8),
                            _RatingInline(item: item),
                          ],
                        ],
                      ),
                      if (SchedulePill.shows(item)) ...[
                        const SizedBox(height: 6),
                        SchedulePill(item: item, compact: true),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        catalogPriceText(item),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kartu baris untuk daftar "Rekomendasi" dan layar Katalog.
class CatalogTile extends StatelessWidget {
  final CatalogService item;
  final VoidCallback? onClosed;
  const CatalogTile({super.key, required this.item, this.onClosed});

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(item.petshop.mitraType);
    final s = item.service;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => openServiceDetail(context, item, onClosed: onClosed),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: CatalogImage(
                    url: item.coverUrl,
                    info: info,
                    width: 86,
                    height: 86,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.petshop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _CategoryPill(info: info),
                          DistancePill(shop: item.petshop),
                          if (SchedulePill.shows(item))
                            SchedulePill(item: item),
                          if (item.avgRating != null)
                            _RatingInline(item: item, showCount: true),
                          if (item.isPremium == true) const PremiumBadge(),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              catalogPriceText(item),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (s.durationMinutes != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '${s.durationMinutes} menit',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontSize: 11.5),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Judul seksi dengan tombol "Lihat semua" opsional.
class CatalogSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  const CatalogSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onSeeAll,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              if (subtitle != null)
                Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        if (onSeeAll != null)
          TextButton(
            onPressed: onSeeAll,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text(
              'Lihat semua',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
      ],
    );
  }
}

// =====================================================================
// PETA RUTE
// =====================================================================

/// Rute jalan dari server demo OSRM (gratis, tanpa API key). Hasil disimpan
/// 10 menit di memori (kunci = koordinat dibulatkan ~10 m), jadi membuka
/// halaman yang sama berulang kali tidak memanggil server lagi.
class RoadRoute {
  final List<LatLng> points;
  final double meters;
  final double seconds;
  const RoadRoute(this.points, this.meters, this.seconds);

  static final Map<String, ({RoadRoute route, DateTime at})> _cache = {};
  static const _ttl = Duration(minutes: 10);

  /// null = gagal (tanpa internet, server sibuk, atau rute tak ditemukan).
  static Future<RoadRoute?> fetch(LatLng a, LatLng b) async {
    String r(double v) => v.toStringAsFixed(4);
    final key = '${r(a.latitude)},${r(a.longitude)};'
        '${r(b.latitude)},${r(b.longitude)}';
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < _ttl) {
      return hit.route;
    }
    final route = await _download(a, b);
    if (route != null) {
      if (_cache.length >= 30) _cache.remove(_cache.keys.first);
      _cache[key] = (route: route, at: DateTime.now());
    }
    return route;
  }

  static Future<RoadRoute?> _download(LatLng a, LatLng b) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '${a.longitude},${a.latitude};${b.longitude},${b.latitude}'
        '?overview=full&geometries=geojson',
      );
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.userAgentHeader, 'PawKu/1.0 (io.pawku.app)');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final routes = json['routes'] as List?;
      if (routes == null || routes.isEmpty) return null;
      final r = routes.first as Map<String, dynamic>;
      final coords = (r['geometry']['coordinates'] as List);
      final pts = <LatLng>[
        for (final c in coords)
          LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ];
      if (pts.length < 2) return null;
      return RoadRoute(
        pts,
        (r['distance'] as num).toDouble(),
        (r['duration'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}

/// "12 mnt", "1 j 5 mnt".
String formatDuration(double seconds) {
  final m = (seconds / 60).round();
  if (m < 1) return '< 1 mnt';
  if (m < 60) return '$m mnt';
  final h = m ~/ 60;
  final r = m % 60;
  return r == 0 ? '$h j' : '$h j $r mnt';
}

/// Buka Google Maps untuk navigasi belokan-demi-belokan ke toko.
Future<void> openGoogleMapsDirections(
    BuildContext context, Petshop shop) async {
  final la = shop.latitude;
  final lo = shop.longitude;
  if (la == null || lo == null) return;
  final uri = Uri.parse(
    'https://www.google.com/maps/dir/?api=1'
    '&destination=$la,$lo&travelmode=driving',
  );
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gak bisa membuka Google Maps')),
    );
  }
}

/// Pratinjau peta + jarak + rute yang bisa ditempel di halaman mana pun
/// (dipakai di detail layanan). Peta tidak bisa digeser supaya tidak
/// mengganggu gulir halaman; ketuk peta untuk membuka peta penuh.
///
/// Lokasi pengguna diambil diam-diam kalau izin sudah pernah diberikan.
/// Kalau belum, peta tetap menampilkan lokasi toko dan ada tombol untuk
/// menyalakan jarak & rute (di situ izin baru diminta).
class RoutePreview extends StatefulWidget {
  final Petshop shop;
  final double height;
  const RoutePreview({super.key, required this.shop, this.height = 210});

  @override
  State<RoutePreview> createState() => _RoutePreviewState();
}

class _RoutePreviewState extends State<RoutePreview> {
  bool _loading = true;
  bool _asking = false;
  bool _routeFailed = false;
  LocationProblem? _problem;
  RoadRoute? _route;

  Petshop get _shop => widget.shop;

  LatLng? get _shopPoint {
    final la = _shop.latitude;
    final lo = _shop.longitude;
    return (la == null || lo == null) ? null : LatLng(la, lo);
  }

  LatLng? get _userPoint {
    final p = UserLocation.instance.position;
    return p == null ? null : LatLng(p.latitude, p.longitude);
  }

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await UserLocation.instance.warmUp();
    if (!mounted) return;
    if (UserLocation.instance.hasPosition) {
      await _loadRoute();
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadRoute() async {
    final u = _userPoint;
    final s = _shopPoint;
    if (u == null || s == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _routeFailed = false;
    });
    final r = await RoadRoute.fetch(u, s);
    if (!mounted) return;
    setState(() {
      _route = r;
      _routeFailed = r == null;
      _loading = false;
    });
  }

  Future<void> _enable() async {
    setState(() {
      _asking = true;
      _problem = null;
    });
    final p = await UserLocation.instance.request();
    if (!mounted) return;
    if (p != null) {
      setState(() {
        _asking = false;
        _problem = p;
      });
      return;
    }
    setState(() => _asking = false);
    await _loadRoute();
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildMap(LatLng shop, LatLng? user) {
    final route = _route;
    final pts = <LatLng>[shop];
    if (user != null) pts.add(user);
    if (route != null) pts.addAll(route.points);

    // Peta dibangun ulang (kunci berbeda) saat lokasi / rute datang,
    // supaya kamera otomatis memuat seluruh rute.
    final mapKey = ValueKey(
        route != null ? 'route' : (user != null ? 'user' : 'shop'));

    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: FlutterMap(
                key: mapKey,
                options: MapOptions(
                  initialCenter: shop,
                  initialZoom: 15,
                  initialCameraFit: user == null
                      ? null
                      : CameraFit.bounds(
                          bounds: LatLngBounds.fromPoints(pts),
                          padding: const EdgeInsets.all(36),
                          maxZoom: 17,
                        ),
                  interactionOptions:
                      const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'io.pawku.app',
                  ),
                  if (route != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route.points,
                          strokeWidth: 4.5,
                          color: AppColors.primary,
                        ),
                      ],
                    )
                  else if (user != null)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [user, shop],
                          strokeWidth: 3,
                          color: AppColors.textSecondary,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (user != null)
                        Marker(
                          point: user,
                          width: 22,
                          height: 22,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.info,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 3),
                            ),
                          ),
                        ),
                      Marker(
                        point: shop,
                        width: 40,
                        height: 40,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on_rounded,
                          size: 38,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Ketuk di mana saja pada peta = buka peta penuh.
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: () => openRoute(context, _shop)),
            ),
          ),
          Positioned(
            top: 10,
            right: 10,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.95),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.open_in_full_rounded,
                    size: 16, color: AppColors.textPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shop = _shopPoint;
    if (shop == null) return const SizedBox.shrink();
    final user = _userPoint;
    final route = _route;
    final problem = _problem;
    final straight = UserLocation.instance.distanceToShop(_shop);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMap(shop, user),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        PawLoader(size: 20),
                        SizedBox(width: 10),
                        Text('Mencari rute...'),
                      ],
                    ),
                  )
                else if (problem != null) ...[
                  _line(Icons.location_off_rounded,
                      UserLocation.problemText(problem)),
                  if (UserLocation.canFix(problem))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: OutlinedButton(
                        onPressed: () => UserLocation.fix(problem),
                        child: Text(UserLocation.fixLabel(problem)),
                      ),
                    ),
                ] else if (user == null) ...[
                  _line(
                    Icons.my_location_rounded,
                    'Aktifkan lokasi untuk melihat jarak dan rute dari '
                    'posisimu.',
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _asking ? null : _enable,
                          icon: const Icon(Icons.near_me_rounded, size: 16),
                          label: const Text('Tampilkan jarak & rute'),
                        ),
                        if (_asking) ...[
                          const SizedBox(width: 10),
                          const PawLoader(size: 20),
                        ],
                      ],
                    ),
                  ),
                ] else ...[
                  if (straight != null)
                    _line(Icons.straighten_rounded,
                        'Jarak lurus ${UserLocation.format(straight)}'),
                  if (route != null)
                    _line(
                      Icons.alt_route_rounded,
                      'Lewat jalan ${UserLocation.format(route.meters)} '
                      '• sekitar ${formatDuration(route.seconds)} naik '
                      'kendaraan',
                    ),
                  if (_routeFailed)
                    _line(
                      Icons.wifi_off_rounded,
                      'Rute jalan belum bisa dimuat. Garis abu-abu hanya '
                      'jarak lurus.',
                    ),
                ],
                if (_shop.address != null) ...[
                  _line(Icons.location_on_rounded, _shop.address!),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => openRoute(context, _shop),
                        icon: const Icon(Icons.map_rounded, size: 16),
                        label: const Text('Peta penuh'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            openGoogleMapsDirections(context, _shop),
                        icon: const Icon(Icons.navigation_rounded, size: 16),
                        label: const Text('Navigasi'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Peta rute dari lokasi pengguna ke toko: marker, garis rute jalan,
/// jarak, perkiraan waktu, dan tombol buka Google Maps untuk navigasi
/// belokan-demi-belokan.
///
/// Rute jalan diambil dari server demo OSRM (gratis, tanpa API key). Server
/// itu tidak berjanji uptime, jadi kalau gagal peta tetap tampil dengan
/// garis lurus abu-abu dan tombol Google Maps tetap bisa dipakai.
class RouteMapScreen extends StatefulWidget {
  final Petshop shop;
  const RouteMapScreen({super.key, required this.shop});

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  final _map = MapController();
  LocationProblem? _problem;
  bool _loading = false;
  bool _routeFailed = false;
  RoadRoute? _route;

  Petshop get _shop => widget.shop;

  LatLng? get _shopPoint {
    final la = _shop.latitude;
    final lo = _shop.longitude;
    return (la == null || lo == null) ? null : LatLng(la, lo);
  }

  LatLng? get _userPoint {
    final p = UserLocation.instance.position;
    return p == null ? null : LatLng(p.latitude, p.longitude);
  }

  @override
  void initState() {
    super.initState();
    if (_shopPoint != null) _load();
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _routeFailed = false;
      _problem = null;
    });
    final problem = await UserLocation.instance.request(force: refresh);
    if (!mounted) return;
    if (problem != null) {
      setState(() {
        _problem = problem;
        _loading = false;
      });
      return;
    }
    final u = _userPoint;
    final s = _shopPoint;
    RoadRoute? route;
    if (u != null && s != null) route = await RoadRoute.fetch(u, s);
    if (!mounted) return;
    setState(() {
      _route = route;
      _routeFailed = route == null;
      _loading = false;
    });
    _fitCamera();
  }

  void _fitCamera() {
    final s = _shopPoint;
    if (s == null) return;
    final pts = <LatLng>[s];
    final u = _userPoint;
    if (u != null) pts.add(u);
    final route = _route;
    if (route != null) pts.addAll(route.points);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _map.fitCamera(
          CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(pts),
            padding: const EdgeInsets.all(56),
            maxZoom: 17,
          ),
        );
      } catch (_) {}
    });
  }

  Future<void> _openGoogleMaps() => openGoogleMapsDirections(context, _shop);

  @override
  Widget build(BuildContext context) {
    final shopPoint = _shopPoint;

    if (shopPoint == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(_shop.name, maxLines: 1)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              'Lokasi toko ini belum ditandai di peta oleh Mitra.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      );
    }

    final user = _userPoint;
    final route = _route;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_shop.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Column(
        children: [
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: shopPoint,
                initialZoom: 15,
                interactionOptions: InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  // Samakan dengan applicationId aplikasi.
                  userAgentPackageName: 'io.pawku.app',
                ),
                if (route != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route.points,
                        strokeWidth: 5,
                        color: AppColors.primary,
                      ),
                    ],
                  )
                else if (user != null)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: [user, shopPoint],
                        strokeWidth: 3,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (user != null)
                      Marker(
                        point: user,
                        width: 28,
                        height: 28,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppColors.info,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.25),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ),
                    Marker(
                      point: shopPoint,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on_rounded,
                        size: 44,
                        color: AppColors.danger,
                      ),
                    ),
                  ],
                ),
                const RichAttributionWidget(
                  attributions: [
                    TextSourceAttribution('OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
          _buildPanel(context),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildPanel(BuildContext context) {
    final straight = UserLocation.instance.distanceToShop(_shop);
    final route = _route;
    final problem = _problem;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, 16 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _shop.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          if (_shop.address != null) ...[
            const SizedBox(height: 2),
            Text(
              _shop.address!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: 12),
          if (_loading)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  PawLoader(size: 20),
                  SizedBox(width: 10),
                  Text('Mencari rute...'),
                ],
              ),
            )
          else if (problem != null) ...[
            _line(Icons.location_off_rounded, UserLocation.problemText(problem)),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () async {
                  if (UserLocation.canFix(problem)) {
                    await UserLocation.fix(problem);
                  } else {
                    await _load(refresh: true);
                  }
                },
                child: Text(UserLocation.canFix(problem)
                    ? UserLocation.fixLabel(problem)
                    : 'Coba lagi'),
              ),
            ),
            const SizedBox(height: 6),
          ] else ...[
            if (straight != null)
              _line(Icons.straighten_rounded,
                  'Jarak lurus ${UserLocation.format(straight)}'),
            if (route != null)
              _line(
                Icons.alt_route_rounded,
                'Lewat jalan ${UserLocation.format(route.meters)} '
                '• sekitar ${formatDuration(route.seconds)} naik kendaraan',
              ),
            if (_routeFailed)
              _line(
                Icons.wifi_off_rounded,
                'Rute jalan belum bisa dimuat. Garis abu-abu hanya jarak '
                'lurus; pakai Google Maps untuk rute lengkap.',
              ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _openGoogleMaps,
                  icon: const Icon(Icons.navigation_rounded, size: 18),
                  label: const Text('Navigasi di Google Maps'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Perbarui lokasi',
                onPressed: _loading ? null : () => _load(refresh: true),
                icon: const Icon(Icons.my_location_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}