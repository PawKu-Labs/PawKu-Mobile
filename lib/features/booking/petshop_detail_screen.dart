import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/booking_form_screen.dart';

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
    return _DetailData(
        services: services, avgRating: rating.avg, reviewCount: rating.count);
  }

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

          return ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              20,
              20,
              20 + MediaQuery.of(context).padding.bottom,
            ),
            children: [
              if (widget.petshop.photoUrl != null)
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(
                        widget.petshop.photoUrl!,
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
              if (widget.petshop.photoUrl != null) const SizedBox(height: 16),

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
                          child: Text(widget.petshop.name,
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
                    if (widget.petshop.address != null) ...[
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
                            child: Text(widget.petshop.address!,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium),
                          ),
                        ],
                      ),
                    ],
                    if (widget.petshop.description != null) ...[
                      const SizedBox(height: 10),
                      Text(widget.petshop.description!,
                          style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),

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
                              petshop: widget.petshop,
                              service: s,
                            ),
                          ),
                        );
                        _load();
                      },
                    ),
                  );
                }),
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
  _DetailData({
    required this.services,
    this.avgRating,
    required this.reviewCount,
  });
}