import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_form_screen.dart';

class CatListScreen extends StatefulWidget {
  const CatListScreen({super.key});

  @override
  State<CatListScreen> createState() => _CatListScreenState();
}

class _CatListScreenState extends State<CatListScreen> {
  final _catService = CatService();
  late Future<List<Cat>> _catsFuture;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                    const Icon(
                      Icons.pets,
                      size: 64,
                      color: AppColors.dotInactive,
                    ),
                    const SizedBox(height: 16),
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
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.dotInactive,
                      backgroundImage: cat.photoUrl != null
                          ? NetworkImage(cat.photoUrl!)
                          : null,
                      child: cat.photoUrl == null
                          ? const Icon(Icons.pets, color: AppColors.primary)
                          : null,
                    ),
                    title: Text(
                      cat.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${cat.breed ?? 'Ras tidak diketahui'} • ${cat.ageLabel}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _openForm(cat: cat),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}