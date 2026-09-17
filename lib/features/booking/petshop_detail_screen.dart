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
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.petshop.photoUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(
                    widget.petshop.photoUrl!,
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              if (widget.petshop.photoUrl != null) const SizedBox(height: 16),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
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
                                const Icon(Icons.star,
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
                            const Icon(Icons.location_on_outlined,
                                size: 16, color: AppColors.textSecondary),
                            const SizedBox(width: 6),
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
              ),
              const SizedBox(height: 22),

              Text('Layanan & Harga',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (data.services.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Petshop ini belum menambahkan layanan',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                )
              else
                ...data.services.map(
                  (s) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(Icons.content_cut,
                            size: 18, color: AppColors.primary),
                      ),
                      title: Text(s.name,
                          style:
                              const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        s.durationMinutes != null
                            ? '${s.priceLabel} • ${s.durationMinutes} menit'
                            : s.priceLabel,
                      ),
                      trailing: const Icon(Icons.chevron_right),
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
                  ),
                ),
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