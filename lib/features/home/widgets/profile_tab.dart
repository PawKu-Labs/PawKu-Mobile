import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/app_network_image.dart';
import 'package:pawku/core/error_view.dart';
import 'package:pawku/core/reconnect_refresh.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';
import 'package:pawku/features/account/edit_profile_screen.dart';
import 'package:pawku/features/home/widgets/mitra_tab.dart';
import 'package:pawku/features/home/widgets/settings_tab.dart';
import 'package:pawku/features/vet_application/vet_application_status_screen.dart';
import 'package:pawku/features/premium/premium_entry.dart';

/// Tab Profil: identitas akun, status langganan, pintasan data pribadi,
/// Mitra Saya, dan Pengaturan.
class ProfileTab extends StatefulWidget {
  /// Dipanggil setelah profil berhasil diubah, supaya Beranda (yang
  /// menyapa pakai username) ikut menyegarkan diri.
  final VoidCallback? onChanged;
  const ProfileTab({super.key, this.onChanged});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> with ReconnectRefresh {
  late Future<Map<String, dynamic>?> _profileFuture;

  /// True kalau muat profil terakhir gagal. Dipakai supaya saat koneksi
  /// pulih, profil hanya dimuat ulang kalau memang sebelumnya gagal
  /// (tidak berkedip kalau datanya sudah baik-baik saja).
  bool _loadFailed = false;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  @override
  void initState() {
    super.initState();
    _profileFuture = _fetchData();
  }

  /// Dipanggil otomatis saat koneksi pulih (offline -> online).
  @override
  void onReconnected() {
    if (_loadFailed) _reload();
  }

  void _reload() {
    setState(() => _profileFuture = _fetchData());
  }

  Future<Map<String, dynamic>?> _fetchData() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return null;
    try {
      final row =
          await supabase.from('profiles').select().eq('id', userId).maybeSingle();
      _loadFailed = false;
      return row;
    } catch (_) {
      _loadFailed = true;
      rethrow;
    }
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'pemilik_kucing':
        return 'Pemilik Kucing';
      case 'petshop':
        return 'Mitra Petshop';
      case 'admin':
        return 'Admin';
      case 'super_admin':
        return 'Super Admin';
      case 'dokter_hewan':
        return 'Dokter Hewan';
      default:
        return 'Pengguna';
    }
  }

  /// Langganan dianggap aktif hanya kalau belum kedaluwarsa (sama seperti
  /// aturan is_premium / is_owner_premium di database).
  bool _isActive(String? tier, dynamic expiresRaw) {
    if (tier == null || tier == 'free') return false;
    final exp = _parseDate(expiresRaw);
    return exp != null && exp.isAfter(DateTime.now());
  }

  DateTime? _parseDate(dynamic raw) =>
      raw is String ? DateTime.tryParse(raw)?.toLocal() : null;

  String _formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _cap(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

  Future<void> _openEditProfile() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    if (!mounted) return;
    // Foto profil tersimpan sendiri tanpa tombol Simpan, jadi selalu segarkan.
    setState(() => _profileFuture = _fetchData());
    if (changed == true) widget.onChanged?.call();
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Pengaturan')),
          body: const SettingsTab(),
        ),
      ),
    );
  }

  /// Buka tab Mitra (yang dulu di navigation) dari menu Profil. Isinya sama
  /// persis: daftar usaha, buka dashboard, status pengajuan, daftar baru.
  Future<void> _openMitra() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: const Text('Mitra')),
          // Beranda ikut menyegarkan banner Mitra-nya setelah ada perubahan.
          body: MitraTab(onChanged: () => widget.onChanged?.call()),
        ),
      ),
    );
    if (!mounted) return;
    // Status mitra / premium bisa berubah selama di dalam, jadi segarkan.
    setState(() => _profileFuture = _fetchData());
  }

  Future<void> _openPremium({
    required bool ownerActive,
    required bool mitraActive,
  }) async {
    final changed = await openPremiumFromProfile(
      context,
      ownerActive: ownerActive,
      mitraActive: mitraActive,
    );
    if (!mounted) return;
    // Status premium berubah (mis. percobaan gratis dimulai) -> segarkan
    // status premium di header dan kartu langganan.
    if (changed == true) setState(() => _profileFuture = _fetchData());
  }

  Widget _roleBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildAvatar(String? avatarUrl, bool premium) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Cincin emas kalau punya langganan aktif, putih kalau tidak.
            gradient: premium
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.warning, AppColors.warningSoft],
                  )
                : null,
            color: premium ? null : Colors.white,
          ),
          child: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: AppColors.primarySoft,
              backgroundImage: avatarUrl != null
                  ? cachedImageProvider(avatarUrl, width: 300)
                  : null,
              child: avatarUrl == null
                  ? const Icon(Icons.person,
                      size: 38, color: AppColors.primary)
                  : null,
            ),
          ),
        ),
        if (premium)
          Positioned(
            right: 0,
            bottom: 2,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: AppColors.warning,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2.5),
              ),
              child: const Icon(Icons.workspace_premium_rounded,
                  size: 16, color: Colors.white),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: PawLoader(size: 26));
        }
        // Gagal memuat (mis. offline): tampilkan pesan + Coba Lagi, jangan
        // menampilkan profil kosong yang menyesatkan (status langganan
        // akan tampak "gratis" padahal sebenarnya belum termuat).
        if (snapshot.hasError) {
          debugPrint('PROFILE TAB LOAD ERROR: ${snapshot.error}');
          return ErrorRetryView(
            error: snapshot.error!,
            title: 'Gagal memuat profil',
            onRetry: _reload,
          );
        }
        final profile = snapshot.data;
        final email = supabase.auth.currentUser?.email ?? '-';
        final avatarUrl = profile?['avatar_url'] as String?;
        final username = profile?['username'] as String? ?? 'Pengguna';

        // Dua langganan terpisah: Mitra dan Pemilik Kucing.
        final mitraTier = profile?['subscription_tier'] as String? ?? 'free';
        final ownerTier =
            profile?['owner_subscription_tier'] as String? ?? 'free';
        final mitraExpires = _parseDate(profile?['subscription_expires_at']);
        final ownerExpires =
            _parseDate(profile?['owner_subscription_expires_at']);
        final mitraActive =
            _isActive(mitraTier, profile?['subscription_expires_at']);
        final ownerActive =
            _isActive(ownerTier, profile?['owner_subscription_expires_at']);
        final anyActive = mitraActive || ownerActive;

        final menuItems = <_MenuItemData>[
          _MenuItemData(
            icon: Icons.pets,
            title: 'Kucing Saya',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CatListScreen()),
            ),
          ),
          _MenuItemData(
            icon: Icons.edit_outlined,
            title: 'Edit Profil',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: _openEditProfile,
          ),
          _MenuItemData(
            icon: Icons.storefront_outlined,
            title: 'Cari Petshop',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PetshopListScreen()),
            ),
          ),
          _MenuItemData(
            icon: Icons.store_mall_directory_outlined,
            title: 'Mitra',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: _openMitra,
          ),
          _MenuItemData(
            icon: Icons.medical_services_outlined,
            title: 'Ajukan Dokter Hewan',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const VetApplicationStatusScreen(),
              ),
            ),
          ),
          _MenuItemData(
            icon: Icons.history,
            title: 'Riwayat Booking',
            color: AppColors.primary,
            soft: AppColors.primarySoft,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BookingHistoryScreen()),
            ),
          ),
          _MenuItemData(
            icon: Icons.settings_outlined,
            title: 'Pengaturan',
            color: AppColors.textSecondary,
            soft: AppColors.dotInactive.withValues(alpha: 0.5),
            onTap: _openSettings,
          ),
        ];

        void openPremium() =>
            _openPremium(ownerActive: ownerActive, mitraActive: mitraActive);

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, AppColors.primaryDark],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(32),
                  bottomRight: Radius.circular(32),
                ),
              ),
              child: Column(
                children: [
                  _buildAvatar(avatarUrl, anyActive),
                  const SizedBox(height: 12),
                  Text(
                    username,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _roleBadge(_roleLabel(profile?['role'] as String?)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  if (ownerActive) ...[
                    _PremiumCard(
                      title: '${_cap(ownerTier)} Pemilik',
                      subtitle: 'Fitur lengkap untuk merawat kucingmu',
                      expires: ownerExpires,
                      dateText: ownerExpires == null
                          ? null
                          : _formatDate(ownerExpires),
                      icon: Icons.pets_rounded,
                      onTap: openPremium,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (mitraActive) ...[
                    _PremiumCard(
                      title: '${_cap(mitraTier)} Mitra',
                      subtitle: 'Booking online untuk usahamu aktif',
                      expires: mitraExpires,
                      dateText: mitraExpires == null
                          ? null
                          : _formatDate(mitraExpires),
                      icon: Icons.storefront_rounded,
                      onTap: openPremium,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!(ownerActive && mitraActive)) ...[
                    _UpsellCard(
                      title: anyActive
                          ? (ownerActive
                              ? 'Aktifkan Premium Mitra'
                              : 'Aktifkan Premium Pemilik')
                          : 'Upgrade ke Premium',
                      subtitle: anyActive
                          ? 'Lengkapi langgananmu'
                          : 'Buka fitur premium untuk kucing dan usahamu',
                      onTap: openPremium,
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final item in menuItems) _MenuTile(item: item),
                ],
              ),
            ),
            const SizedBox(height: 24),
          ],
        );
      },
    );
  }
}

