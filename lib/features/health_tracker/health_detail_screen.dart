import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/cat_form_screen.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';
import 'package:pawku/features/health_tracker/weight_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_screen.dart';
import 'package:pawku/features/health_tracker/reminder_screen.dart';
import 'package:pawku/features/health_tracker/pregnancy_screen.dart';

/// Halaman pusat kesehatan per kucing — ringkasan + pintu masuk
/// ke semua submodul kesehatan.
///
/// Data kucing (nama, ras, umur, foto) disimpan di state dan diambil ulang
/// setiap: halaman dibuka, habis edit profil, balik dari submodul, data
/// kucing berubah di tempat lain (CatService.catsVersion), dan saat halaman
/// ditarik ke bawah. Jadi tidak lagi memegang objek kucing lama.
///
/// Warna kategori sama dengan tab Jadwal:
///  Timbang -> info (biru), Vaksin -> success (hijau),
///  Pengingat -> primary (oranye), Kehamilan -> warning (amber).
class HealthDetailScreen extends StatefulWidget {
  final Cat cat;
  const HealthDetailScreen({super.key, required this.cat});

  @override
  State<HealthDetailScreen> createState() => _HealthDetailScreenState();
}

class _HealthDetailScreenState extends State<HealthDetailScreen> {
  final _service = HealthService();
  final _catService = CatService();
  late Future<_Summary> _future;

  /// Salinan kucing yang selalu diperbarui (bukan widget.cat yang statis).
  late Cat _cat = widget.cat;

  @override
  void initState() {
    super.initState();
    _load();
    CatService.catsVersion.addListener(_onCatsChanged);
  }

  @override
  void dispose() {
    CatService.catsVersion.removeListener(_onCatsChanged);
    super.dispose();
  }

  void _onCatsChanged() {
    if (mounted) _load();
  }

  void _load() {
    setState(() {
      _future = _fetch();
    });
  }

