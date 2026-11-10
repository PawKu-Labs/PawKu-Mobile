import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/booking_form_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';
import 'package:pawku/features/booking/hotel_booking_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

/// FR-17: detail Mitra -- foto, deskripsi, aturan, lokasi, jam operasional,
/// daftar layanan & harga, dan ulasan pelanggan.
class PetshopDetailScreen extends StatefulWidget {
  final Petshop petshop;
  const PetshopDetailScreen({super.key, required this.petshop});

  @override
  State<PetshopDetailScreen> createState() => _PetshopDetailScreenState();
}

class _PetshopDetailScreenState extends State<PetshopDetailScreen> {
  final _service = BookingService();
  final _premium = PremiumService();
  late Future<_DetailData> _future;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  /// Jalankan [fn]; kalau gagal (mis. koneksi terputus sesaat) coba SEKALI
  /// lagi setelah jeda singkat.
  Future<T> _withRetry<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (_) {
      await Future.delayed(const Duration(milliseconds: 500));
      return await fn();
    }
  }

  /// Ubah error teknis jadi kalimat yang bisa dimengerti pengguna.
  String _friendlyError(Object e) {
    final t = e.toString();
    if (t.contains('SocketException') ||
        t.contains('ClientException') ||
        t.contains('HandshakeException') ||
        t.contains('TimeoutException') ||
        t.contains('Connection')) {
      return 'Koneksi ke server terputus.\n'
          'Periksa internet kamu lalu coba lagi.';
    }
    return 'Halaman belum bisa dimuat.\nCoba lagi ya.';
  }

  Future<_DetailData> _fetch() async {
    final id = widget.petshop.id;
    var partial = false;

    /// Data pelengkap (rating, jam, ulasan, status premium): kalau gagal,
    /// halaman tetap tampil tanpa data itu, bukan gagal total. Dulu satu
    /// permintaan yang putus membuat seluruh halaman error.
    Future<T?> optional<T>(Future<T> f) async {
      try {
        return await f;
      } catch (_) {
        partial = true;
        return null;
      }
    }

    // Lima query jalan bersamaan. Hanya daftar layanan yang wajib (dicoba
    // ulang sekali); sisanya boleh kosong kalau gagal.
    final (services, rating, hours, reviews, enabled) = await (
      _withRetry(() => _service.getServices(id)),
      optional(_service.getPetshopRating(id)),
      optional(_service.getOperatingHours(id)),
      optional(_service.getPetshopReviews(id)),
      optional(_premium.isMitraBookingEnabled(id)),
    ).wait;

    return _DetailData(
      services: services,
      avgRating: rating?.avg,
      reviewCount: rating?.count ?? 0,
      hours: hours ?? const [],
      reviews: reviews ?? const [],
      // Status premium gagal dicek -> anggap bisa; kalau memang belum
      // premium, database tetap menolak saat booking.
      bookingEnabled: enabled ?? true,
      partial: partial,
    );
  }

  Future<void> _launch(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gak bisa membuka aplikasi')),
      );
    }
  }

  void _route(double lat, double lng) => _launch(Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng'));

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
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: FutureBuilder<_DetailData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: PawLoader(size: 28));
          }
          if (snapshot.hasError) {
            return SafeArea(
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.wifi_off_rounded,
                                size: 44, color: AppColors.textSecondary),
                            const SizedBox(height: 14),
                            Text(_friendlyError(snapshot.error!),
                                textAlign: TextAlign.center),
                            const SizedBox(height: 14),
                            OutlinedButton(
                                onPressed: _load,
                                child: const Text('Coba lagi')),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }
          return _buildContent(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, _DetailData data) {
    final p = widget.petshop;
    final info = _info;

    final headerImg = p.displayImageUrl;
    // Kalau header sudah memakai foto galeri pertama (tidak ada logo),
    // jangan diulang di baris galeri.
    final galleryToShow = p.logoUrl == null && p.galleryPhotoUrls.isNotEmpty
        ? p.galleryPhotoUrls.skip(1).toList()
        : p.galleryPhotoUrls;
    final viewerUrls = [if (headerImg != null) headerImg, ...galleryToShow];

    final hasDesc = p.description != null && p.description!.trim().isNotEmpty;
    final hasRules = p.rulesText != null && p.rulesText!.trim().isNotEmpty;
    final hasCoords = p.latitude != null && p.longitude != null;
    final today = _todayStatus(data.hours);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ---------- HERO ----------
        _Hero(
          imageUrl: headerImg,
          info: info,
          avgRating: data.avgRating,
          reviewCount: data.reviewCount,
          onBack: () => Navigator.of(context).pop(),
          onTapImage:
              headerImg == null ? null : () => _openViewer(viewerUrls, 0),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 24 + MediaQuery.of(context).padding.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ---------- INFO SEBAGIAN GAGAL DIMUAT ----------
              if (data.partial) ...[
                _PartialBanner(onRetry: _load),
                const SizedBox(height: 12),
              ],

              // ---------- NAMA + STATUS ----------
              Text(p.name,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Pill(
                    icon: info.icon,
                    text: info.label,
                    color: info.color,
                  ),
                  if (today != null)
                    _Pill(
                      icon: Icons.schedule_rounded,
                      text: today.text,
                      color: today.open ? AppColors.success : AppColors.danger,
                    ),
                  _Pill(
                    icon: Icons.star_rounded,
                    text: data.avgRating != null
                        ? '${data.avgRating!.toStringAsFixed(1)} (${data.reviewCount})'
                        : 'Belum ada ulasan',
                    color: AppColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ---------- AKSI CEPAT ----------
              Row(
                children: [
                  if (hasCoords)
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.directions_rounded,
                        label: 'Rute',
                        color: info.color,
                        onTap: () => _route(p.latitude!, p.longitude!),
                      ),
                    ),
                ],
              ),

              // ---------- GALERI ----------
              if (galleryToShow.isNotEmpty) ...[
                const SizedBox(height: 16),
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: galleryToShow.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => GestureDetector(
                      onTap: () => _openViewer(
                          viewerUrls, headerImg != null ? i + 1 : i),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.network(
                          galleryToShow[i],
                          width: 76,
                          height: 76,
                          fit: BoxFit.cover,
                          // Tampil 76 px; decode kecil supaya hemat memori.
                          cacheWidth: 230,
                          errorBuilder: (_, __, ___) => Container(
                            width: 76,
                            height: 76,
                            color:
                                AppColors.dotInactive.withValues(alpha: 0.3),
                            child: const Icon(Icons.broken_image_outlined,
                                size: 18, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],

              // ---------- ATURAN & INFORMASI (pemberitahuan) ----------
              if (hasRules) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.info_rounded,
                              size: 18, color: AppColors.warning),
                          const SizedBox(width: 8),
                          const Text('Aturan & Informasi',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _ExpandableText(text: p.rulesText!.trim()),
                    ],
                  ),
                ),
              ],

              // ---------- TENTANG ----------
              if (hasDesc) ...[
                const SizedBox(height: 20),
                _SectionTitle(
                    icon: Icons.storefront_rounded,
                    color: info.color,
                    text: 'Tentang'),
                const SizedBox(height: 10),
                _Card(child: _ExpandableText(text: p.description!.trim())),
              ],

              // ---------- LOKASI ----------
              if (p.address != null || hasCoords) ...[
                const SizedBox(height: 22),
                _SectionTitle(
                    icon: Icons.map_rounded,
                    color: AppColors.primary,
                    text: 'Lokasi'),
                const SizedBox(height: 10),
                if (p.address != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.location_on_rounded,
                              size: 13, color: AppColors.primary),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(p.address!,
                              style: Theme.of(context).textTheme.bodyMedium),
                        ),
                      ],
                    ),
                  ),
                if (hasCoords)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: LocationMapPicker(
                      readOnly: true,
                      height: 160,
                      initialLat: p.latitude,
                      initialLng: p.longitude,
                    ),
                  ),
              ],

              // ---------- JAM OPERASIONAL ----------
              if (data.hours.isNotEmpty) ...[
                const SizedBox(height: 22),
                _HoursCard(hours: data.hours, today: today),
              ],

              // ---------- LAYANAN ----------
              const SizedBox(height: 22),
              _SectionTitle(
                  icon: Icons.local_offer_rounded,
                  color: AppColors.primary,
                  text: 'Layanan & Harga'),
              const SizedBox(height: 10),
              if (!data.bookingEnabled && data.services.isNotEmpty) ...[
                _BookingUnavailableBanner(label: info.label),
                const SizedBox(height: 10),
              ],
              if (data.services.isEmpty)
                _Card(
                  child: Center(
                    child: Text(
                      '${info.label} ini belum menambahkan layanan',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...data.services.map((s) => _ServiceTile(
                      service: s,
                      info: info,
                      locked: !data.bookingEnabled,
                      onTap: () async {
                        // Mitra belum premium: booking online ditolak
                        // database, jadi jangan biarkan pemilik kucing
                        // mengisi form sia-sia.
                        if (!data.bookingEnabled) {
                          // Catat minat supaya Mitra tahu ada yang mau
                          // memesan (hanya angka, tanpa nama).
                          _premium.logBookingInterest(p.id, s.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${info.label} ini belum membuka booking '
                                'online.',
                              ),
                            ),
                          );
                          return;
                        }
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            // Hotel: booking menginap (tanggal), bukan slot jadwal.
                            builder: (_) => p.mitraType == 'PAW_HOTEL'
                                ? HotelBookingScreen(petshop: p, service: s)
                                : BookingFormScreen(petshop: p, service: s),
                          ),
                        );
                        _load();
                      },
                    )),

              // ---------- ULASAN ----------
              if (data.reviews.isNotEmpty) ...[
                const SizedBox(height: 22),
                _ReviewsSection(
                  reviews: data.reviews,
                  avgRating: data.avgRating,
                  reviewCount: data.reviewCount,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// =====================================================================
// Status buka/tutup hari ini
// =====================================================================

({String text, bool open})? _todayStatus(List<OperatingHour> hours) {
  if (hours.isEmpty) return null;
  final now = ServiceSlot.nowWib;
  final idx = now.weekday - 1; // 0 = Senin
  OperatingHour? h;
  for (final x in hours) {
    if (x.dayOfWeek == idx) h = x;
  }
  if (h == null) return null;
  if (h.isClosed) return (text: 'Tutup hari ini', open: false);
  if (h.is24h) return (text: 'Buka 24 jam', open: true);
  if (h.openTime == null || h.closeTime == null) return null;

  String two(int n) => n.toString().padLeft(2, '0');
  final nowStr = '${two(now.hour)}:${two(now.minute)}:00';
  final isOpen =
      nowStr.compareTo(h.openTime!) >= 0 && nowStr.compareTo(h.closeTime!) < 0;
  return isOpen
      ? (text: 'Buka sampai ${h.closeTime!.substring(0, 5)}', open: true)
      : (text: 'Tutup • buka ${h.openTime!.substring(0, 5)}', open: false);
}

// =====================================================================
// Komponen
// =====================================================================

/// Pemberitahuan kalau sebagian info (rating, jam, ulasan) gagal dimuat.
class _PartialBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const _PartialBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded,
              size: 18, color: AppColors.warning),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Sebagian info (rating, jam, ulasan) belum termuat.',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            child: const Text('Muat ulang',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final String? imageUrl;
  final MitraTypeInfo info;
  final double? avgRating;
  final int reviewCount;
  final VoidCallback onBack;
  final VoidCallback? onTapImage;

  const _Hero({
    required this.imageUrl,
    required this.info,
    required this.avgRating,
    required this.reviewCount,
    required this.onBack,
    required this.onTapImage,
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    const height = 280.0;
    const sheet = 28.0;

    return SizedBox(
      height: height,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: onTapImage,
              child: imageUrl != null
                  ? Image.network(
                      imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _fallback(),
                    )
                  : _fallback(),
            ),
          ),
          // Gradien atas (biar tombol kembali terbaca) dan bawah.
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
                      Colors.black.withValues(alpha: 0.30),
                    ],
                    stops: const [0, 0.3, 0.65, 1],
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
                onTap: onBack,
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(Icons.arrow_back_rounded, size: 22),
                ),
              ),
            ),
          ),
          if (avgRating != null)
            Positioned(
              top: top + 12,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded,
                        size: 16, color: AppColors.warning),
                    const SizedBox(width: 4),
                    Text(
                      '${avgRating!.toStringAsFixed(1)} ($reviewCount)',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700),
                    ),
                  ],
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

  Widget _fallback() => Container(
        color: info.soft,
        alignment: Alignment.center,
        child: Icon(info.icon, size: 72, color: info.color),
      );
}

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

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _SectionTitle(
      {required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.headlineSmall),
      ],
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

