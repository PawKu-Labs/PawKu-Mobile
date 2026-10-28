import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/catalog/catalog_cards.dart';
import 'package:pawku/features/catalog/catalog_repository.dart';
import 'package:pawku/mitra/mitra_type_style.dart';

/// Katalog semua layanan dari Mitra yang sudah disetujui: cari berdasarkan
/// nama layanan, nama toko, atau alamat, dan saring per kategori. Pencarian
/// dan filter dijalankan di aplikasi dari daftar yang sudah dimuat.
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

  void _reload() {
    setState(() {
      _future = _repo.load();
    });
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
      _typeFilter != 'ALL' || _searchController.text.trim().isNotEmpty;

  List<CatalogService> _apply(List<CatalogService> all) {
    final q = _searchController.text.trim().toLowerCase();
    return all.where((c) {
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
              borderSide:
                  const BorderSide(color: AppColors.primary, width: 1.6),
            ),
            filled: true,
            fillColor: AppColors.surface,
            hintText: 'Cari layanan, toko, atau alamat',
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
                      setState(() {});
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

  /// Dibungkus scroll supaya tidak overflow saat keyboard terbuka.
  Widget _buildEmpty() {
    final String title;
    final String subtitle;
    if (_hasFilters) {
      title = 'Layanan tidak ditemukan';
      subtitle = 'Coba kata kunci atau kategori lain';
    } else {
      title = 'Belum ada layanan di katalog';
      subtitle =
          'Layanan dari Mitra yang sudah disetujui\nakan muncul di sini';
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
              child: const Icon(Icons.search_off_rounded,
                  size: 40, color: AppColors.primary),
            ),
            const SizedBox(height: 18),
            Text(title,
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(subtitle,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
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
          const SizedBox(height: 6),
          _buildCategoryChips(),
          Expanded(
            child: FutureBuilder<List<CatalogService>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: PawLoader(size: 28));
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Gagal memuat: ${snapshot.error}',
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                              onPressed: _reload,
                              child: const Text('Coba lagi')),
                        ],
                      ),
                    ),
                  );
                }
                final items = _apply(snapshot.data ?? []);
                if (items.isEmpty) return _buildEmpty();

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async => _reload(),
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
                    itemBuilder: (context, i) => CatalogTile(item: items[i]),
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