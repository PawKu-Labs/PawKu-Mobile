import 'package:flutter/material.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/vets/vet_detail_screen.dart';
import 'package:pawku/features/vets/vet_models.dart';
import 'package:pawku/features/vets/vet_repository.dart';
import 'package:pawku/features/vets/vet_widgets.dart';

/// Katalog dokter hewan (padanan halaman Katalog Dokter di web).
/// Buka dengan: Navigator.push(context, MaterialPageRoute(
///   builder: (_) => const VetListScreen()));
class VetListScreen extends StatefulWidget {
  const VetListScreen({super.key});

  @override
  State<VetListScreen> createState() => _VetListScreenState();
}

class _VetListScreenState extends State<VetListScreen> {
  final _repo = VetRepository();
  final _search = TextEditingController();

  List<VetSummary> _all = const [];
  bool _loading = true;
  bool _error = false;
  String _query = '';
  String? _spec; // null = semua

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      _loading = _all.isEmpty;
      _error = false;
    });
    try {
      final data = await _repo.list(force: force);
      if (!mounted) return;
      setState(() {
        _all = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _all.isEmpty;
      });
      if (_all.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyegarkan daftar dokter.')),
        );
      }
    }
  }

  List<String> get _specs {
    final s = <String>{
      for (final v in _all)
        if (v.specialization != null && v.specialization!.trim().isNotEmpty)
          v.specialization!.trim(),
    }.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return s;
  }

  List<VetSummary> get _filtered {
    final q = _query.trim().toLowerCase();
    return [
      for (final v in _all)
        if ((_spec == null ||
                v.specialization?.trim().toLowerCase() ==
                    _spec!.toLowerCase()) &&
            (q.isEmpty ||
                v.name.toLowerCase().contains(q) ||
                v.specializationLabel.toLowerCase().contains(q)))
          v,
    ];
  }

  void _open(VetSummary v) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => VetDetailScreen(vetId: v.id, summary: v)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return Scaffold(
      appBar: AppBar(title: const Text('Dokter Hewan')),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => _load(force: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            _hero(),
            if (_specs.isNotEmpty) ...[
              const SizedBox(height: 14),
              _chips(),
            ],
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
                child: Center(child: PawLoader(size: 48)),
              )
            else if (_error)
              _message(
                icon: Icons.wifi_off_rounded,
                title: 'Daftar dokter belum bisa dimuat',
                body: 'Periksa koneksi internetmu lalu coba lagi.',
                action: OutlinedButton(
                  onPressed: () => _load(force: true),
                  child: const Text('Coba lagi'),
                ),
              )
            else if (list.isEmpty)
              _message(
                icon: Icons.search_off_rounded,
                title: _all.isEmpty
                    ? 'Belum ada dokter terverifikasi'
                    : 'Dokter tidak ditemukan',
                body: _all.isEmpty
                    ? 'Dokter yang sudah diverifikasi admin akan tampil di sini.'
                    : 'Coba kata kunci atau spesialisasi lain.',
              )
            else ...[
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 10),
                child: Text(
                  '${list.length} dokter ditemukan',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              for (final v in list)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _VetCard(vet: v, onTap: () => _open(v)),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3E3), Color(0xFFFFE4C2)],
        ),
        border: Border.all(color: const Color(0xFFFBE3C4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Temukan\nDokter Hewan',
                  style: TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const Text('🐱🩺', style: TextStyle(fontSize: 46)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Temukan dokter terbaik untuk kesehatan anabul kesayanganmu.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Cari nama dokter atau spesialisasi...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips() {
    Widget chip(String label, bool on, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: on ? AppColors.primary : AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: on ? AppColors.primary : AppColors.dotInactive,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          chip('Semua', _spec == null, () => setState(() => _spec = null)),
          for (final s in _specs)
            chip(
              s,
              _spec != null && _spec!.toLowerCase() == s.toLowerCase(),
              () => setState(() => _spec = s),
            ),
        ],
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String body,
    Widget? action,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(
              color: AppColors.primarySoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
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
    );
  }
}

class _VetCard extends StatelessWidget {
  final VetSummary vet;
  final VoidCallback onTap;

  const _VetCard({required this.vet, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final clinicText = vet.clinics.isEmpty
        ? null
        : vet.clinics.take(2).map((c) => c.name).join(', ') +
            (vet.clinics.length > 2 ? ' +${vet.clinics.length - 2}' : '');

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.divider),
          ),
          child: Row(
            children: [
              VetAvatar(url: vet.avatarUrl, name: vet.name),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            vet.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 17,
                          color: AppColors.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vet.specializationLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (vet.avgRating != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.star_rounded,
                              size: 16, color: AppColors.warning),
                          const SizedBox(width: 3),
                          Text(
                            vet.avgRating!.toStringAsFixed(1),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            ' (${vet.reviewCount} ulasan)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (clinicText != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on_rounded,
                              size: 15, color: AppColors.danger),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              clinicText,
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
                    ],
                    const SizedBox(height: 6),
                    VetAvailability(available: vet.hasSchedule),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppColors.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
