import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/catalog/catalog_cards.dart';
import 'package:pawku/features/catalog/catalog_repository.dart';
import 'package:pawku/features/vets/vet_list_screen.dart'; // BARU
import 'package:pawku/mitra/mitra_type_style.dart';

/// Katalog semua layanan dari Mitra yang sudah disetujui: cari berdasarkan
/// nama layanan, nama toko, atau alamat, saring per kategori, dan saring
/// berdasarkan jarak dari lokasi pengguna (Terdekat / 500 m / 1 km / ...).
/// Pencarian dan filter dijalankan di aplikasi dari daftar yang sudah dimuat.
class CatalogScreen extends StatefulWidget {
  /// Kode kategori (mitras.mitra_type) yang langsung terpilih; null = semua.
  final String? initialType;

  /// true = keyboard langsung terbuka (dipakai kolom cari di Beranda).
  final bool autofocus;

  const CatalogScreen({super.key, this.initialType, this.autofocus = false});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  static const _typeCodes = [
    'PAW_SHOP',
    'PAW_HEALTH',
    'PAW_HOTEL',
    'PAW_GROOMING',
  ];

  final _repo = CatalogRepository();
  final _searchController = TextEditingController();
  late Future<List<CatalogService>> _future;
  late String _typeFilter;

  /// Filter jarak: null = mati, 0 = urut terdekat, >0 = radius (meter).
  int? _nearby;

  /// true = hanya layanan yang siap dibooking (Mitra premium dan, selain
  /// hotel, punya jadwal dengan kuota tersisa).
  bool _onlyReady = false;

  final Map<String, GlobalKey> _chipKeys = {
    for (final c in ['ALL', ..._typeCodes]) c: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    final t = widget.initialType;
    _typeFilter = (t != null && _typeCodes.contains(t)) ? t : 'ALL';
    _future = _repo.load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToChip());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Muat ulang dari server (abaikan cache).
  Future<void> _reload() async {
    if (_nearby != null) {
      await UserLocation.instance.request(force: true);
    }
    if (!mounted) return;
    final f = _repo.load(force: true);
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {}
  }

  void _selectType(String code) {
    setState(() => _typeFilter = code);
    _scrollToChip();
  }