/// Teks panjang dipotong 4 baris dengan tombol Selengkapnya.
class _ExpandableText extends StatefulWidget {
  final String text;
  const _ExpandableText({required this.text});

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _expanded = false;
  static const _threshold = 160;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > _threshold;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: Alignment.topCenter,
          child: Text(
            widget.text,
            maxLines: (!long || _expanded) ? null : 4,
            overflow: (!long || _expanded)
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13.5, height: 1.45),
          ),
        ),
        if (long)
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _expanded ? 'Lebih sedikit' : 'Selengkapnya',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _HoursCard extends StatefulWidget {
  final List<OperatingHour> hours;
  final ({String text, bool open})? today;
  const _HoursCard({required this.hours, required this.today});

  @override
  State<_HoursCard> createState() => _HoursCardState();
}

class _HoursCardState extends State<_HoursCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final todayIdx = ServiceSlot.nowWib.weekday - 1;
    final hours = widget.hours;

    Widget row(OperatingHour h, {required bool last}) {
      final isToday = h.dayOfWeek == todayIdx;
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last
            ? null
            : const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppColors.divider, width: 0.6),
                ),
              ),
        child: Row(
          children: [
            Text(
              h.dayName,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
                color: isToday ? AppColors.primary : AppColors.textPrimary,
              ),
            ),
            if (isToday) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Hari ini',
                    style: TextStyle(
                        fontSize: 9.5,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700)),
              ),
            ],
            const Spacer(),
            Text(
              h.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                color:
                    h.isClosed ? AppColors.danger : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    final todayHour = hours.where((h) => h.dayOfWeek == todayIdx).toList();
    final shown = _expanded || todayHour.isEmpty ? hours : todayHour;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle(
            icon: Icons.schedule_rounded,
            color: AppColors.primary,
            text: 'Jam Operasional'),
        const SizedBox(height: 10),
        _Card(
          child: Column(
            children: [
              AnimatedSize(
                duration: const Duration(milliseconds: 200),
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    for (int i = 0; i < shown.length; i++)
                      row(shown[i], last: i == shown.length - 1),
                  ],
                ),
              ),
              if (todayHour.isNotEmpty && hours.length > 1)
                InkWell(
                  onTap: () => setState(() => _expanded = !_expanded),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _expanded ? 'Sembunyikan' : 'Lihat semua hari',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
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
}

class _ServiceTile extends StatelessWidget {
  final PetshopService service;
  final MitraTypeInfo info;
  final VoidCallback onTap;

  /// true = Mitra belum membuka booking online (belum premium): tile tetap
  /// tampil sebagai daftar harga, tapi diberi gembok.
  final bool locked;
  const _ServiceTile({
    required this.service,
    required this.info,
    required this.onTap,
    this.locked = false,
  });

  IconData _icon() {
    final n = service.name.toLowerCase();
    if (n.contains('hotel') || n.contains('inap') || n.contains('titip')) {
      return Icons.hotel_rounded;
    }
    if (n.contains('vaksin')) return Icons.vaccines_rounded;
    if (n.contains('konsul') || n.contains('periksa')) {
      return Icons.medical_services_rounded;
    }
    if (n.contains('mandi') || n.contains('grooming') || n.contains('cukur')) {
      return Icons.bathtub_rounded;
    }
    return info.icon;
  }

  @override
  Widget build(BuildContext context) {
    final color = info.color;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(_icon(), size: 18, color: color),
        ),
        title: Text(service.name,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(
          info.code == 'PAW_HOTEL'
              ? '${service.priceLabel} / malam'
              : service.durationMinutes != null
                  ? '${service.priceLabel} • ${service.durationMinutes} menit'
                  : service.priceLabel,
        ),
        trailing: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: locked
                ? AppColors.textSecondary.withValues(alpha: 0.12)
                : color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(
            locked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
            color: locked ? AppColors.textSecondary : color,
            size: 20,
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

// =====================================================================
// Ulasan: ringkasan, sortir, 4 teratas + dropdown sisanya
// =====================================================================

enum _ReviewSort { newest, oldest, nameAz }

class _ReviewsSection extends StatefulWidget {
  final List<PetshopReview> reviews;
  final double? avgRating;
  final int reviewCount;
  const _ReviewsSection({
    required this.reviews,
    required this.avgRating,
    required this.reviewCount,
  });

  @override
  State<_ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<_ReviewsSection> {
  static const _previewCount = 4;
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  _ReviewSort _sort = _ReviewSort.newest;
  bool _expanded = false;

  String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _name(PetshopReview r) => r.reviewerName ?? 'Pengguna Pawku';

  List<PetshopReview> get _sorted {
    final list = [...widget.reviews];
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    switch (_sort) {
      case _ReviewSort.newest:
        list.sort((a, b) =>
            (b.createdAt ?? epoch).compareTo(a.createdAt ?? epoch));
      case _ReviewSort.oldest:
        list.sort((a, b) =>
            (a.createdAt ?? epoch).compareTo(b.createdAt ?? epoch));
      case _ReviewSort.nameAz:
        list.sort((a, b) =>
            _name(a).toLowerCase().compareTo(_name(b).toLowerCase()));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final all = _sorted;
    final top = all.take(_previewCount).toList();
    final rest = all.skip(_previewCount).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.reviews_rounded,
                size: 18, color: AppColors.primary),
            const SizedBox(width: 6),
            Text('Ulasan Pelanggan',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${widget.reviews.length}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _RatingSummary(
          avg: widget.avgRating,
          count: widget.reviewCount,
          reviews: widget.reviews,
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _sortChip('Terbaru', _ReviewSort.newest),
            _sortChip('Terlama', _ReviewSort.oldest),
            _sortChip('Nama A–Z', _ReviewSort.nameAz),
          ],
        ),
        const SizedBox(height: 12),
        ...top.map(_reviewCard),
        if (rest.isNotEmpty) ...[
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(children: rest.map(_reviewCard).toList())
                : const SizedBox(width: double.infinity),
          ),
          Center(
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.keyboard_arrow_down_rounded),
              ),
              label: Text(_expanded
                  ? 'Tampilkan lebih sedikit'
                  : 'Lihat ${rest.length} ulasan lainnya'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _sortChip(String label, _ReviewSort value) {
    final selected = _sort == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppColors.textSecondary,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: Colors.white,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.dotInactive,
      ),
      onSelected: (_) => setState(() => _sort = value),
    );
  }

  Widget _reviewCard(PetshopReview r) {
    final name = _name(r);
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final hasComment = r.comment != null && r.comment!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.warning.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 17,
                backgroundColor: AppColors.primarySoft,
                child: Text(initial,
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 2),
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < r.rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          size: 15,
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (r.createdAt != null)
                Text(_formatDate(r.createdAt!),
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 11.5)),
            ],
          ),
          if (hasComment) ...[
            const SizedBox(height: 10),
            Text(r.comment!,
                style: const TextStyle(fontSize: 13.5, height: 1.4)),
          ],
          if (r.catName != null || r.serviceName != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.pets_rounded,
                    size: 12, color: AppColors.textSecondary),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    r.catName != null
                        ? 'Kucing yang dilayani: ${r.catName}'
                            '${r.serviceName != null ? ' • ${r.serviceName}' : ''}'
                        : r.serviceName!,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Angka rata-rata besar + sebaran bintang 5..1.
class _RatingSummary extends StatelessWidget {
  final double? avg;
  final int count;
  final List<PetshopReview> reviews;
  const _RatingSummary(
      {required this.avg, required this.count, required this.reviews});

  @override
  Widget build(BuildContext context) {
    final total = reviews.length;
    int countOf(int star) => reviews.where((r) => r.rating == star).length;

    return _Card(
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                avg != null ? avg!.toStringAsFixed(1) : '-',
                style: const TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w800, height: 1),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(5, (i) {
                  final filled = avg != null && i < avg!.round();
                  return Icon(
                    filled ? Icons.star_rounded : Icons.star_border_rounded,
                    size: 16,
                    color: AppColors.warning,
                  );
                }),
              ),
              const SizedBox(height: 4),
              Text('$count ulasan',
                  style: const TextStyle(
                      fontSize: 11.5, color: AppColors.textSecondary)),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                for (int star = 5; star >= 1; star--)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 12,
                          child: Text('$star',
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: total == 0 ? 0 : countOf(star) / total,
                              minHeight: 6,
                              backgroundColor:
                                  AppColors.dotInactive.withValues(alpha: 0.4),
                              valueColor: const AlwaysStoppedAnimation(
                                  AppColors.warning),
                            ),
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
}

class _DetailData {
  final List<PetshopService> services;
  final double? avgRating;
  final int reviewCount;
  final List<OperatingHour> hours;
  final List<PetshopReview> reviews;

  /// false = pemilik Mitra belum premium, booking online belum bisa dipakai.
  final bool bookingEnabled;

  /// true = sebagian data pelengkap (rating, jam, ulasan, status premium)
  /// gagal dimuat; halaman tetap tampil dengan pilihan "Muat ulang".
  final bool partial;
  _DetailData({
    required this.services,
    this.avgRating,
    required this.reviewCount,
    required this.hours,
    required this.reviews,
    this.bookingEnabled = true,
    this.partial = false,
  });
}

/// Keterangan di atas daftar layanan kalau Mitra belum membuka booking online.
class _BookingUnavailableBanner extends StatelessWidget {
  final String label;
  const _BookingUnavailableBanner({required this.label});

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
                  'Daftar layanan dan harga tetap bisa dilihat.',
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