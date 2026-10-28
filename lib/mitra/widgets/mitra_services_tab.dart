import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';
import 'package:pawku/mitra/manage_slots_screen.dart';
import 'package:pawku/mitra/add_service_screen.dart';

/// FR-23: kelola daftar layanan beserta harga, foto, dan slot tersedia
class MitraServicesTab extends StatefulWidget {
  final Petshop petshop;
  const MitraServicesTab({super.key, required this.petshop});

  @override
  State<MitraServicesTab> createState() => _MitraServicesTabState();
}

/// Tentuin ikon & warna kartu layanan otomatis dari namanya, biar
/// daftar layanan kelihatan hidup & gampang dipindai, bukan seragam.
class _ServiceStyle {
  final IconData icon;
  final Color color;
  final Color soft;
  const _ServiceStyle(this.icon, this.color, this.soft);
}

_ServiceStyle _styleFor(String name, MitraTypeInfo info) {
  final n = name.toLowerCase();
  if (n.contains('hotel') || n.contains('inap') || n.contains('titip')) {
    return const _ServiceStyle(
        Icons.hotel_rounded, AppColors.booking, AppColors.bookingSoft);
  }
  if (n.contains('vaksin') || n.contains('obat') || n.contains('sakit')) {
    return const _ServiceStyle(
        Icons.vaccines_rounded, AppColors.vaccine, AppColors.vaccineSoft);
  }
  if (n.contains('konsul') || n.contains('periksa')) {
    return const _ServiceStyle(Icons.medical_services_rounded,
        AppColors.vaccine, AppColors.vaccineSoft);
  }
  if (n.contains('mandi') || n.contains('grooming') || n.contains('cukur')) {
    return const _ServiceStyle(
        Icons.bathtub_rounded, AppColors.bathing, AppColors.bathingSoft);
  }
  if (n.contains('makan') || n.contains('pakan') || n.contains('food')) {
    return const _ServiceStyle(
        Icons.restaurant_rounded, AppColors.feeding, AppColors.feedingSoft);
  }
  if (n.contains('timbang') || n.contains('berat')) {
    return const _ServiceStyle(Icons.monitor_weight_rounded,
        AppColors.weightAccent, AppColors.weightAccentSoft);
  }
  if (n.contains('hamil') || n.contains('kandung')) {
    return const _ServiceStyle(
        Icons.favorite_rounded, AppColors.pregnancy, AppColors.pregnancySoft);
  }
  // Tidak ada kata kunci cocok: pakai gaya jenis mitra.
  return _ServiceStyle(info.icon, info.color, info.soft);
}

