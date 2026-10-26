import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_form_screen.dart';
import 'package:pawku/features/cat_profile/cat_limit_sheet.dart';
import 'package:pawku/features/premium/owner_premium_upgrade_screen.dart';
import 'package:pawku/features/health_tracker/health_detail_screen.dart';

class CatListScreen extends StatefulWidget {
  const CatListScreen({super.key});

  @override
  State<CatListScreen> createState() => _CatListScreenState();
}

class _CatListScreenState extends State<CatListScreen> {
  final _catService = CatService();

  // Data disimpan di state (bukan FutureBuilder) supaya saat dimuat ulang
  // daftar lama tetap tampil, tanpa spinner penuh layar yang berkedip.
  List<Cat>? _cats;
  CatQuota? _quota;
  Object? _error;

  /// Warna identitas tiap kucing (bergantian), semuanya dari palet tema.
  static const _accentColors = [
    AppColors.primary,
    AppColors.info,
    AppColors.success,
    AppColors.warning,
    AppColors.mitraHotel,
  ];

  @override
  void initState() {
    super.initState();
    _loadCats();
    CatService.catsVersion.addListener(_onCatsChanged);
  }

  @override
  void dispose() {
    CatService.catsVersion.removeListener(_onCatsChanged);
    super.dispose();
  }

  void _onCatsChanged() {
    if (mounted) _loadCats();
  }

  Future<void> _loadCats() async {
    final catsFuture = _catService.getMyCats();
    final quotaFuture = _catService.getQuota();
    try {
      final cats = await catsFuture;
      final quota = await quotaFuture;
      if (!mounted) return;
      setState(() {
        _cats = cats;
        _quota = quota;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
    }
  }

  Future<void> _addCat() async {
    // Ambil kuota terbaru; kalau gagal pakai yang tersimpan. Penjaga
    // sebenarnya tetap di database.
    final quota = await _catService.getQuota() ?? _quota;
    if (!mounted) return;
    if (quota != null && !quota.canAdd) {
      final upgrade = await showCatLimitSheet(context, limit: quota.limit ?? 2);
      if (upgrade && mounted) await _openUpgrade();
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const CatFormScreen()),
    );
    // Tidak perlu reload manual: CatService.catsVersion sudah memicunya.
  }

  Future<void> _openUpgrade() async {
    final changed = await showOwnerPremiumOffer(context);
    if (changed == true && mounted) _loadCats();
  }

  Future<void> _openProfile(Cat cat) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HealthDetailScreen(cat: cat)),
    );
    // Kembali dari halaman detail (mungkin habis edit / hapus): segarkan daftar.
    if (mounted) _loadCats();
  }

  Widget _buildEmpty() {
    return PawRefresh(
      onRefresh: _loadCats,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.6,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: const BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.pets_rounded,
                        size: 46,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Belum ada kucing',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Yuk tambahkan profil kucing pertamamu',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _addCat,
                      child: const Text('Tambah Kucing'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final cats = _cats;
    if (cats == null) {
      if (_error != null) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Gagal memuat data: $_error',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _loadCats,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        );
      }
      return const Center(child: PawLoader(size: 26));
    }

    if (cats.isEmpty) return _buildEmpty();

    final quota = _quota;
    final hasBanner = quota != null;

    return PawRefresh(
      onRefresh: _loadCats,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: cats.length + (hasBanner ? 1 : 0),
        itemBuilder: (context, index) {
          if (hasBanner && index == 0) {
            return _QuotaBanner(quota: quota, onTapFull: _openUpgrade);
          }
          final i = hasBanner ? index - 1 : index;
          final cat = cats[i];
          final accent = _accentColors[i % _accentColors.length];
          return _CatCard(
            key: ValueKey(cat.id),
            cat: cat,
            accent: accent,
            onTap: () => _openProfile(cat),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Kucing Saya')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: _addCat,
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _buildBody(),
    );
  }
}

/// Ringkasan kuota: "1/2 kucing" untuk free, atau status premium.
/// Premium memakai emas (sama dengan kartu langganan di Profil), batas
/// tercapai memakai oranye supaya mengajak upgrade.
class _QuotaBanner extends StatelessWidget {
  final CatQuota quota;
  final VoidCallback onTapFull;

  const _QuotaBanner({required this.quota, required this.onTapFull});

  @override
  Widget build(BuildContext context) {
    final limit = quota.limit;
    final full = !quota.canAdd;
    final color = quota.premium
        ? AppColors.warning
        : (full ? AppColors.primary : AppColors.textSecondary);

    final String title;
    final String subtitle;
    if (quota.premium || limit == null) {
      title = 'Premium aktif';
      subtitle = 'Tambah kucing tanpa batas';
    } else if (full) {
      title = '${quota.count}/$limit kucing';
      subtitle = 'Batas akun gratis tercapai. Upgrade untuk menambah.';
    } else {
      title = '${quota.count}/$limit kucing';
      subtitle = 'Akun gratis';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            quota.premium
                ? Icons.workspace_premium_rounded
                : Icons.pets_rounded,
            color: color,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: quota.premium ? AppColors.textPrimary : color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          if (full && !quota.premium)
            TextButton(onPressed: onTapFull, child: const Text('Upgrade')),
        ],
      ),
    );
  }
}

class _CatCard extends StatelessWidget {
  final Cat cat;
  final Color accent;
  final VoidCallback onTap;

  const _CatCard({
    super.key,
    required this.cat,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.divider),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: accent, width: 2.4),
                  ),
                  child: CircleAvatar(
                    radius: 30,
                    backgroundColor: accent.withValues(alpha: 0.15),
                    backgroundImage: cat.photoUrl != null
                        ? NetworkImage(cat.photoUrl!)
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
                      Text(
                        cat.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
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
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}