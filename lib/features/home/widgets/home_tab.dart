import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/app_network_image.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';
import 'package:pawku/features/health_tracker/health_detail_screen.dart';
import 'package:pawku/features/health_tracker/weight_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_screen.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';
import 'package:pawku/features/booking/petshop_detail_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';
import 'package:pawku/features/catalog/catalog_cards.dart';
import 'package:pawku/features/catalog/catalog_repository.dart';
import 'package:pawku/features/catalog/catalog_screen.dart';
import 'package:pawku/mitra/create_mitra_wizard_screen.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/petshop_gate.dart';
import 'package:pawku/mitra/widgets/mitra_promo_card.dart';
import 'package:pawku/features/home/widgets/home_category_carousel.dart';
import 'package:pawku/features/home/widgets/promo_banner_carousel.dart';

class HomeTab extends StatefulWidget {
  /// Dipanggil saat banner status Mitra diketuk -- HomeScreen memakainya
  /// untuk pindah ke tab Mitra. Kalau null, jatuh ke PetshopGate seperti dulu.
  final VoidCallback? onOpenMitraTab;

  /// Dipanggil saat kategori Mandi diketuk -- pindah ke tab Jadwal.
  final VoidCallback? onOpenScheduleTab;
  const HomeTab({super.key, this.onOpenMitraTab, this.onOpenScheduleTab});

  @override
  State<HomeTab> createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> {
  final _catService = CatService();
  final _healthService = HealthService();
  final _bookingService = BookingService();
  late Future<_HomeData> _dataFuture;
  int _activeCatIndex = 0;

  // Data kesehatan kucing aktif dipisah dari data Beranda lainnya, supaya
  // menggeser kartu kucing hanya memuat ulang data kesehatan (3 query),
  // bukan seluruh Beranda + katalog seperti sebelumnya.
  _Health? _health;
  bool _healthLoading = false;
  int _healthToken = 0;

  @override
  void initState() {
    super.initState();
    _dataFuture = _fetchHomeData();
  }

  /// Dipanggil HomeScreen saat data Mitra berubah dari tab lain, atau saat
  /// koneksi pulih setelah offline.
  /// Memaksa katalog dimuat ulang dari server (abaikan cache).
  void refresh() => _loadData(force: true);

  void _loadData({bool force = false}) {
    if (!mounted) return;
    setState(() {
      _dataFuture = _fetchHomeData(force: force);
    });
  }

  /// Katalog layanan; gagal memuat jangan sampai merusak Beranda.
  Future<List<CatalogService>> _loadCatalog(bool force) async {
    try {
      return await CatalogRepository().load(force: force);
    } catch (_) {
      return const [];
    }
  }

  Future<String> _loadUsername() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return 'Sobat Pawku';
    final profile = await supabase
        .from('profiles')
        .select('username')
        .eq('id', userId)
        .maybeSingle();
    final name = profile?['username'];
    return (name is String && name.isNotEmpty) ? name : 'Sobat Pawku';
  }

  /// Mitra milik akun ini: dipakai untuk pemberitahuan status pendaftaran
  /// dan untuk memilih bentuk ajakan jadi Mitra. Gagal cek Mitra jangan
  /// sampai merusak Beranda.
  Future<List<Petshop>> _loadMitras() async {
    try {
      return await MitraService().getMyMitras();
    } catch (_) {
      return const <Petshop>[];
    }
  }

  Future<_Health> _loadHealth(Cat cat) async {
    final (obesity, vaccine, latest) = await (
      _healthService.calculateObesity(cat),
      _healthService.getUpcomingVaccine(cat.id!),
      _healthService.getLatestWeight(cat.id!),
    ).wait;
    return _Health(
      obesity: obesity,
      upcomingVaccine: vaccine,
      latestWeight: latest,
    );
  }

  /// Muat ulang data kesehatan untuk kucing yang baru dipilih.
  Future<void> _reloadHealth(Cat cat) async {
    final token = ++_healthToken;
    _Health? result;
    try {
      result = await _loadHealth(cat);
    } catch (_) {
      result = null;
    }
    if (!mounted || token != _healthToken) return;
    setState(() {
      _health = result;
      _healthLoading = false;
    });
  }

