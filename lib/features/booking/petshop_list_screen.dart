import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/petshop_detail_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';

/// FR-16: cari petshop
class PetshopListScreen extends StatefulWidget {
  const PetshopListScreen({super.key});

  @override
  State<PetshopListScreen> createState() => _PetshopListScreenState();
}

class _PetshopListScreenState extends State<PetshopListScreen> {
  final _service = BookingService();
  final _premium = PremiumService();
  final _searchController = TextEditingController();
  late Future<List<Petshop>> _future;

  /// Id Mitra yang bisa menerima booking online (pemiliknya premium).
  /// Null = gagal dimuat -> jangan tampilkan label apa pun.
  Set<String>? _enabledIds;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  Future<List<Petshop>> _fetch() async {
    // Dua panggilan jalan bersamaan: daftar petshop + daftar Mitra premium.
    final (shops, enabled) = await (
      _service.searchPetshops(keyword: _searchController.text),
      _premium.getBookingEnabledMitraIds(),
    ).wait;
    _enabledIds = enabled;
    return shops;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Cari Petshop')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Cari nama atau alamat petshop',
                  prefixIcon: Container(
                    margin: const EdgeInsets.all(8),
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                      color: AppColors.primarySoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.search_rounded,
                        size: 18, color: AppColors.primary),
                  ),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            _load();
                          },
                        ),
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Petshop>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                      child: Text('Gagal memuat: ${snapshot.error}'));
                }
                final shops = snapshot.data ?? [];
                if (shops.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.storefront_rounded,
                                size: 40, color: AppColors.primary),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            _searchController.text.isEmpty
                                ? 'Belum ada petshop terdaftar'
                                : 'Petshop tidak ditemukan',
                            style:
                                Theme.of(context).textTheme.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _searchController.text.isEmpty
                                ? 'Petshop baru perlu disetujui admin dulu\nsebelum muncul di sini'
                                : 'Coba kata kunci lain',
                            style: Theme.of(context).textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _load(),
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      8,
                      20,
                      24 + MediaQuery.of(context).padding.bottom,
                    ),
                    itemCount: shops.length,
                    itemBuilder: (context, i) => _PetshopCard(
                      petshop: shops[i],
                      // Gagal memuat daftar premium -> anggap bisa, jangan
                      // menempel label yang bisa salah.
                      bookingEnabled: _enabledIds == null ||
                          _enabledIds!.contains(shops[i].id),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PetshopCard extends StatelessWidget {
  final Petshop petshop;
  final bool bookingEnabled;
  const _PetshopCard({required this.petshop, this.bookingEnabled = true});

  @override
  Widget build(BuildContext context) {
    // Pakai displayImageUrl (logo -> galeri -> photoUrl lama), bukan
    // photoUrl langsung -- petshop yang daftar lewat wizard cuma ngisi
    // logo/galeri, kolom photoUrl-nya selalu kosong.
    final img = petshop.displayImageUrl;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PetshopDetailScreen(petshop: petshop),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(16),
                  image: img != null
                      ? DecorationImage(
                          image: NetworkImage(img),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: img == null
                    ? const Icon(Icons.storefront_rounded,
                        color: AppColors.primary)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(petshop.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 3),
                    if (petshop.address != null)
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded,
                              size: 13, color: AppColors.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              petshop.address!,
                              style: Theme.of(context).textTheme.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    if (!bookingEnabled) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color:
                              AppColors.textSecondary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline_rounded,
                                size: 12, color: AppColors.textSecondary),
                            SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Belum menerima booking online',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.chevron_right_rounded,
                    color: AppColors.primary, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}