  void _scrollToChip() {
    final ctx = _chipKeys[_typeFilter]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.5,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  String get _title => _typeFilter == 'ALL'
      ? 'Katalog Layanan'
      : mitraTypeInfo(_typeFilter).label;

  bool get _hasFilters =>
      _typeFilter != 'ALL' ||
      _onlyReady ||
      _searchController.text.trim().isNotEmpty;

  /// Saring kategori + kata kunci (tanpa filter jarak).
  List<CatalogService> _apply(List<CatalogService> all) {
    final q = _searchController.text.trim().toLowerCase();
    return all.where((c) {
      if (_onlyReady && !isReadyToBook(c)) return false;
      if (_typeFilter != 'ALL' &&
          mitraTypeInfo(c.petshop.mitraType).code != _typeFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      final haystack = [
        c.service.name,
        c.petshop.name,
        c.petshop.address,
        mitraTypeInfo(c.petshop.mitraType).label,
      ].whereType<String>().join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.brown.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.6,
              ),
            ),
            filled: true,
            fillColor: AppColors.surface,
            hintText: 'Cari layanan, toko, alamat',
            prefixIcon: Container(
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_rounded,
                size: 18,
                color: AppColors.primary,
              ),
            ),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {});
                    },
                  ),
          ),
        ),
      ),
    );
  }

  // BARU: kartu pintu masuk ke katalog dokter hewan.
  Widget _buildVetBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Material(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const VetListScreen())),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.medical_services_outlined,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cari Dokter Hewan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brown,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Lihat dokter terverifikasi dan jadwal praktiknya',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.brown,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _typeChip(String code) {
    final info = mitraTypeInfo(code);
    return CatalogFilterChip(
      key: _chipKeys[code],
      label: info.label,
      icon: info.icon,
      selected: _typeFilter == code,
      onTap: () => _selectType(code),
    );
  }

  Widget _buildCategoryChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Row(
        children: [
          CatalogFilterChip(
            key: _chipKeys['ALL'],
            label: 'Semua',
            icon: Icons.apps_rounded,
            selected: _typeFilter == 'ALL',
            onTap: () => _selectType('ALL'),
          ),
          for (final code in _typeCodes) _typeChip(code),
        ],
      ),
    );
  }

  /// [base] = hasil kategori + kata kunci sebelum filter jarak.
  /// Dibungkus scroll supaya tidak overflow saat keyboard terbuka.
  Widget _buildEmpty(List<CatalogService> base) {
    final String title;
    final String subtitle;
    Widget? action;

    final radius = _nearby;
    if (radius != null && radius > 0 && base.isNotEmpty) {
      final nearest = nearestDistance(base, (c) => c.petshop);
      title = 'Tidak ada layanan dalam ${nearbyRadiusLabel(radius)}';
      if (nearest != null) {
        subtitle =
            'Layanan terdekat ada di '
            '${UserLocation.format(nearest)} dari lokasimu';
        int? next;
        for (final r in kNearbyRadii) {
          if (r > radius && r >= nearest) {
            next = r;
            break;
          }
        }
        action = OutlinedButton(
          onPressed: () => setState(() => _nearby = next ?? 0),
          child: Text(
            next != null
                ? 'Perluas ke ${nearbyRadiusLabel(next)}'
                : 'Urutkan dari yang terdekat',
          ),
        );
      } else {
        subtitle = 'Belum ada Mitra yang menandai lokasinya di peta';
      }
    } else if (_onlyReady && base.isEmpty) {
      title = 'Belum ada layanan siap booking';
      subtitle =
          'Layanan yang jadwalnya kosong atau penuh disembunyikan.\n'
          'Matikan filter "Siap booking" untuk melihat semuanya.';
      action = OutlinedButton(
        onPressed: () => setState(() => _onlyReady = false),
        child: const Text('Tampilkan semua'),
      );
    } else if (_hasFilters) {
      title = 'Layanan tidak ditemukan';
      subtitle = 'Coba kata kunci atau kategori lain';
    } else {
      title = 'Belum ada layanan di katalog';
      subtitle = 'Layanan dari Mitra yang sudah disetujui\nakan muncul di sini';
    }

    return Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 40,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(_title)),
      body: Column(
        children: [
          _buildSearchField(),
          _buildVetBanner(), // BARU
          const SizedBox(height: 6),
          _buildCategoryChips(),
          NearbyFilterBar(
            value: _nearby,
            onChanged: (v) => setState(() => _nearby = v),
            leading: [
              CatalogFilterChip(
                label: 'Siap booking',
                icon: Icons.event_available_rounded,
                selected: _onlyReady,
                onTap: () => setState(() => _onlyReady = !_onlyReady),
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<CatalogService>>(
              future: _future,
              builder: (context, snapshot) {
                // Loader penuh hanya kalau belum ada data sama sekali;
                // muat ulang berikutnya tidak mengosongkan daftar.
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: PawLoader(size: 28));
                }
                if (snapshot.hasError && !snapshot.hasData) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Gagal memuat: ${snapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _reload,
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final base = _apply(snapshot.data ?? []);
                final items = applyNearby(base, (c) => c.petshop, _nearby);
                if (items.isEmpty) return _buildEmpty(base);

                return Column(
                  children: [
                    if (_nearby != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _nearby == 0
                                ? '${items.length} layanan, diurutkan dari yang terdekat'
                                : '${items.length} layanan dalam ${nearbyRadiusLabel(_nearby!)}',
                            style: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                          ),
                        ),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        color: AppColors.primary,
                        onRefresh: _reload,
                        child: ListView.builder(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            10,
                            20,
                            24 + MediaQuery.of(context).padding.bottom,
                          ),
                          itemCount: items.length,
                          itemBuilder: (context, i) =>
                              CatalogTile(item: items[i]),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