  Future<_HomeData> _fetchHomeData({bool force = false}) async {
    // Semua panggilan yang tidak saling bergantung jalan bersamaan
    // (dulu satu per satu). Lokasi hanya diambil diam-diam kalau izin
    // sudah pernah diberikan.
    final (username, cats, lastBooking, shops, mitras, catalog, _) = await (
      _loadUsername(),
      _catService.getMyCats(),
      _bookingService.getLatestBooking(),
      _bookingService.searchPetshops(),
      _loadMitras(),
      _loadCatalog(force),
      UserLocation.instance.warmUp(),
    ).wait;

    if (_activeCatIndex >= cats.length) _activeCatIndex = 0;
    if (cats.isEmpty) {
      _health = null;
    } else {
      try {
        _health = await _loadHealth(cats[_activeCatIndex]);
      } catch (_) {
        _health = null;
      }
    }
    _healthLoading = false;
    _healthToken++;

    final hasLocation = UserLocation.instance.hasPosition;
    final picked = _pickCatalog(catalog);

    return _HomeData(
      username: username,
      cats: cats,
      lastBooking: lastBooking,
      // Urut dari yang terdekat hanya kalau lokasi pengguna diketahui.
      petshops: hasLocation ? applyNearby(shops, (s) => s, 0) : shops,
      hasLocation: hasLocation,
      mitras: mitras,
      catalog: catalog,
      featured: picked.featured,
      recommended: picked.recommended,
      hasRatings: picked.hasRatings,
    );
  }

  /// Buka layar lalu muat ulang Beranda (diam-diam) saat kembali.
  Future<void> _go(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    _loadData();
  }

