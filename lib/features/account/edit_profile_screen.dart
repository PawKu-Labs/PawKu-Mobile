import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';

/// Edit profil: foto, username, dan nama lengkap. Email tampil sebagai info saja
/// (mengubah email butuh verifikasi tersendiri). Hanya kolom yang benar-benar
/// berubah yang dikirim ke database.
///
/// Foto langsung diunggah begitu dipilih (terpisah dari tombol Simpan, yang
/// hanya untuk username dan nama). Butuh bucket 'avatars' dan paket image_picker.
///
/// Mengembalikan `true` lewat Navigator.pop kalau ada perubahan tersimpan.
/// (Simpan sebagai edit_profile_screen.dart, menimpa versi sebelumnya.)
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _fullNameController = TextEditingController();

  String _origUsername = '';
  String _origFullName = '';
  String? _avatarUrl;

  bool _loading = true;
  bool _saving = false;
  bool _uploadingAvatar = false;
  String? _loadError;

  /// Pesan error dari server (mis. username sudah dipakai); dihapus begitu
  /// pengguna mengetik ulang.
  String? _usernameServerError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _fullNameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final uid = supabase.auth.currentUser?.id;
      if (uid == null) throw Exception('Belum login');
      final row = await supabase
          .from('profiles')
          .select('username, full_name, avatar_url')
          .eq('id', uid)
          .maybeSingle();

      _origUsername = (row?['username'] as String?) ?? '';
      _origFullName = (row?['full_name'] as String?) ?? '';
      _avatarUrl = row?['avatar_url'] as String?;
      _usernameController.text = _origUsername;
      _fullNameController.text = _origFullName;
    } catch (e) {
      _loadError = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  String get _username => _usernameController.text.trim();
  String get _fullName => _fullNameController.text.trim();

  bool get _dirty => _username != _origUsername || _fullName != _origFullName;

  bool get _usernameChanged => _username != _origUsername;
  bool get _lengthOk => _username.length >= 3 && _username.length <= 20;
  bool get _charsOk =>
      _username.isNotEmpty && RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(_username);

  String? _validateUsername(String? v) {
    if (_usernameServerError != null) return _usernameServerError;
    final s = (v ?? '').trim();
    // Username lama (mis. dari nama akun Google, boleh berspasi atau lebih
    // dari 20 karakter) dibiarkan selama tidak diubah. Aturan ketat hanya
    // berlaku untuk username baru.
    if (s.isNotEmpty && s == _origUsername) return null;
    if (s.isEmpty) return 'Username wajib diisi';
    if (s.length < 3) return 'Minimal 3 karakter';
    if (s.length > 20) return 'Maksimal 20 karakter';
    if (!RegExp(r'^[a-zA-Z0-9_.]+$').hasMatch(s)) {
      return 'Hanya huruf, angka, titik, dan garis bawah';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate() || !_dirty) return;

    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;

    final updates = <String, dynamic>{};
    if (_username != _origUsername) updates['username'] = _username;
    if (_fullName != _origFullName) {
      updates['full_name'] = _fullName.isEmpty ? null : _fullName;
    }

    setState(() => _saving = true);
    try {
      final res = await supabase
          .from('profiles')
          .update(updates)
          .eq('id', uid)
          .select();
      // RLS yang menolak UPDATE tidak melempar error, hanya 0 baris berubah.
      if ((res as List).isEmpty) {
        throw Exception('Perubahan tidak tersimpan (0 baris berubah).');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profil diperbarui')));
      Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      if (e.code == '23505') {
        // Pelanggaran unique: username sudah dipakai orang lain.
        setState(() => _usernameServerError = 'Username sudah dipakai');
        _formKey.currentState!.validate();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menyimpan: ${e.message}')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ---------- Foto profil ----------

  Future<void> _pickAvatar() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: AppColors.dotInactive,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined,
                    color: AppColors.primary),
                title: const Text('Ambil foto'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: AppColors.primary),
                title: const Text('Pilih dari galeri'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (_avatarUrl != null)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: Colors.red),
                  title: const Text('Hapus foto',
                      style: TextStyle(color: Colors.red)),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (action == 'camera') {
      await _uploadAvatar(ImageSource.camera);
    } else if (action == 'gallery') {
      await _uploadAvatar(ImageSource.gallery);
    } else if (action == 'remove') {
      await _removeAvatar();
    }
  }

  /// Path file di bucket dari URL publik, hanya kalau milik bucket 'avatars'
  /// dan folder user ini (foto dari Google tidak ikut dihapus).
  String? _ownStoragePath(String? url, String uid) {
    if (url == null || !url.contains('/avatars/')) return null;
    final raw = url.split('/avatars/').last.split('?').first;
    final path = Uri.decodeComponent(raw);
    return path.startsWith('$uid/') ? path : null;
  }

  Future<void> _deleteOldFile(String? oldUrl, String uid) async {
    final path = _ownStoragePath(oldUrl, uid);
    if (path == null) return;
    try {
      await supabase.storage.from('avatars').remove([path]);
    } catch (_) {
      // Gagal menghapus file lama tidak perlu mengganggu pengguna.
    }
  }

  Future<void> _uploadAvatar(ImageSource source) async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _uploadingAvatar = true);
      final isPng = picked.path.toLowerCase().endsWith('.png');
      final ext = isPng ? 'png' : 'jpg';
      // Nama unik tiap unggah: tidak perlu upsert dan tidak kena cache gambar.
      final path = '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await supabase.storage.from('avatars').upload(
            path,
            File(picked.path),
            fileOptions:
                FileOptions(contentType: isPng ? 'image/png' : 'image/jpeg'),
          );
      final url = supabase.storage.from('avatars').getPublicUrl(path);

      final res = await supabase
          .from('profiles')
          .update({'avatar_url': url})
          .eq('id', uid)
          .select();
      if ((res as List).isEmpty) {
        throw Exception('Foto tidak tersimpan (0 baris berubah).');
      }
      final old = _avatarUrl;
      if (!mounted) return;
      setState(() => _avatarUrl = url);
      await _deleteOldFile(old, uid);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Foto profil diperbarui')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal mengunggah foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _removeAvatar() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final res = await supabase
          .from('profiles')
          .update({'avatar_url': null})
          .eq('id', uid)
          .select();
      if ((res as List).isEmpty) {
        throw Exception('Perubahan tidak tersimpan (0 baris berubah).');
      }
      final old = _avatarUrl;
      if (!mounted) return;
      setState(() => _avatarUrl = null);
      await _deleteOldFile(old, uid);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Foto profil dihapus')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menghapus foto: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan di profilmu belum disimpan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Lanjut edit')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buang', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Kalau ada perubahan, tahan tombol kembali dan tanya dulu.
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Edit Profil'),
          backgroundColor: AppColors.background,
          scrolledUnderElevation: 0,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Gagal memuat profil:\n$_loadError',
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                              onPressed: _load,
                              child: const Text('Coba lagi')),
                        ],
                      ),
                    ),
                  )
                : _buildBody(context),
        bottomNavigationBar:
            (_loading || _loadError != null) ? null : _buildSaveBar(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final email = supabase.auth.currentUser?.email ?? '-';
    final previewName = _username.isNotEmpty
        ? _username
        : (_fullName.isNotEmpty ? _fullName : 'Pengguna');
    final initial = previewName.characters.first.toUpperCase();

    return Form(
      key: _formKey,
      onChanged: () => setState(() {}),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // ---------- Header pratinjau ----------
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, const Color(0xFF9775FA)],
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(32),
                bottomRight: Radius.circular(32),
              ),
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _uploadingAvatar ? null : _pickAvatar,
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: CircleAvatar(
                          radius: 44,
                          backgroundColor: AppColors.primarySoft,
                          backgroundImage: _avatarUrl != null
                              ? NetworkImage(_avatarUrl!)
                              : null,
                          child: _avatarUrl == null
                              ? Text(initial,
                                  style: const TextStyle(
                                      fontSize: 32,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primary))
                              : null,
                        ),
                      ),
                      if (_uploadingAvatar)
                        Positioned.fill(
                          child: Container(
                            margin: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: Colors.black38,
                              shape: BoxShape.circle,
                            ),
                            child: const Center(
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2.6, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.photo_camera_rounded,
                              size: 17, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  previewName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.mail_outline_rounded,
                          size: 14, color: Colors.white),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ---------- Form ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionCard(
                  title: 'Informasi akun',
                  icon: Icons.person_outline_rounded,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _usernameController,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                        onChanged: (_) {
                          if (_usernameServerError != null) {
                            _usernameServerError = null;
                          }
                        },
                        validator: _validateUsername,
                      ),
                      // Aturan username, hanya saat sedang diubah.
                      if (_usernameChanged) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            _RuleChip(label: '3–20 karakter', ok: _lengthOk),
                            _RuleChip(
                                label: 'Huruf, angka, titik, _', ok: _charsOk),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Dipakai sebagai namamu di ulasan dan Beranda.',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 18),
                      TextFormField(
                        controller: _fullNameController,
                        textInputAction: TextInputAction.done,
                        textCapitalization: TextCapitalization.words,
                        maxLength: 60,
                        decoration: const InputDecoration(
                          labelText: 'Nama lengkap (opsional)',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SectionCard(
                  title: 'Email',
                  icon: Icons.lock_outline_rounded,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          email,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.dotInactive.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text('Tidak bisa diubah',
                            style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveBar(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            child: _dirty
                ? const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.edit_note_rounded,
                            size: 16, color: AppColors.warning),
                        SizedBox(width: 6),
                        Text('Ada perubahan yang belum disimpan',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.warning)),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: (_saving || !_dirty) ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Simpan Perubahan'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _SectionCard(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14.5)),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _RuleChip extends StatelessWidget {
  final String label;
  final bool ok;
  const _RuleChip({required this.label, required this.ok});

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.success : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ok ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 14, color: color),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}