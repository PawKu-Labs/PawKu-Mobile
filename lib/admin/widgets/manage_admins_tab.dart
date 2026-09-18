import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/admin/services/admin_service.dart';

/// FR-29: Super Admin dapat menambah, mengedit, atau menonaktifkan
/// akun Admin. Hanya muncul di dashboard Super Admin.
class ManageAdminsTab extends StatefulWidget {
  const ManageAdminsTab({super.key});

  @override
  State<ManageAdminsTab> createState() => _ManageAdminsTabState();
}

class _ManageAdminsTabState extends State<ManageAdminsTab> {
  final _service = AdminService();
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getAdmins();
    });
  }

  Future<void> _openPromoteSheet() async {
    final searchController = TextEditingController();
    List<Map<String, dynamic>> results = [];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Promosikan Jadi Admin',
                  style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Cari akun yang sudah terdaftar (Pemilik Kucing atau Petshop) '
                'buat dijadikan Admin',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Cari username...',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
                onChanged: (v) async {
                  final r = await _service.searchPromotableUsers(v);
                  setSheet(() => results = r);
                },
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          searchController.text.isEmpty
                              ? 'Ketik untuk mencari'
                              : 'Tidak ditemukan',
                          style: Theme.of(ctx).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: results.length,
                        itemBuilder: (context, i) {
                          final u = results[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primarySoft,
                              child: Text(
                                (u['username'] as String?)
                                        ?.substring(0, 1)
                                        .toUpperCase() ??
                                    '?',
                                style: const TextStyle(color: AppColors.primary),
                              ),
                            ),
                            title: Text(u['username'] as String? ?? '-'),
                            subtitle: Text(
                              u['role'] == 'petshop'
                                  ? 'Mitra Petshop'
                                  : 'Pemilik Kucing',
                            ),
                            trailing: TextButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                try {
                                  await _service
                                      .promoteToAdmin(u['id'] as String);
                                  _load();
                                  if (mounted) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(
                                      content: Text(
                                          '${u['username']} sekarang jadi Admin'),
                                    ));
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(SnackBar(
                                      content: Text('Gagal: $e'),
                                    ));
                                  }
                                }
                              },
                              child: const Text('Jadikan Admin'),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDemote(Map<String, dynamic> admin) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Turunkan dari Admin'),
        content: Text(
            '"${admin['username']}" akan kembali jadi Pemilik Kucing biasa, bukan dihapus.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Turunkan')),
        ],
      ),
    );
    if (ok != true) return;
    await _service.demoteAdmin(admin['id'] as String);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openPromoteSheet,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Admin'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Gagal memuat: ${snapshot.error}'));
          }
          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.admin_panel_settings_outlined,
                        size: 56, color: AppColors.dotInactive),
                    const SizedBox(height: 16),
                    Text('Belum ada Admin lain',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Kamu satu-satunya yang punya akses ini.\nTekan tombol + buat menambah.',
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final a = list[i];
                final isSuperAdmin = a['role'] == 'super_admin';
                final isActive = a['is_active'] as bool? ?? true;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      backgroundColor: isActive
                          ? AppColors.primarySoft
                          : AppColors.dotInactive.withValues(alpha: 0.4),
                      child: Icon(
                        isSuperAdmin
                            ? Icons.shield_outlined
                            : Icons.admin_panel_settings_outlined,
                        size: 18,
                        color: isActive
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ),
                    title: Text(a['username'] as String? ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(isSuperAdmin ? 'Super Admin' : 'Admin'),
                    trailing: isSuperAdmin
                        ? null // Super Admin tidak bisa dinonaktifkan/diturunkan dari sini
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Switch(
                                value: isActive,
                                activeThumbColor: AppColors.primary,
                                onChanged: (v) async {
                                  await _service.toggleAdminActive(
                                      a['id'] as String, v);
                                  _load();
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline,
                                    size: 20, color: AppColors.danger),
                                tooltip: 'Turunkan dari Admin',
                                onPressed: () => _confirmDemote(a),
                              ),
                            ],
                          ),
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