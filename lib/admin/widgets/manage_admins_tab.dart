import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/admin/services/admin_service.dart';

/// FR-29: Super Admin dapat membuat, menonaktifkan, memblokir, atau
/// menghapus akun Admin. Hanya muncul di dashboard Super Admin.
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

  Future<void> _openCreateSheet() async {
    final formKey = GlobalKey<FormState>();
    final usernameController = TextEditingController();
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    bool isSaving = false;
    String? errorText;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 22,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.dotInactive,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: const BoxDecoration(
                          color: AppColors.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.person_add_alt_1_rounded,
                            color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Text('Buat Admin Baru',
                          style: Theme.of(ctx).textTheme.headlineSmall),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Akun langsung aktif, kasih tahu password ini ke '
                    'admin-nya buat login pertama kali',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: usernameController,
                    decoration: const InputDecoration(labelText: 'Username'),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Username wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Email wajib diisi';
                      }
                      if (!v.contains('@') || !v.contains('.')) {
                        return 'Format email tidak valid';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Password Sementara',
                      helperText: 'Minimal 6 karakter',
                    ),
                    validator: (v) => (v == null || v.length < 6)
                        ? 'Minimal 6 karakter'
                        : null,
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Text(errorText!,
                        style: const TextStyle(
                            color: AppColors.danger, fontSize: 12.5)),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheet(() {
                                isSaving = true;
                                errorText = null;
                              });
                              try {
                                await _service.createAdmin(
                                  email: emailController.text.trim(),
                                  password: passwordController.text,
                                  username: usernameController.text.trim(),
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                _load();
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Admin "${usernameController.text.trim()}" berhasil dibuat'),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setSheet(() {
                                  isSaving = false;
                                  errorText = e.toString().replaceFirst(
                                      'Exception: ', '');
                                });
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Buat Akun Admin'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed:
                        isSaving ? null : () => Navigator.pop(ctx),
                    child: const Text('Batal'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmBlock(Map<String, dynamic> admin) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Blokir Akun'),
        content: Text(
          '"${admin['username']}" gak akan bisa login sama sekali sampai '
          'kamu buka blokirnya lagi. Dia bakal lihat pemberitahuan akunnya '
          'diblokir waktu coba masuk.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Blokir', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.blockAdmin(admin['id'] as String);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  Future<void> _unblock(Map<String, dynamic> admin) async {
    try {
      await _service.unblockAdmin(admin['id'] as String);
      _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"${admin['username']}" bisa login lagi')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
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

  Future<void> _confirmDelete(Map<String, dynamic> admin) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Permanen'),
        content: Text(
          '"${admin['username']}" akan DIHAPUS PERMANEN beserta akun '
          'login-nya. Tindakan ini tidak bisa dibatalkan.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Permanen',
                style:
                    TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.deleteAdminPermanently(admin['id'] as String);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateSheet,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Buat Admin'),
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
                    Container(
                      width: 96,
                      height: 96,
                      decoration: const BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.admin_panel_settings_outlined,
                          size: 44, color: AppColors.primary),
                    ),
                    const SizedBox(height: 20),
                    Text('Belum ada Admin lain',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Kamu satu-satunya yang punya akses ini.\nTekan tombol buat menambah.',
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
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 90),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final a = list[i];
                final isSuperAdmin = a['role'] == 'super_admin';
                final isActive = a['is_active'] as bool? ?? true;
                final isBlocked = a['is_blocked'] as bool? ?? false;

                final statusColor = isBlocked
                    ? AppColors.danger
                    : (isActive ? AppColors.success : AppColors.textSecondary);
                final statusLabel =
                    isBlocked ? 'Diblokir' : (isActive ? 'Aktif' : 'Nonaktif');

                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: isBlocked
                                ? AppColors.danger.withValues(alpha: 0.12)
                                : AppColors.primarySoft,
                            child: Icon(
                              isSuperAdmin
                                  ? Icons.shield_outlined
                                  : Icons.admin_panel_settings_outlined,
                              size: 18,
                              color: isBlocked
                                  ? AppColors.danger
                                  : AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a['username'] as String? ?? '-',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.5)),
                                const SizedBox(height: 2),
                                Text(
                                  isSuperAdmin ? 'Super Admin' : 'Admin',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (!isSuperAdmin) ...[
                        const Divider(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Switch(
                                    value: isActive,
                                    activeThumbColor: AppColors.primary,
                                    onChanged: isBlocked
                                        ? null
                                        : (v) async {
                                            await _service.toggleAdminActive(
                                                a['id'] as String, v);
                                            _load();
                                          },
                                  ),
                                  Text(
                                    'Aktif',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                isBlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.block_rounded,
                                size: 20,
                                color: isBlocked
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                              tooltip: isBlocked ? 'Buka blokir' : 'Blokir',
                              onPressed: () =>
                                  isBlocked ? _unblock(a) : _confirmBlock(a),
                            ),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline,
                                  size: 20, color: AppColors.textSecondary),
                              tooltip: 'Turunkan dari Admin',
                              onPressed: () => _confirmDemote(a),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_forever_rounded,
                                  size: 20, color: AppColors.danger),
                              tooltip: 'Hapus Permanen',
                              onPressed: () => _confirmDelete(a),
                            ),
                          ],
                        ),
                      ],
                    ],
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