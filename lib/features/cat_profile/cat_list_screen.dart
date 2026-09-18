import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_form_screen.dart';
import 'package:pawku/features/health_tracker/health_detail_screen.dart';

class CatListScreen extends StatefulWidget {
  const CatListScreen({super.key});

  @override
  State<CatListScreen> createState() => _CatListScreenState();
}

class _CatListScreenState extends State<CatListScreen> {
  final _catService = CatService();
  late Future<List<Cat>> _catsFuture;

  static const _accentColors = [
    AppColors.weightAccent,
    AppColors.bathing,
    AppColors.vaccine,
    AppColors.petshop,
    AppColors.pregnancy,
    AppColors.booking,
  ];

  @override
  void initState() {
    super.initState();
    _loadCats();
  }

  void _loadCats() {
    setState(() {
      _catsFuture = _catService.getMyCats();
    });
  }

  Future<void> _openForm({Cat? cat}) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CatFormScreen(existingCat: cat)),
    );
    if (result == true) _loadCats();
  }

  Future<void> _openProfile(Cat cat) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => HealthDetailScreen(cat: cat)),
    );
    _loadCats();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Kucing Saya')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => _openForm(),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: FutureBuilder<List<Cat>>(
        future: _catsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Gagal memuat data: ${snapshot.error}'),
            );
          }
          final cats = snapshot.data ?? [];
          if (cats.isEmpty) {
            return Center(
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
                      onPressed: () => _openForm(),
                      child: const Text('Tambah Kucing'),
                    ),
                  ],
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _loadCats(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: cats.length,
              itemBuilder: (context, index) {
                final cat = cats[index];
                final accent = _accentColors[index % _accentColors.length];
                return _CatCard(
                  cat: cat,
                  accent: accent,
                  onTap: () => _openProfile(cat),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _CatCard extends StatelessWidget {
  final Cat cat;
  final Color accent;
  final VoidCallback onTap;

  const _CatCard({required this.cat, required this.accent, required this.onTap});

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
                            fontWeight: FontWeight.bold, fontSize: 16),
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