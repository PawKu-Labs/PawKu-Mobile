import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/booking_form_screen.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

/// FR-17: daftar layanan & harga sebuah petshop
class PetshopDetailScreen extends StatefulWidget {
  final Petshop petshop;
  const PetshopDetailScreen({super.key, required this.petshop});

  @override
  State<PetshopDetailScreen> createState() => _PetshopDetailScreenState();
}

class _PetshopDetailScreenState extends State<PetshopDetailScreen> {
  final _service = BookingService();
  late Future<_DetailData> _future;

  static const _iconColors = [
    AppColors.primary,
    AppColors.success,
    AppColors.warning,
    AppColors.pregnancy,
  ];

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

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

  Future<_DetailData> _fetch() async {
    final services = await _service.getServices(widget.petshop.id);
    final rating = await _service.getPetshopRating(widget.petshop.id);
    final hours = await _service.getOperatingHours(widget.petshop.id);
    final reviews = await _service.getPetshopReviews(widget.petshop.id);
    return _DetailData(
      services: services,
      avgRating: rating.avg,
      reviewCount: rating.count,
      hours: hours,
      reviews: reviews,
    );
  }

  String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _normalizePhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.startsWith('+')) digits = digits.substring(1);
    if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
    return digits;
  }

  Future<void> _launch(Uri uri) async {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gak bisa membuka aplikasi')),
      );
    }
  }

  void _call(String phone) => _launch(Uri.parse('tel:$phone'));
  void _whatsapp(String phone) =>
      _launch(Uri.parse('https://wa.me/${_normalizePhone(phone)}'));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: Text(widget.petshop.name)),
      body: FutureBuilder<_DetailData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final data = snapshot.data!;
          final p = widget.petshop;

          // Pakai displayImageUrl (logo -> galeri -> photoUrl lama),
          // bukan photoUrl langsung -- petshop dari wizard cuma ngisi
          // logo/galeri, kolom photoUrl lama selalu kosong.
          final headerImg = p.displayImageUrl;
          // Kalau header udah pakai foto galeri pertama (karena gak ada
          // logo), jangan diulang lagi di baris galeri di bawah.
          final galleryToShow = p.logoUrl == null && p.galleryPhotoUrls.isNotEmpty
              ? p.galleryPhotoUrls.skip(1).toList()
              : p.galleryPhotoUrls;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              if (headerImg != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(
                        headerImg,
                        height: 170,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        height: 70,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(20)),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.0),
                              Colors.black.withValues(alpha: 0.45),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (data.avgRating != null)
                      Positioned(
                        right: 12,
                        top: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 16, color: AppColors.warning),
                              const SizedBox(width: 4),
                              Text(
                                '${data.avgRating!.toStringAsFixed(1)} (${data.reviewCount})',
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              if (headerImg != null) const SizedBox(height: 16),

              // Galeri foto tambahan (selain yang udah dipajang di header)
              if (galleryToShow.isNotEmpty) ...[
                SizedBox(
                  height: 72,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: galleryToShow.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        galleryToShow[i],
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 72,
                          height: 72,
                          color: AppColors.dotInactive.withValues(alpha: 0.3),
                          child: const Icon(Icons.broken_image_outlined,
                              size: 18, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(p.name,
                              style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold)),
                        ),
                        if (data.avgRating != null)
                          Row(
                            children: [
                              const Icon(Icons.star_rounded,
                                  size: 16, color: AppColors.warning),
                              const SizedBox(width: 4),
                              Text(
                                '${data.avgRating!.toStringAsFixed(1)} (${data.reviewCount})',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          )
                        else
                          Text('Belum ada ulasan',
                              style:
                                  Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                    if (p.address != null) ...[
                      const SizedBox(height: 10),
                      Row(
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
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium),
                          ),
                        ],
                      ),
                    ],
                    if (p.description != null) ...[
                      const SizedBox(height: 10),
                      Text(p.description!,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                    if (p.phoneNumber != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _call(p.phoneNumber!),
                              icon: const Icon(Icons.call_rounded, size: 16),
                              label: const Text('Telepon'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.primary,
                                side: const BorderSide(
                                    color: AppColors.primary),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () => _whatsapp(p.phoneNumber!),
                              icon: const Icon(Icons.chat_rounded, size: 16),
                              label: const Text('WhatsApp'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF25D366),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // ---- Lokasi (peta, buka rute Google Maps) ----
              if (p.latitude != null && p.longitude != null) ...[
                Row(
                  children: [
                    const Icon(Icons.map_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('Lokasi',
                        style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: LocationMapPicker(
                    readOnly: true,
                    height: 160,
                    initialLat: p.latitude,
                    initialLng: p.longitude,
                  ),
                ),
                const SizedBox(height: 22),
              ],

              // ---- Jam Operasional ----
              if (data.hours.isNotEmpty) ...[
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('Jam Operasional',
                        style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: List.generate(data.hours.length, (i) {
                      final h = data.hours[i];
                      // weekday: 1=Senin .. 7=Minggu, dayOfWeek: 0=Senin..6=Minggu
                      final isToday =
                          h.dayOfWeek == DateTime.now().weekday - 1;
                      return Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: i < data.hours.length - 1
                            ? const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                      color: AppColors.divider, width: 0.6),
                                ),
                              )
                            : null,
                        child: Row(
                          children: [
                            Text(
                              h.dayName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isToday
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: isToday
                                    ? AppColors.primary
                                    : AppColors.textPrimary,
                              ),
                            ),
                            if (isToday) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1),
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
                                fontWeight: isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: h.isClosed
                                    ? AppColors.danger
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 22),
              ],

              Row(
                children: [
                  const Icon(Icons.local_offer_rounded,
                      size: 18, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Text('Layanan & Harga',
                      style: Theme.of(context).textTheme.headlineSmall),
                ],
              ),
              const SizedBox(height: 10),
              if (data.services.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.dotInactive),
                  ),
                  child: Center(
                    child: Text(
                      'Petshop ini belum menambahkan layanan',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                ...data.services.asMap().entries.map((entry) {
                  final i = entry.key;
                  final s = entry.value;
                  final color = _iconColors[i % _iconColors.length];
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
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.14),
                        child: Icon(Icons.content_cut_rounded,
                            size: 18, color: color),
                      ),
                      title: Text(s.name,
                          style:
                              const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        s.durationMinutes != null
                            ? '${s.priceLabel} • ${s.durationMinutes} menit'
                            : s.priceLabel,
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.chevron_right_rounded,
                            color: color, size: 20),
                      ),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookingFormScreen(
                              petshop: p,
                              service: s,
                            ),
                          ),
                        );
                        _load();
                      },
                    ),
                  );
                }),

              // ---- Ulasan Pelanggan (FR-22 sisi tampilan) ----
              if (data.reviews.isNotEmpty) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    const Icon(Icons.reviews_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text('Ulasan Pelanggan',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${data.reviews.length}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ...data.reviews.map((r) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(16),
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
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < r.rating
                                      ? Icons.star_rounded
                                      : Icons.star_border_rounded,
                                  size: 16,
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (r.createdAt != null)
                              Text(
                                _formatDate(r.createdAt!),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontSize: 11.5),
                              ),
                          ],
                        ),
                        if (r.comment != null &&
                            r.comment!.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            r.comment!,
                            style: const TextStyle(
                                fontSize: 13.5, height: 1.4),
                          ),
                        ],
                        if (r.catName != null || r.serviceName != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.pets_rounded,
                                  size: 12, color: AppColors.textSecondary),
                              const SizedBox(width: 4),
                              Text(
                                [
                                  if (r.catName != null) r.catName,
                                  if (r.serviceName != null) r.serviceName,
                                ].join(' • '),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  );
                }),
              ],
            ],
          );
        },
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
  _DetailData({
    required this.services,
    this.avgRating,
    required this.reviewCount,
    required this.hours,
    required this.reviews,
  });
}