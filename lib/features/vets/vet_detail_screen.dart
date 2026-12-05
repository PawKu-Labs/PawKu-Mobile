import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/vets/vet_models.dart';
import 'package:pawku/features/vets/vet_repository.dart';
import 'package:pawku/features/vets/vet_widgets.dart';
import 'package:pawku/mitra/mitra_type_style.dart' show formatRupiah;
import 'package:url_launcher/url_launcher.dart';

/// Detail dokter hewan: tab Profil, Layanan, Jadwal.
/// [summary] (opsional) dipakai untuk judul AppBar selagi detail dimuat.
class VetDetailScreen extends StatefulWidget {
  final String vetId;
  final VetSummary? summary;

  const VetDetailScreen({super.key, required this.vetId, this.summary});

  @override
  State<VetDetailScreen> createState() => _VetDetailScreenState();
}

class _VetDetailScreenState extends State<VetDetailScreen> {
  final _repo = VetRepository();

  VetDetail? _vet;
  bool _loading = true;
  bool _error = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final v = await _repo.detail(widget.vetId);
      if (!mounted) return;
      setState(() {
        _vet = v;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
  }

  Future<void> _openDirections(VetClinic c) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${c.latitude},${c.longitude}',
    );
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _snack('Google Maps tidak bisa dibuka.');
    } catch (_) {
      if (mounted) _snack('Google Maps tidak bisa dibuka.');
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final vet = _vet;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Dokter'),
      ),
      body: _loading
          ? const Center(child: PawLoader(size: 48))
          : _error
              ? _stateBox(
                  Icons.wifi_off_rounded,
                  'Data dokter belum bisa dimuat',
                  'Periksa koneksi internetmu lalu coba lagi.',
                  OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
                )
              : vet == null
                  ? _stateBox(
                      Icons.person_off_rounded,
                      'Dokter tidak ditemukan',
                      'Dokter ini mungkin belum terverifikasi atau sudah tidak aktif.',
                      null,
                    )
                  : _content(vet),
      bottomNavigationBar: vet == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: ElevatedButton.icon(
                  // TODO: arahkan ke layar pembuatan konsultasi (tabel consultations).
                  onPressed: () => _snack('Fitur booking konsultasi segera hadir.'),
                  icon: const Icon(Icons.event_available_rounded, size: 20),
                  label: const Text('Booking Konsultasi'),
                ),
              ),
            ),
    );
  }

  Widget _stateBox(IconData icon, String title, String body, Widget? action) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.primary),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (action != null) ...[const SizedBox(height: 14), action],
          ],
        ),
      ),
    );
  }

  Widget _content(VetDetail vet) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _header(vet),
        const SizedBox(height: 16),
        _tabBar(),
        const SizedBox(height: 16),
        if (_tab == 0) _profileTab(vet),
        if (_tab == 1) _serviceTab(vet),
        if (_tab == 2) _scheduleTab(vet),
      ],
    );
  }

  // ---------------------------------------------------------------- HEADER

  Widget _header(VetDetail vet) {
    final firstClinic = vet.clinics.isEmpty ? null : vet.clinics.first;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF7EC), Color(0xFFFFE9CC)],
        ),
        border: Border.all(color: const Color(0xFFFBE3C4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          VetAvatar(
            url: vet.avatarUrl,
            name: vet.name,
            width: 104,
            height: 128,
            radius: 18,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        vet.displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.verified_rounded,
                        size: 19, color: AppColors.success),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  vet.specializationLabel,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (vet.avgRating != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 18, color: AppColors.warning),
                      const SizedBox(width: 3),
                      Text(
                        vet.avgRating!.toStringAsFixed(1),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      Text(
                        ' (${vet.reviewCount} ulasan)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
                if (firstClinic != null) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.location_on_rounded,
                          size: 16, color: AppColors.danger),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          firstClinic.name +
                              (vet.clinics.length > 1
                                  ? ' +${vet.clinics.length - 1} klinik'
                                  : ''),
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: vet.hasSchedule
                        ? AppColors.successSoft
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: VetAvailability(available: vet.hasSchedule),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    const labels = ['Profil', 'Layanan', 'Jadwal'];
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.divider, width: 2)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tab = i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color:
                            _tab == i ? AppColors.primary : Colors.transparent,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14.5,
                      color: _tab == i
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ TABS

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          t,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16.5,
            color: AppColors.textPrimary,
          ),
        ),
      );

  Widget _fact(IconData icon, String title, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 21, color: AppColors.primary),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(value, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _profileTab(VetDetail vet) {
    final edu = [
      if (vet.university != null && vet.university!.trim().isNotEmpty)
        vet.university!.trim(),
      if (vet.graduationYear != null) 'Lulus ${vet.graduationYear}',
    ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Tentang Dokter'),
        Text(
          (vet.bio == null || vet.bio!.trim().isEmpty)
              ? 'Dokter ini belum menambahkan deskripsi.'
              : vet.bio!.trim(),
          style: const TextStyle(
            height: 1.6,
            fontSize: 14,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        if (edu.isNotEmpty) _fact(Icons.school_rounded, 'Pendidikan', edu),
        if (vet.experienceYears != null && vet.experienceYears! > 0)
          _fact(Icons.work_rounded, 'Pengalaman',
              '${vet.experienceYears} tahun'),
        _fact(Icons.medical_services_rounded, 'Spesialisasi',
            vet.specializationLabel),
        if (vet.languages.isNotEmpty)
          _fact(Icons.translate_rounded, 'Bahasa', vet.languages.join(', ')),
        const SizedBox(height: 14),
        const Divider(),
        const SizedBox(height: 14),
        _sectionTitle('Lokasi Praktik'),
        if (vet.clinics.isEmpty)
          Text('Belum terhubung dengan klinik.',
              style: Theme.of(context).textTheme.bodyMedium)
        else
          for (final c in vet.clinics) _clinicCard(c),
      ],
    );
  }

  Widget _clinicCard(VetClinic c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 46,
                    height: 46,
                    child: (c.logoUrl == null || c.logoUrl!.isEmpty)
                        ? Container(
                            color: AppColors.primarySoft,
                            child: const Icon(Icons.local_hospital_rounded,
                                color: AppColors.primary),
                          )
                        : CachedNetworkImage(
                            imageUrl: c.logoUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(
                              color: AppColors.primarySoft,
                              child: const Icon(Icons.local_hospital_rounded,
                                  color: AppColors.primary),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (c.address != null && c.address!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            c.address!.trim(),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (c.hasLocation) ...[
            SizedBox(
              height: 150,
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(c.latitude!, c.longitude!),
                  initialZoom: 15,
                  interactionOptions:
                      const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    // Samakan dengan applicationId aplikasi.
                    userAgentPackageName: 'io.pawku.app',
                  ),
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: LatLng(c.latitude!, c.longitude!),
                        width: 44,
                        height: 44,
                        alignment: Alignment.topCenter,
                        child: const Icon(Icons.location_on_rounded,
                            size: 40, color: AppColors.danger),
                      ),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _openDirections(c),
                icon: const Icon(Icons.navigation_rounded, size: 18),
                label: const Text('Petunjuk arah'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _serviceTab(VetDetail vet) {
    final hasAny = vet.serviceTypes.isNotEmpty || vet.services.isNotEmpty;
    if (!hasAny) {
      return Text('Belum ada data layanan.',
          style: Theme.of(context).textTheme.bodyMedium);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vet.serviceTypes.isNotEmpty) ...[
          _sectionTitle('Jenis Layanan Dokter'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in vet.serviceTypes)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    t,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
        ],
        for (final c in vet.clinics)
          ..._clinicServices(c, [
            for (final s in vet.services)
              if (s.mitraId == c.id) s,
          ]),
      ],
    );
  }

  List<Widget> _clinicServices(VetClinic c, List<VetService> items) {
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          'LAYANAN DI ${c.name.toUpperCase()}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
            color: AppColors.textSecondary,
          ),
        ),
      ),
      for (final s in items)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (s.durationMinutes != null)
                      Text(
                        '± ${s.durationMinutes} menit',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                s.price == null ? 'Hubungi klinik' : formatRupiah(s.price!),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 10),
    ];
  }

  Widget _scheduleTab(VetDetail vet) {
    if (vet.schedules.isEmpty) {
      return Text('Jadwal praktik belum diatur.',
          style: Theme.of(context).textTheme.bodyMedium);
    }
    return Column(
      children: [
        for (final s in vet.schedules)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 78,
                  child: Text(
                    s.dayName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${s.start} – ${s.end}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.mitraName,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
