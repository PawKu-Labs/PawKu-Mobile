import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/booking_form_screen.dart';
import 'package:pawku/features/booking/hotel_booking_screen.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/petshop_detail_screen.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/catalog/catalog_cards.dart';
import 'package:pawku/features/catalog/catalog_repository.dart';
import 'package:pawku/features/premium/services/premium_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Detail satu layanan dari katalog: foto (geser), harga, info layanan,
/// pratinjau peta + jarak + rute ke toko, toko penyedia, dan tombol booking.
/// Booking online hanya aktif kalau pemilik Mitra premium; selain itu
/// tombol terkunci.
class ServiceDetailScreen extends StatefulWidget {
  final CatalogService item;
  const ServiceDetailScreen({super.key, required this.item});

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _Extra {
  final double? avgRating;
  final int reviewCount;
  final bool bookingEnabled;
  const _Extra(this.avgRating, this.reviewCount, this.bookingEnabled);
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  final _bookingService = BookingService();
  final _premium = PremiumService();
  late final Future<_Extra> _future = _fetch();

  Petshop get _p => widget.item.petshop;
  PetshopService get _s => widget.item.service;
  MitraTypeInfo get _info => mitraTypeInfo(_p.mitraType);
  bool get _isHotel => _p.mitraType == 'PAW_HOTEL';

  /// Foto layanan yang diunggah Mitra (maksimal 5). Foto toko tidak dipakai
  /// di sini; kalau belum ada, hero menampilkan ikon kategori.
  List<String> get _photos => _s.photoUrls;

  Future<_Extra> _fetch() async {
    double? avg;
    var count = 0;
    try {
      final r = await _bookingService.getPetshopRating(_p.id);
      avg = r.avg;
      count = r.count;
    } catch (_) {}
    final enabled = await _premium.isMitraBookingEnabled(_p.id);
    return _Extra(avg, count, enabled);
  }

  Future<void> _book() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _isHotel
            ? HotelBookingScreen(petshop: _p, service: _s)
            : BookingFormScreen(petshop: _p, service: _s),
      ),
    );
  }

  void _notAvailable() {
    // Catat minat supaya Mitra tahu ada yang mau memesan (hanya angka).
    _premium.logBookingInterest(_p.id, _s.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_info.label} ini belum membuka booking online.'),
      ),
    );
  }

  void _openViewer(List<String> urls, int index) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: SizedBox.expand(
          child: Stack(
            children: [
              PageView.builder(
                controller: PageController(initialPage: index),
                itemCount: urls.length,
                itemBuilder: (_, i) => InteractiveViewer(
                  child: Center(
                    child: Image.network(
                      urls[i],
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white54,
                          size: 48),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.of(ctx).padding.top + 8,
                right: 12,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Halaman langsung tampil dari data katalog; rating dan status booking
    // menyusul setelah dimuat.
    final initial = _Extra(null, 0, widget.item.isPremium ?? true);

    return FutureBuilder<_Extra>(
      future: _future,
      initialData: initial,
      builder: (context, snap) {
        final extra = snap.data ?? initial;
        return Scaffold(
          backgroundColor: AppColors.surface,
          body: _buildBody(context, extra),
          bottomNavigationBar: _buildBottomBar(context, extra),
        );
      },
    );
  }

  // ---------------------------------------------------------------
  // Hero
  // ---------------------------------------------------------------
  Widget _heroFallback() => Container(
        color: _info.soft,
        alignment: Alignment.center,
        child: Icon(_info.icon, size: 72, color: _info.color),
      );

  Widget _buildHero(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final photos = _photos;
    const height = 300.0;
    const sheet = 28.0;

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            // Hero hanya menampilkan foto utama (foto pertama). Foto lainnya
            // ada di bagian "Foto layanan" di bawah harga.
            child: photos.isEmpty
                ? _heroFallback()
                : GestureDetector(
                    onTap: () => _openViewer(photos, 0),
                    child: Image.network(
                      photos.first,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _heroFallback(),
                    ),
                  ),
          ),
          // Gradien atas supaya tombol kembali terbaca.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.35),
                      Colors.black.withValues(alpha: 0.0),
                      Colors.black.withValues(alpha: 0.0),
                      Colors.black.withValues(alpha: 0.25),
                    ],
                    stops: const [0, 0.3, 0.7, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: top + 8,
            left: 16,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 2,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.arrow_back_rounded, size: 22),
                ),
              ),
            ),
          ),
          // Lembar putih melengkung di tepi bawah foto.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: sheet,
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(sheet)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // Isi
  // ---------------------------------------------------------------
  Widget _buildBody(BuildContext context, _Extra extra) {
    final info = _info;
    final hasRoomClass = _isHotel && (_s.roomClass ?? '').isNotEmpty;
    final hasCoords = _p.latitude != null && _p.longitude != null;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildHero(context),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_s.name,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(icon: info.icon, text: info.label, color: info.color),
                  if (hasRoomClass)
                    _Pill(
                      icon: Icons.bed_rounded,
                      text: _s.roomClass!,
                      color: AppColors.mitraHotel,
                    ),
                  if (widget.item.isPremium == true) const PremiumBadge(),
                  if (SchedulePill.shows(widget.item))
                    SchedulePill(item: widget.item),
                  if (extra.avgRating != null)
                    _Pill(
                      icon: Icons.star_rounded,
                      text:
                          '${extra.avgRating!.toStringAsFixed(1)} (${extra.reviewCount})',
                      color: AppColors.warning,
                    ),
                ],
              ),
              const SizedBox(height: 16),

              // ---------- HARGA ----------
              _Card(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Harga',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(fontSize: 12)),
                          const SizedBox(height: 2),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: _s.priceLabel,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                                TextSpan(
                                  text: _isHotel
                                      ? ' / kucing / malam'
                                      : ' / kucing',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_isHotel && _s.durationMinutes != null)
                      _Pill(
                        icon: Icons.timer_outlined,
                        text: '${_s.durationMinutes} menit',
                        color: AppColors.info,
                      ),
                  ],
                ),
              ),

              // ---------- FOTO LAYANAN (selain foto utama) ----------
              if (_photos.length > 1) ...[
                const SizedBox(height: 22),
                Text('Foto layanan',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 2),
                Text('Ketuk foto untuk memperbesar',
                    style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.3,
                  children: [
                    for (var i = 1; i < _photos.length; i++)
                      GestureDetector(
                        onTap: () => _openViewer(_photos, i),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.network(
                            _photos[i],
                            fit: BoxFit.cover,
                            cacheWidth: 700,
                            errorBuilder: (_, __, ___) => Container(
                              color: _info.soft,
                              alignment: Alignment.center,
                              child: Icon(_info.icon, color: _info.color),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              // ---------- INFO KAMAR (hotel) ----------
              if (_isHotel) ...[
                const SizedBox(height: 14),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _InfoRow(
                        icon: Icons.bed_outlined,
                        text: _s.capacity == null
                            ? 'Jumlah kamar belum diatur'
                            : '${_s.capacity} kamar × ${_s.catsPerRoom ?? 1} kucing per kamar',
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.login_rounded,
                        text: 'Check-in ${_s.checkinLabel}',
                      ),
                      const SizedBox(height: 10),
                      _InfoRow(
                        icon: Icons.logout_rounded,
                        text: 'Check-out ${_s.checkoutLabel}',
                      ),
                      if (_s.facilities.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        const Text('Fasilitas',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 13.5)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final f in _s.facilities)
                              _Pill(
                                icon: Icons.check_rounded,
                                text: f,
                                color: AppColors.textSecondary,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              if (!extra.bookingEnabled) ...[
                const SizedBox(height: 14),
                _UnavailableBanner(label: info.label),
              ],
              ..._scheduleNotice(extra),

              // ---------- LOKASI & RUTE ----------
              // Pratinjau peta + jarak + jalur ke toko; ketuk peta untuk
              // membuka peta penuh.
              if (hasCoords) ...[
                const SizedBox(height: 22),
                Text('Lokasi & Rute',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 10),
                RoutePreview(shop: _p),
              ],

              // ---------- TOKO ----------
              const SizedBox(height: 22),
              Text('Disediakan oleh',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              _Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PetshopDetailScreen(petshop: _p),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: CatalogImage(
                          url: _p.displayImageUrl,
                          info: info,
                          width: 56,
                          height: 56,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _p.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14.5),
                            ),
                            if (_p.address != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                _p.address!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontSize: 12),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: AppColors.textSecondary),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Peringatan di halaman detail kalau layanan belum punya jadwal (atau
  /// semuanya penuh), supaya pengguna tahu sebelum menekan Booking.
  List<Widget> _scheduleNotice(_Extra extra) {
    if (_isHotel || !extra.bookingEnabled) return const [];
    final s = CatalogRepository.scheduleOf(_s.id);
    if (s == null || s.available > 0) return const [];
    return [
      const SizedBox(height: 14),
      _ScheduleBanner(full: s.upcoming > 0),
    ];
  }

  // ---------------------------------------------------------------
  // Bar bawah
  // ---------------------------------------------------------------
  Widget _buildBottomBar(BuildContext context, _Extra extra) {
    final enabled = extra.bookingEnabled;

    return Container(
      padding: EdgeInsets.fromLTRB(
          20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_isHotel ? 'Per malam' : 'Harga',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontSize: 11.5)),
              Text(
                _s.priceLabel,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: enabled ? _book : _notAvailable,
              style: ElevatedButton.styleFrom(
                backgroundColor: enabled
                    ? AppColors.primary
                    : AppColors.textSecondary.withValues(alpha: 0.18),
                foregroundColor:
                    enabled ? Colors.white : AppColors.textSecondary,
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    enabled
                        ? Icons.event_available_rounded
                        : Icons.lock_outline_rounded,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      enabled ? 'Booking Sekarang' : 'Booking belum tersedia',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================
// Komponen
// =====================================================================

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  const _Pill({required this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(text,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
      child: child,
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary)),
        ),
      ],
    );
  }
}

/// Keterangan kalau Mitra belum membuka booking online.
class _UnavailableBanner extends StatelessWidget {
  final String label;
  const _UnavailableBanner({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded,
              size: 20, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Booking online belum tersedia',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  '$label ini belum membuka booking lewat aplikasi. '
                  'Harga dan info layanan tetap bisa dilihat.',
                  style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Peringatan: layanan belum punya jadwal tersedia.
class _ScheduleBanner extends StatelessWidget {
  /// true = ada jadwal tapi semuanya penuh; false = belum ada jadwal sama sekali.
  final bool full;
  const _ScheduleBanner({required this.full});

  @override
  Widget build(BuildContext context) {
    final color = full ? AppColors.warning : AppColors.danger;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.event_busy_rounded, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  full ? 'Jadwal sedang penuh' : 'Belum ada jadwal tersedia',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  full
                      ? 'Semua jadwal layanan ini sudah penuh. Coba lagi '
                          'nanti atau cek layanan lain.'
                      : 'Petshop belum membuka jadwal untuk layanan ini, '
                          'jadi booking belum bisa dilakukan.',
                  style: const TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}