  /// Buka layar tanpa memuat ulang Beranda saat kembali.
  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
  }

  /// Daftar usaha lain: langsung ke wizard (alamat tidak disalin, jam bisa).
  Future<void> _registerAnotherMitra(List<Petshop> mitras) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => CreateMitraWizardScreen(
          prefillFrom: mitras.isEmpty ? null : mitras.first,
          onSubmitted: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
    _loadData(force: true);
  }

  /// Pemberitahuan status pendaftaran Mitra (menunggu / ditolak).
  List<Widget> _buildMitraNotices(List<Petshop> mitras) {
    final notices = mitras
        .where((m) => m.status == 'pending' || m.status == 'rejected')
        .take(3)
        .toList();
    if (notices.isEmpty) return const [];
    return [
      const SizedBox(height: 14),
      for (final m in notices)
        _MitraNoticeBanner(
          mitra: m,
          onTap: widget.onOpenMitraTab ?? () => _go(const PetshopGate()),
        ),
    ];
  }

  /// Katalog ala GoFood, ditaruh di bawah blok kucing dan riwayat.
  /// - "Layanan Pilihan": kartu geser, HANYA layanan yang punya foto
  ///   unggahan Mitra sendiri (bukan foto profil toko). Disembunyikan kalau
  ///   belum ada layanan berfoto.
  /// - "Rekomendasi": rating toko tertinggi dulu, jadi isinya beda dari
  ///   Layanan Pilihan (yang mengutamakan Mitra premium).
  /// Pemilihan & pengurutan dihitung sekali saat data dimuat, bukan setiap
  /// kali layar digambar ulang.
  List<Widget> _buildCatalogSections(_HomeData data) {
    if (data.catalog.isEmpty) return const [];
    final featured = data.featured;
    final recommended = data.recommended;

    return [
      if (featured.isNotEmpty) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 12, 0),
          child: CatalogSectionHeader(
            title: 'Layanan Pilihan',
            subtitle: 'Pilihan layanan dari Mitra PawKu',
            onSeeAll: () => _open(const CatalogScreen()),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          // Tinggi cukup untuk foto + label jadwal tanpa overflow.
          height: 276,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
            itemCount: featured.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) =>
                CatalogFeaturedCard(item: featured[i], onClosed: _loadData),
          ),
        ),
      ],
      Padding(
        padding: EdgeInsets.fromLTRB(20, featured.isNotEmpty ? 8 : 24, 12, 0),
        child: CatalogSectionHeader(
          title: 'Rekomendasi',
          subtitle: data.hasRatings
              ? 'Rating tertinggi dari pelanggan'
              : 'Layanan untuk kucingmu',
          onSeeAll: () => _open(const CatalogScreen()),
        ),
      ),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
            for (final c in recommended)
              CatalogTile(item: c, onClosed: _loadData),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => _open(const CatalogScreen()),
            child: const Text('Lihat semua layanan'),
          ),
        ),
      ),
      const SizedBox(height: 32),
    ];
  }

  /// Aksi kategori yang butuh kucing aktif; kalau belum ada, arahkan tambah kucing.
  void _withCat(Cat? cat, Widget Function(Cat) screen) {
    if (cat == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tambah kucing dulu ya 🐱')),
      );
      _go(const CatListScreen());
      return;
    }
    _go(screen(cat));
  }

  Color _statusColor(ObesityStatus s) {
    switch (s) {
      case ObesityStatus.normal:
        return AppColors.success;
      case ObesityStatus.overweight:
        return AppColors.danger;
      case ObesityStatus.underweight:
        return AppColors.warning;
      case ObesityStatus.unknown:
        return AppColors.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        // Loader penuh hanya saat belum ada data sama sekali. Muat ulang
        // berikutnya berjalan diam-diam: isi Beranda tetap tampil dan posisi
        // gulir tidak melompat ke atas.
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: PawLoader(size: 28));
        }
        if (snapshot.hasError) {
          debugPrint('HOME LOAD ERROR: ${snapshot.error}');
          return _HomeErrorView(
            error: snapshot.error!,
            onRetry: () => _loadData(force: true),
          );
        }
        final data = snapshot.data!;
        final hasCats = data.cats.isNotEmpty;
        final activeCat = hasCats ? data.cats[_activeCatIndex] : null;

        // Data kesehatan kucing aktif.
        final health = _health;
        final loadingHealth = _healthLoading;
        final weight = health?.latestWeight;
        final vaccine = health?.upcomingVaccine;
        final obesity = health?.obesity;
        final daysLeft = vaccine?.daysUntilDue;
        final dueDate = vaccine?.nextDueDate;

        final weightText = loadingHealth
            ? '…'
            : (weight != null ? '${weight.weightKg} kg' : 'Belum ada');

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            _loadData(force: true);
            try {
              await _dataFuture;
            } catch (_) {}
          },
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              PawHeroHeader(
                greeting: 'Hai, ${data.username} 👋',
                subtitle: 'Yuk rawat paw-mu hari ini',
                child: _SearchEntry(
                  onTap: () => _open(const CatalogScreen(autofocus: true)),
                ),
              ),
              PawHomeCategories(
                onShop: () =>
                    _go(const PetshopListScreen(initialType: 'PAW_SHOP')),
                onClinic: () =>
                    _go(const PetshopListScreen(initialType: 'PAW_HEALTH')),
                onGrooming: () =>
                    _go(const PetshopListScreen(initialType: 'PAW_GROOMING')),
                onHotel: () =>
                    _go(const PetshopListScreen(initialType: 'PAW_HOTEL')),
                onBath: widget.onOpenScheduleTab,
                onWeight: () =>
                    _withCat(activeCat, (c) => WeightScreen(cat: c)),
                onBooking: () => _go(const BookingHistoryScreen()),
                onMore: () => _open(const CatalogScreen()),
              ),
              const PromoBannerCarousel(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _buildMitraNotices(data.mitras),
                ),
              ),

              Padding(
                padding: EdgeInsets.fromLTRB(
                    20, 0, 20, data.catalog.isEmpty ? 32 : 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),

                    if (!hasCats)
                      _EmptyCatsCard(
                        onAddCat: () => _go(const CatListScreen()),
                      )
                    else ...[
                      Text('Kucingmu',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      _CatCarousel(
                        cats: data.cats,
                        activeIndex: _activeCatIndex,
                        obesity: obesity,
                        statusColor: _statusColor,
                        onPageChanged: (i) {
                          if (i == _activeCatIndex) return;
                          // Hanya data kesehatan yang dimuat ulang, bukan
                          // seluruh Beranda.
                          setState(() {
                            _activeCatIndex = i;
                            _health = null;
                            _healthLoading = true;
                          });
                          _reloadHealth(data.cats[i]);
                        },
                        onTapCat: (cat) => _go(HealthDetailScreen(cat: cat)),
                      ),
                    ],

                    // Ajakan jadi Mitra, tepat di atas "Hari ini": kartu penuh
                    // untuk yang belum punya Mitra, versi ringkas ("Punya usaha
                    // lain?") untuk yang sudah punya.
                    const SizedBox(height: 20),
                    if (data.mitras.isEmpty)
                      MitraPromoCard(onTap: () => _go(const PetshopGate()))
                    else
                      _MitraPromoStrip(
                        onTap: () => _registerAnotherMitra(data.mitras),
                      ),

                    if (hasCats) ...[
                      const SizedBox(height: 24),
                      Text('Hari ini',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _QuickActionCard(
                              icon: Icons.monitor_weight_outlined,
                              title: 'Update Berat',
                              subtitle: loadingHealth
                                  ? '…'
                                  : (weight != null
                                      ? 'Terakhir ${weight.weightKg} kg'
                                      : 'Belum ada catatan'),
                              color: AppColors.info,
                              colorSoft: AppColors.infoSoft,
                              onTap: () => _go(WeightScreen(cat: activeCat!)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _QuickActionCard(
                              icon: Icons.vaccines_outlined,
                              title: 'Vaksin',
                              subtitle: loadingHealth
                                  ? '…'
                                  : (daysLeft != null
                                      ? '$daysLeft hari lagi'
                                      : 'Belum ada jadwal'),
                              color: AppColors.success,
                              colorSoft: AppColors.successSoft,
                              onTap: () => _go(VaccineScreen(cat: activeCat!)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Text('Kesehatan ${activeCat!.name}',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 10),
                      Card(
                        child: Column(
                          children: [
                            _HealthRow(
                              icon: Icons.monitor_weight_outlined,
                              color: AppColors.info,
                              label: 'Berat badan',
                              value: weightText,
                            ),
                            const Divider(height: 1),
                            _HealthRow(
                              icon: Icons.favorite_border,
                              color: AppColors.primary,
                              label: 'Status kesehatan',
                              value: loadingHealth
                                  ? '…'
                                  : (obesity?.label ?? 'Belum ada'),
                              valueColor: obesity != null
                                  ? _statusColor(obesity.status)
                                  : null,
                            ),
                            const Divider(height: 1),
                            _HealthRow(
                              icon: Icons.edit_calendar_outlined,
                              color: AppColors.success,
                              label: 'Vaksin berikutnya',
                              value: loadingHealth
                                  ? '…'
                                  : (dueDate != null
                                      ? '${dueDate.day}/${dueDate.month}/${dueDate.year}'
                                      : 'Belum ada'),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: () =>
                                      _go(HealthDetailScreen(cat: activeCat)),
                                  child: const Text('Lihat detail kesehatan'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),
                    Text('Aktivitas Terakhir',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    if (data.lastBooking == null)
                      _EmptyStateTile(
                        text: 'Belum ada aktivitas booking',
                        actionLabel: 'Cari Layanan',
                        onAction: () => _open(const CatalogScreen()),
                      )
                    else
                      _LastBookingCard(
                        booking: data.lastBooking!,
                        onTap: () => _go(const BookingHistoryScreen()),
                      ),

                    const SizedBox(height: 24),
                    // "Terdekat" hanya kalau lokasi pengguna diketahui;
                    // kalau tidak, judulnya jujur "Pet center".
                    Text(data.hasLocation ? 'Pet center terdekat' : 'Pet center',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 10),
                    if (data.petshops.isEmpty)
                      const _EmptyStateTile(
                        text: 'Belum ada petshop terdaftar.\n'
                            'Petshop baru perlu disetujui admin dulu.',
                      )
                    else ...[
                      ...data.petshops.take(2).map(
                            (shop) => _PetshopMiniCard(
                              petshop: shop,
                              // Langsung ke halaman detail toko, bukan ke daftar.
                              onTap: () =>
                                  _go(PetshopDetailScreen(petshop: shop)),
                            ),
                          ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: () => _go(const PetshopListScreen()),
                          child: const Text('Temukan petshop lainnya'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // ---------- KATALOG (di bawah blok kucing & riwayat) ----------
              ..._buildCatalogSections(data),
            ],
          ),
        );
      },
    );
  }
}

/// Data kesehatan kucing yang sedang aktif.
class _Health {
  final ObesityResult? obesity;
  final VaccineRecord? upcomingVaccine;
  final WeightLog? latestWeight;

  const _Health({this.obesity, this.upcomingVaccine, this.latestWeight});
}

/// Pilih isi "Layanan Pilihan" dan "Rekomendasi" dari katalog.
/// - featured: hanya layanan yang punya foto unggahan Mitra, maks 10.
/// - recommended: rating tertinggi, lalu jumlah ulasan, lalu Mitra premium,
///   lalu urutan asli (pakai indeks supaya hasilnya selalu stabil), maks 6.
({
  List<CatalogService> featured,
  List<CatalogService> recommended,
  bool hasRatings,
}) _pickCatalog(List<CatalogService> catalog) {
  if (catalog.isEmpty) {
    return (featured: const [], recommended: const [], hasRatings: false);
  }
  final featured = catalog
      .where((c) => c.service.photoUrls.isNotEmpty)
      .take(10)
      .toList();

  final order = List<int>.generate(catalog.length, (i) => i)
    ..sort((a, b) {
      final x = catalog[a];
      final y = catalog[b];
      final ra = x.avgRating ?? -1;
      final rb = y.avgRating ?? -1;
      if (ra != rb) return rb.compareTo(ra);
      if (x.reviewCount != y.reviewCount) {
        return y.reviewCount.compareTo(x.reviewCount);
      }
      final pa = x.isPremium == true ? 1 : 0;
      final pb = y.isPremium == true ? 1 : 0;
      if (pa != pb) return pb.compareTo(pa);
      return a.compareTo(b);
    });
  return (
    featured: featured,
    recommended: [for (final i in order.take(6)) catalog[i]],
    hasRatings: catalog.any((c) => c.avgRating != null),
  );
}

class _HomeData {
  final String username;
  final List<Cat> cats;
  final Booking? lastBooking;
  final List<Petshop> petshops;

  /// true = lokasi pengguna diketahui, jadi [petshops] urut dari terdekat.
  final bool hasLocation;
  final List<Petshop> mitras;
  final List<CatalogService> catalog;
  final List<CatalogService> featured;
  final List<CatalogService> recommended;
  final bool hasRatings;

  _HomeData({
    required this.username,
    required this.cats,
    this.lastBooking,
    this.petshops = const [],
    this.hasLocation = false,
    this.mitras = const [],
    this.catalog = const [],
    this.featured = const [],
    this.recommended = const [],
    this.hasRatings = false,
  });
}

/// Tampilan saat Beranda gagal dimuat: pesan ramah (bukan teks error
/// mentah) + tombol Coba Lagi. Kalau penyebabnya jaringan, pesannya
/// menyebut koneksi; selain itu pesan umum.
class _HomeErrorView extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const _HomeErrorView({required this.error, required this.onRetry});

  static bool _isNetworkError(Object e) {
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('ClientException') ||
        s.contains('Failed host lookup') ||
        s.contains('TimeoutException') ||
        s.contains('Connection closed') ||
        s.contains('Network is unreachable');
  }

  @override
  Widget build(BuildContext context) {
    final network = _isNetworkError(error);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(
                network ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                size: 32,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              network ? 'Tidak dapat terhubung' : 'Gagal memuat Beranda',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              network
                  ? 'Periksa koneksi internet Anda lalu coba lagi.'
                  : 'Terjadi kendala saat memuat data. Silakan coba lagi.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(onPressed: onRetry, child: const Text('Coba Lagi')),
          ],
        ),
      ),
    );
  }
}

/// Kolom cari di header Beranda: hanya pintu masuk, ketuk membuka
/// layar Katalog dengan keyboard langsung terbuka.
class _SearchEntry extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchEntry({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                const Icon(Icons.search_rounded,
                    size: 21, color: AppColors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Cari layanan, klinik, hotel kucing...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontSize: 13.5),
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

/// Pemberitahuan status pendaftaran Mitra di Beranda (hanya info + pintasan).
class _MitraNoticeBanner extends StatelessWidget {
  final Petshop mitra;
  final VoidCallback onTap;
  const _MitraNoticeBanner({required this.mitra, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rejected = mitra.status == 'rejected';
    final color = rejected ? AppColors.danger : AppColors.warning;
    final type = mitraTypeInfo(mitra.mitraType);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: rejected ? AppColors.dangerSoft : AppColors.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    rejected
                        ? Icons.cancel_rounded
                        : Icons.hourglass_top_rounded,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rejected
                            ? 'Pengajuan Mitra ditolak'
                            : 'Pengajuan Mitra sedang diproses',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        rejected
                            ? (mitra.rejectionReason?.trim().isNotEmpty == true
                                ? '${mitra.name} — ${mitra.rejectionReason!.trim()}'
                                : '${mitra.name} — ketuk untuk detail')
                            : '${mitra.name} • ${type.label} — menunggu '
                                'persetujuan Admin',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LastBookingCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onTap;
  const _LastBookingCard({required this.booking, required this.onTap});

  /// Sama dengan warna status di dashboard mitra.
  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.statusPending;
      case 'dikonfirmasi':
        return AppColors.statusConfirmed;
      case 'dilayani':
        return AppColors.statusInService;
      case 'selesai':
        return AppColors.statusDone;
      default:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.primarySoft,
                child: Icon(Icons.receipt_long_outlined,
                    size: 18, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.serviceName ?? 'Layanan',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: AppColors.textPrimary,
                        )),
                    Text(
                      '${booking.petshopName ?? 'Petshop'} • ${booking.catName ?? 'Kucing'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor(booking.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  booking.statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _statusColor(booking.status),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu toko di "Pet center terdekat": foto toko (logo -> galeri), dengan
/// ikon sesuai jenis Mitra hanya sebagai cadangan kalau tidak ada foto.
/// Menampilkan jarak (ketuk untuk peta rute) kalau lokasi pengguna diketahui.
class _PetshopMiniCard extends StatelessWidget {
  final Petshop petshop;
  final VoidCallback onTap;
  const _PetshopMiniCard({required this.petshop, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final info = mitraTypeInfo(petshop.mitraType);
    final img = petshop.displayImageUrl;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: img != null
                      ? AppNetworkImage(
                          url: img,
                          fit: BoxFit.cover,
                          // Tampil 72 px; decode kecil supaya hemat memori.
                          cacheWidth: 220,
                          placeholder: _fallback(info),
                          errorWidget: _fallback(info),
                        )
                      : _fallback(info),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(petshop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
                        )),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: info.soft,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            info.label,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: info.color,
                            ),
                          ),
                        ),
                        DistancePill(shop: petshop),
                      ],
                    ),
                    if (petshop.address != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded,
                              size: 12, color: AppColors.textSecondary),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(petshop.address!,
                                style: Theme.of(context).textTheme.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallback(MitraTypeInfo info) => Container(
        color: info.soft,
        alignment: Alignment.center,
        child: Icon(info.icon, size: 26, color: info.color),
      );
}

// Kartu identitas kucing di Home: ring warna, simbol jantan/betina di
// sebelah nama, pill breed+umur, dan (khusus kucing yang lagi aktif dilihat)
// pill status kesehatan.
class _CatCarousel extends StatefulWidget {
  final List<Cat> cats;
  final int activeIndex;
  final ObesityResult? obesity;
  final Color Function(ObesityStatus) statusColor;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<Cat> onTapCat;

  const _CatCarousel({
    required this.cats,
    required this.activeIndex,
    required this.obesity,
    required this.statusColor,
    required this.onPageChanged,
    required this.onTapCat,
  });

  @override
  State<_CatCarousel> createState() => _CatCarouselState();
}

class _CatCarouselState extends State<_CatCarousel> {
  late final PageController _controller =
      PageController(initialPage: widget.activeIndex);

  /// Warna identitas tiap kucing: sama dengan daftar "Kucing Saya".
  static const _accentColors = [
    AppColors.primary,
    AppColors.info,
    AppColors.success,
    AppColors.warning,
    AppColors.mitraHotel,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 150,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.cats.length,
            onPageChanged: widget.onPageChanged,
            itemBuilder: (context, i) {
              final cat = widget.cats[i];
              final accent = _accentColors[i % _accentColors.length];
              final isFemale = cat.gender == 'betina';
              final showStatus =
                  i == widget.activeIndex && widget.obesity != null;

              return Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                child: GestureDetector(
                  onTap: () => widget.onTapCat(cat),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border:
                          Border.all(color: accent.withValues(alpha: 0.25)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: accent, width: 2.6),
                          ),
                          child: CircleAvatar(
                            radius: 32,
                            backgroundColor: accent.withValues(alpha: 0.15),
                            // Avatar 64 px: decode kecil, bukan foto penuh.
                            backgroundImage: cat.photoUrl != null
                                ? cachedImageProvider(cat.photoUrl!, width: 200)
                                : null,
                            child: cat.photoUrl == null
                                ? Icon(Icons.pets_rounded, color: accent)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      cat.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: AppColors.textPrimary,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    isFemale ? Icons.female : Icons.male,
                                    size: 16,
                                    color: isFemale
                                        ? AppColors.primary
                                        : AppColors.info,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${cat.breed ?? 'Ras tidak diketahui'} • ${cat.ageLabel}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: accent,
                                  ),
                                ),
                              ),
                              if (showStatus) ...[
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(Icons.favorite,
                                        size: 14,
                                        color: widget.statusColor(
                                            widget.obesity!.status)),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        widget.obesity!.label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: widget.statusColor(
                                              widget.obesity!.status),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: accent),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.cats.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.cats.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: widget.activeIndex == i ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: widget.activeIndex == i
                      ? AppColors.primary
                      : AppColors.dotInactive,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyCatsCard extends StatelessWidget {
  final VoidCallback onAddCat;
  const _EmptyCatsCard({required this.onAddCat});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.pets_rounded,
                size: 32, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          Text('Belum ada kucing terdaftar',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            'Tambahkan profil kucing dulu buat mulai\nmemantau kesehatannya',
            style: Theme.of(context).textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
              onPressed: onAddCat, child: const Text('Tambah Kucing')),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color colorSoft;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.colorSoft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: colorSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  )),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final Color? valueColor;

  const _HealthRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color, size: 20),
      title: Text(label,
          style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
      trailing: Text(
        value,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: valueColor ?? AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _EmptyStateTile extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyStateTile({required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(text,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                    onPressed: onAction, child: Text(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Versi ringkas ajakan jadi Mitra untuk pengguna yang SUDAH punya Mitra.
/// Sengaja ditaruh di file ini (bukan di mitra_promo_card.dart) supaya
/// Beranda tidak bergantung pada versi file promo yang terpasang.
class _MitraPromoStrip extends StatelessWidget {
  final VoidCallback onTap;
  const _MitraPromoStrip({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.brown],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(Icons.add_business_rounded,
                      color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Punya usaha lain?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Daftarkan Mitra baru — alamat & jam bisa berbeda.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.arrow_forward_rounded,
                      size: 19, color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}