  /// Dipakai tarik-untuk-memuat-ulang: tunggu sampai data baru selesai.
  Future<void> _refresh() async {
    final f = _fetch();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // Error ditampilkan oleh FutureBuilder.
    }
  }

  /// Ambil data kucing terbaru dari server. Kalau gagal, pakai yang ada.
  Future<void> _reloadCat() async {
    try {
      final cats = await _catService.getMyCats();
      for (final c in cats) {
        if (c.id == _cat.id) {
          _cat = c;
          return;
        }
      }
    } catch (_) {
      // Tetap pakai data kucing yang sudah ada.
    }
  }

  Future<_Summary> _fetch() async {
    // Kucing dulu, karena status obesitas dihitung dari umur & data kucing.
    await _reloadCat();
    final obesity = await _service.calculateObesity(_cat);
    final upcoming = await _service.getUpcomingVaccine(_cat.id!);
    final reminders = await _service.getReminders(_cat.id!);
    return _Summary(
      obesity: obesity,
      upcomingVaccine: upcoming,
      activeReminders: reminders.where((r) => r.isActive).length,
    );
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _load(); // refresh ringkasan setelah balik
  }

  Future<void> _openEdit() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CatFormScreen(existingCat: _cat),
      ),
    );
    if (mounted) _load(); // ambil ulang data kucing yang baru diedit
  }

  Color _statusColor(ObesityStatus s) {
    switch (s) {
      case ObesityStatus.normal:
        return AppColors.success;
      case ObesityStatus.overweight:
        return AppColors.danger;
      case ObesityStatus.underweight:
        return AppColors.warning;
      case ObesityStatus.unknown:
        return AppColors.textSecondary;
    }
  }

  String _genderLabel(String? g) {
    if (g == 'jantan') return 'Jantan';
    if (g == 'betina') return 'Betina';
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final isFemale = _cat.gender == 'betina';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: PawRefresh(
        // Header menyatu dengan status bar, jadi jejak kaki turun di bawahnya.
        topInset: MediaQuery.of(context).padding.top,
        onRefresh: _refresh,
        child: FutureBuilder<_Summary>(
          future: _future,
          builder: (context, snapshot) {
            final s = snapshot.data;
            // Spinner penuh hanya saat belum ada data sama sekali. Saat
            // dimuat ulang, isi lama tetap tampil sampai data baru datang.
            final loading =
                snapshot.connectionState == ConnectionState.waiting &&
                    s == null;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _HeroHeader(
                  cat: _cat,
                  statusLabel: s?.obesity.label,
                  statusColor:
                      s != null ? _statusColor(s.obesity.status) : null,
                  onBack: () => Navigator.of(context).pop(),
                  onEdit: _openEdit,
                ),
                Transform.translate(
                  offset: const Offset(0, -26),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _StatGrid(
                      breed: _cat.breed ?? 'Tidak diketahui',
                      gender: _genderLabel(_cat.gender),
                      isFemale: isFemale,
                      age: _cat.ageLabel,
                      weight: s?.obesity.currentWeight != null
                          ? '${s!.obesity.currentWeight} kg'
                          : '-',
                    ),
                  ),
                ),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: PawLoader(size: 26)),
                  )
                else if (snapshot.hasError && s == null)
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                        child: Text('Gagal memuat: ${snapshot.error}')),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                    child: Text('Pantau Kesehatan',
                        style: Theme.of(context).textTheme.headlineSmall),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        _ShortcutCard(
                          icon: Icons.monitor_weight_rounded,
                          label: 'Timbang',
                          color: AppColors.info,
                          colorSoft: AppColors.infoSoft,
                          onTap: () => _go(WeightScreen(cat: _cat)),
                        ),
                        _ShortcutCard(
                          icon: Icons.vaccines_rounded,
                          label: 'Vaksin',
                          color: AppColors.success,
                          colorSoft: AppColors.successSoft,
                          onTap: () => _go(VaccineScreen(cat: _cat)),
                        ),
                        _ShortcutCard(
                          icon: Icons.alarm_rounded,
                          label: 'Pengingat',
                          color: AppColors.primary,
                          colorSoft: AppColors.primarySoft,
                          badge: s != null && s.activeReminders > 0
                              ? '${s.activeReminders}'
                              : null,
                          onTap: () => _go(ReminderScreen(cat: _cat)),
                        ),
                        if (isFemale)
                          _ShortcutCard(
                            icon: Icons.child_care_rounded,
                            label: 'Kehamilan',
                            color: AppColors.warning,
                            colorSoft: AppColors.warningSoft,
                            onTap: () => _go(PregnancyScreen(cat: _cat)),
                          ),
                      ],
                    ),
                  ),
                  if (s?.upcomingVaccine != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.successSoft,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.event_available_rounded,
                                  color: AppColors.success, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Vaksin berikutnya',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium),
                                  Text(
                                    s!.upcomingVaccine!.vaccineName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 20),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Summary {
  final ObesityResult obesity;
  final VaccineRecord? upcomingVaccine;
  final int activeReminders;
  _Summary({
    required this.obesity,
    this.upcomingVaccine,
    required this.activeReminders,
  });
}

/// Banner oranye dengan avatar besar di tengah, plus tombol back & edit
/// yang melayang — gaya "hero header", sama dengan header Profil.
class _HeroHeader extends StatelessWidget {
  final Cat cat;
  final String? statusLabel;
  final Color? statusColor;
  final VoidCallback onBack;
  final VoidCallback onEdit;

  const _HeroHeader({
    required this.cat,
    required this.statusLabel,
    required this.statusColor,
    required this.onBack,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final isFemale = cat.gender == 'betina';
    final pillColor = statusColor ?? AppColors.textSecondary;

    return Container(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
        child: Stack(
          children: [
            // Blob dekoratif biar berasa "fun", bukan wajib fungsional
            Positioned(
              top: -30,
              left: -20,
              child: _Blob(size: 100, color: Colors.white.withValues(alpha: 0.14)),
            ),
            Positioned(
              top: 40,
              right: -30,
              child: _Blob(size: 130, color: Colors.white.withValues(alpha: 0.10)),
            ),
            Positioned(
              bottom: -20,
              right: 40,
              child: _Blob(size: 60, color: Colors.white.withValues(alpha: 0.12)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 44),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _RoundIconButton(icon: Icons.arrow_back_rounded, onTap: onBack),
                      _RoundIconButton(icon: Icons.edit_rounded, onTap: onEdit),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: CircleAvatar(
                      radius: 46,
                      backgroundColor: AppColors.primarySoft,
                      backgroundImage:
                          cat.photoUrl != null ? NetworkImage(cat.photoUrl!) : null,
                      child: cat.photoUrl == null
                          ? const Icon(Icons.pets_rounded,
                              size: 36, color: AppColors.primary)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          cat.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 24,
                        height: 24,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isFemale ? Icons.female : Icons.male,
                          size: 16,
                          color: isFemale ? AppColors.primary : AppColors.info,
                        ),
                      ),
                    ],
                  ),
                  if (statusLabel != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.favorite, size: 12, color: pillColor),
                          const SizedBox(width: 5),
                          Text(
                            statusLabel!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: pillColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  final double size;
  final Color color;
  const _Blob({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 18, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

/// Kartu putih 2x2 (Ras/Kelamin/Umur/Berat) yang "mengapung" di atas
/// hero header — tiap stat punya ikon dan warna palet sendiri.
class _StatGrid extends StatelessWidget {
  final String breed;
  final String gender;
  final bool isFemale;
  final String age;
  final String weight;

  const _StatGrid({
    required this.breed,
    required this.gender,
    required this.isFemale,
    required this.age,
    required this.weight,
  });

  @override
  Widget build(BuildContext context) {
    final genderColor = isFemale ? AppColors.primary : AppColors.info;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatItem(
                  icon: Icons.pets_rounded,
                  color: AppColors.primary,
                  label: 'Ras',
                  value: breed,
                ),
              ),
              Expanded(
                child: _StatItem(
                  icon: isFemale ? Icons.female : Icons.male,
                  color: genderColor,
                  label: 'Kelamin',
                  value: gender,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _StatItem(
                  icon: Icons.cake_rounded,
                  color: AppColors.warning,
                  label: 'Umur',
                  value: age,
                ),
              ),
              Expanded(
                child: _StatItem(
                  icon: Icons.monitor_weight_rounded,
                  color: AppColors.info,
                  label: 'Berat',
                  value: weight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _StatItem({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontSize: 11.5)),
              const SizedBox(height: 2),
              Text(value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ],
    );
  }
}

/// Kartu shortcut bulat — pintu masuk ke tiap submodul kesehatan.
class _ShortcutCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color colorSoft;
  final String? badge;
  final VoidCallback onTap;

  const _ShortcutCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.colorSoft,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(color: colorSoft, shape: BoxShape.circle),
                  child: Icon(icon, color: color, size: 26),
                ),
                if (badge != null)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                      constraints:
                          const BoxConstraints(minWidth: 18, minHeight: 18),
                      child: Text(
                        badge!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}