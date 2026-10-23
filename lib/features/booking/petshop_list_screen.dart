import 'dart:async';

import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/petshop_detail_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// FR-16: cari petshop, dengan filter kategori (Paw Shop, Paw Clinic,
/// Paw Hotel, Paw Grooming). Pencarian nama/alamat jalan di server, filter
/// kategori dilakukan di aplikasi dari daftar yang sudah dimuat.
///
/// Kalau [initialType] diisi (mis. dari tab Layanan), layar langsung terbuka
/// dengan kategori itu terpilih dan terkunci (chip kategori disembunyikan).
class PetshopListScreen extends StatefulWidget {
  /// Kode kategori (mitras.mitra_type) yang langsung dipilih, mis.
  /// 'PAW_HEALTH'. Null atau kode tak dikenal = tampilkan semua.
  final String? initialType;

  const PetshopListScreen({super.key, this.initialType});

  @override
  State<PetshopListScreen> createState() => _PetshopListScreenState();
}

class _PetshopListScreenState extends State<PetshopListScreen> {
  /// Kode kategori sesuai kolom mitras.mitra_type.
  static const _typeCodes = [
    'PAW_SHOP',
    'PAW_HEALTH',
    'PAW_HOTEL',
    'PAW_GROOMING',
  ];

  final _service = BookingService();
  final _premium = PremiumService();
  final _searchController = TextEditingController();
  late Future<List<Petshop>> _future;
  Timer? _debounce;

  /// 'ALL' atau salah satu kode di [_typeCodes].
  late String _typeFilter;

  /// Kunci tiap chip, dipakai untuk menggulung chip terpilih ke tengah layar
  /// (penting kalau kategori awal ada di sisi kanan, mis. Paw Grooming).
  final Map<String, GlobalKey> _chipKeys = {
    for (final c in ['ALL', ..._typeCodes]) c: GlobalKey(),
  };

  /// Id Mitra yang bisa menerima booking online (pemiliknya premium).
  /// Null = gagal dimuat -> jangan tampilkan label apa pun.
  Set<String>? _enabledIds;

  /// True kalau layar dibuka dari kategori tertentu (Layanan/Menu).
  /// Chip disembunyikan dan filter tidak bisa diganti.
  bool get _locked =>
      widget.initialType != null && _typeCodes.contains(widget.initialType);

  @override
  void initState() {
    super.initState();
    final t = widget.initialType;
    _typeFilter = (t != null && _typeCodes.contains(t)) ? t : 'ALL';
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToChip());
  }

  @override
  void dispose() {
    _debounce?.cancel();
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

  /// Cari otomatis setelah user berhenti mengetik sebentar.
  void _onSearchChanged(String _) {
    setState(() {}); // munculkan/sembunyikan tombol hapus
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _load);
  }

  void _selectType(String code) {
    setState(() => _typeFilter = code);
    _scrollToChip();
  }

  /// Gulung barisan chip supaya chip terpilih terlihat di tengah.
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

  List<Petshop> _applyTypeFilter(List<Petshop> shops) {
    if (_typeFilter == 'ALL') return shops;
    return shops
        .where((s) => mitraTypeInfo(s.mitraType).code == _typeFilter)
        .toList();
  }

  /// Judul layar mengikuti kategori yang sedang dipilih.
  String get _title =>
      _typeFilter == 'ALL' ? 'Cari Petshop' : mitraTypeInfo(_typeFilter).label;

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
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          onSubmitted: (_) {
            _debounce?.cancel();
            _load();
          },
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
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.6),
            ),
            filled: true,
            fillColor: AppColors.surface,
            hintText: 'Cari nama atau alamat',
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
                      _debounce?.cancel();
                      _load();
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Widget _typeChip(String code) {
    final info = mitraTypeInfo(code);
    return _FilterChip(
      key: _chipKeys[code],
      label: info.label,
      icon: info.icon,
      selected: _typeFilter == code,
      onTap: () => _selectType(code),
    );
  }

  Widget _buildCategoryChips() {
    // SingleChildScrollView + Row (bukan ListView) supaya semua chip
    // langsung terbangun dan bisa digulung ke tengah lewat GlobalKey.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
      child: Row(
        children: [
          _FilterChip(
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

  Widget _buildEmpty() {
    final searching = _searchController.text.isNotEmpty;
    final filtering = _typeFilter != 'ALL';
    final typeLabel =
        filtering ? mitraTypeInfo(_typeFilter).label : 'petshop';

    final String title;
    final String subtitle;
    if (searching) {
      title = filtering
          ? '$typeLabel tidak ditemukan'
          : 'Petshop tidak ditemukan';
      subtitle = 'Coba kata kunci atau kategori lain';
    } else if (filtering) {
      title = 'Belum ada $typeLabel';
      subtitle =
          'Mitra baru perlu disetujui admin dulu\nsebelum muncul di sini';
    } else {
      title = 'Belum ada petshop terdaftar';
      subtitle =
          'Petshop baru perlu disetujui admin dulu\nsebelum muncul di sini';
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                color: AppColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.storefront_rounded,
                  size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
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
            if (filtering && !_locked) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () => _selectType('ALL'),
                child: const Text('Tampilkan semua'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_title),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Column(
        children: [
          _buildSearchField(),
          const SizedBox(height: 6),
          if (!_locked) _buildCategoryChips(),
          Expanded(
            child: FutureBuilder<List<Petshop>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: PawLoader(size: 28));
                }
                if (snapshot.hasError) {
                  return Center(
                      child: Text('Gagal memuat: ${snapshot.error}'));
                }
                final shops = _applyTypeFilter(snapshot.data ?? []);
                if (shops.isEmpty) return _buildEmpty();

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async => _load(),
                  child: ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      10,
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

/// Chip filter kategori: oranye saat dipilih, putih saat tidak.
class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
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
    final info = mitraTypeInfo(petshop.mitraType);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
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
                    color: info.soft,
                    borderRadius: BorderRadius.circular(16),
                    image: img != null
                        ? DecorationImage(
                            image: NetworkImage(img),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: img == null
                      ? Icon(info.icon, color: info.color, size: 26)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        petshop.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          // Jenis mitra
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: info.soft,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(info.icon, size: 12, color: info.color),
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
                          ),
                          if (!bookingEnabled)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.dotInactive
                                    .withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.lock_outline_rounded,
                                      size: 12,
                                      color: AppColors.textSecondary),
                                  SizedBox(width: 4),
                                  // Flexible + ellipsis supaya tidak
                                  // overflow di layar sempit.
                                  Flexible(
                                    child: Text(
                                      'Booking belum aktif',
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
                      ),
                      if (petshop.address != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(Icons.location_on_rounded,
                                  size: 13, color: AppColors.textSecondary),
                            ),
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
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: const BoxDecoration(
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
      ),
    );
  }
}