class _MitraServicesTabState extends State<MitraServicesTab> {
  final _service = MitraService();
  late Future<List<PetshopService>> _future;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  /// Hotel tidak memakai slot jadwal: ketersediaan ditentukan jumlah kamar
  /// dan tanggal menginap, dihitung otomatis dari booking.
  bool get _isHotel => widget.petshop.mitraType == 'PAW_HOTEL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getMyServices(widget.petshop.id);
    });
  }

  /// Buka form layanan: kosong = tambah baru, diisi = edit layanan itu.
  Future<void> _openForm([PetshopService? existing]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddServiceScreen(
          petshopId: widget.petshop.id,
          mitraType: widget.petshop.mitraType,
          existing: existing,
        ),
      ),
    );
    if (saved == true) _load();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }

  Future<void> _delete(PetshopService s) async {
    // Booking aktif (menunggu, dikonfirmasi, dilayani) menghalangi hapus.
    // Riwayat yang sudah selesai atau kedaluwarsa tidak menghalangi.
    final hasActive = await _service.serviceHasActiveBookings(s.id);
    if (hasActive) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Tidak Bisa Dihapus'),
            content: Text(
                '"${s.name}" masih punya booking yang belum selesai. '
                'Nonaktifkan dulu layanan ini, baru hapus setelah semua booking-nya kelar.'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Oke, Mengerti')),
            ],
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Layanan'),
        content: Text(
            'Hapus "${s.name}" secara permanen?\n\n'
            'Jadwal atau slot layanan ini ikut terhapus. Riwayat booking yang '
            'sudah ada tetap tersimpan di riwayat pemilik kucing dan laporanmu, '
            'lengkap dengan nama dan harga saat dipesan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await _service.deleteService(s.id);
      // Foto layanan di penyimpanan ikut dibersihkan (kegagalan diabaikan).
      await _service.removeStoredPhotos(s.photoUrls);
      _snack('"${s.name}" dihapus.');
      _load();
    } on PostgrestException catch (e) {
      // Pesan dari penjaga di database (mis. masih ada booking aktif).
      _snack(e.message);
    } catch (e) {
      _snack('Gagal menghapus: $e');
    }
  }

  Future<void> _openSlots(PetshopService s) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ManageSlotsScreen(
          service: s,
          mitraType: widget.petshop.mitraType,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _info.color,
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Layanan'),
      ),
      body: FutureBuilder<List<PetshopService>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: PawLoader(size: 28));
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
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: _info.soft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_info.icon, size: 36, color: _info.color),
                    ),
                    const SizedBox(height: 16),
                    Text('Belum ada layanan',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Tambahkan layanan seperti ${_info.presets.take(2).map((e) => e.toLowerCase()).join(' atau ')}\nlewat tombol di bawah',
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
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final s = list[i];
                final style = _styleFor(s.name, _info);
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: (s.isActive ? style.color : AppColors.dotInactive)
                            .withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ServiceThumb(service: s, style: style),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(s.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14)),
                                  ),
                                  if (_isHotel &&
                                      (s.roomClass ?? '').isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    _MiniTag(
                                        text: s.roomClass!, color: style.color),
                                  ],
                                  if (!s.isActive) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppColors.dotInactive
                                            .withValues(alpha: 0.5),
                                        borderRadius:
                                            BorderRadius.circular(20),
                                      ),
                                      child: const Text('Nonaktif',
                                          style: TextStyle(fontSize: 10)),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isHotel
                                    ? '${s.priceLabel} / kucing / malam'
                                    : [
                                        s.priceLabel,
                                        if (s.durationMinutes != null)
                                          '${s.durationMinutes} menit',
                                      ].join(' • '),
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              if (_isHotel) ...[
                                const SizedBox(height: 2),
                                Text(
                                  s.capacity == null
                                      ? 'Jumlah kamar belum diatur'
                                      : '${s.capacity} kamar × ${s.catsPerRoom ?? 1} kucing',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                ),
                                if (s.facilities.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final f in s.facilities.take(3))
                                        _MiniTag(
                                            text: f,
                                            color: AppColors.textSecondary),
                                      if (s.facilities.length > 3)
                                        _MiniTag(
                                            text: '+${s.facilities.length - 3}',
                                            color: AppColors.textSecondary),
                                    ],
                                  ),
                                ],
                              ],
                              // Pengingat: layanan berfoto lebih menarik dan
                              // diutamakan di "Layanan Pilihan" katalog.
                              if (s.photoUrls.isEmpty && s.isActive) ...[
                                const SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () => _openForm(s),
                                  child: const _MiniTag(
                                    text: 'Belum ada foto • ketuk untuk tambah',
                                    color: AppColors.warning,
                                  ),
                                ),
                              ],
                              if (!_isHotel) ...[
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () => _openSlots(s),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.schedule_rounded,
                                          size: 14, color: style.color),
                                      const SizedBox(width: 4),
                                      Text('Lihat & atur jadwal',
                                          style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: style.color)),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'edit') {
                              _openForm(s);
                            } else if (v == 'slots') {
                              _openSlots(s);
                            } else if (v == 'toggle') {
                              await _service.toggleService(s.id, !s.isActive);
                              _load();
                            } else if (v == 'delete') {
                              _delete(s);
                            }
                          },
                          itemBuilder: (ctx) => [
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit Layanan'),
                            ),
                            if (!_isHotel)
                              const PopupMenuItem(
                                value: 'slots',
                                child: Text('Kelola Jadwal / Slot'),
                              ),
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text(s.isActive
                                  ? 'Nonaktifkan'
                                  : 'Aktifkan Kembali'),
                            ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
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

/// Foto cover layanan (foto pertama) di kartu; kalau belum ada foto, jatuh
/// ke ikon seperti sebelumnya. Lencana kecil menunjukkan jumlah foto.
class _ServiceThumb extends StatelessWidget {
  final PetshopService service;
  final _ServiceStyle style;
  const _ServiceThumb({required this.service, required this.style});

  @override
  Widget build(BuildContext context) {
    final s = service;
    final iconBox = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: s.isActive
            ? style.soft
            : AppColors.dotInactive.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(style.icon,
          size: 23,
          color: s.isActive ? style.color : AppColors.textSecondary),
    );

    final url = s.coverUrl;
    if (url == null) return iconBox;

    return Opacity(
      opacity: s.isActive ? 1 : 0.45,
      child: SizedBox(
        width: 56,
        height: 56,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: 300,
                errorBuilder: (_, __, ___) => iconBox,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : iconBox,
              ),
            ),
            if (s.photoUrls.length > 1)
              Positioned(
                right: 3,
                bottom: 3,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('${s.photoUrls.length}',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Label kecil berbentuk pil (kelas kamar, fasilitas).
class _MiniTag extends StatelessWidget {
  final String text;
  final Color color;
  const _MiniTag({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style:
            TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
      ),
    );
  }
}