/// Kartu langganan aktif: gelap cokelat dengan aksen emas, menampilkan
/// jenis paket, tanggal berakhir, dan peringatan kalau sisa waktu tipis.
class _PremiumCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final DateTime? expires;
  final String? dateText;
  final IconData icon;
  final VoidCallback onTap;

  const _PremiumCard({
    required this.title,
    required this.subtitle,
    required this.expires,
    required this.dateText,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final daysLeft = expires?.difference(DateTime.now()).inDays;
    final endingSoon = daysLeft != null && daysLeft <= 7;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.brown, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.18),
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
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(icon, size: 22, color: AppColors.warningSoft),
                      const Positioned(
                        right: 6,
                        top: 6,
                        child: Icon(Icons.workspace_premium_rounded,
                            size: 14, color: AppColors.warning),
                      ),
                    ],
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
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.warning,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'AKTIF',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                      if (dateText != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              endingSoon
                                  ? Icons.schedule_rounded
                                  : Icons.event_available_rounded,
                              size: 14,
                              color: endingSoon
                                  ? AppColors.warning
                                  : AppColors.warningSoft,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                endingSoon
                                    ? 'Berakhir $dateText • tinggal ${daysLeft < 0 ? 0 : daysLeft} hari'
                                    : 'Aktif hingga $dateText',
                                style: TextStyle(
                                  color: endingSoon
                                      ? AppColors.warning
                                      : AppColors.warningSoft,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: Colors.white.withValues(alpha: 0.7)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ajakan upgrade untuk user yang belum (penuh) berlangganan.
class _UpsellCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _UpsellCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.workspace_premium_rounded,
                      color: AppColors.primary, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: AppColors.textPrimary,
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
                const Icon(Icons.chevron_right, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItemData {
  final IconData icon;
  final String title;
  final Color color;
  final Color soft;
  final VoidCallback onTap;

  const _MenuItemData({
    required this.icon,
    required this.title,
    required this.color,
    required this.soft,
    required this.onTap,
  });
}

class _MenuTile extends StatelessWidget {
  final _MenuItemData item;
  const _MenuTile({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: item.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: item.soft,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(item.icon, color: item.color, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: AppColors.textSecondary.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}