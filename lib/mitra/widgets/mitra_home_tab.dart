import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/premium/premium_upgrade_screen.dart';
import 'package:pawku/features/premium/services/premium_service.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-26: laporan sederhana (booking hari ini, pendapatan, rating,
/// layanan terlaris). Teks dan warna menyesuaikan jenis Mitra.
///
/// [onOpenBookings] dan [onOpenServices] opsional: kalau diisi, kartu
/// "perlu ditindak" dan "belum ada layanan" bisa langsung pindah tab.
class MitraHomeTab extends StatefulWidget {
  final Petshop petshop;
  final VoidCallback? onOpenBookings;
  final VoidCallback? onOpenServices;

  /// Dipanggil setelah status premium berubah (mis. percobaan gratis dimulai
  /// dari kartu di Beranda), supaya tab Booking ikut membuka gemboknya.
  final VoidCallback? onPremiumChanged;
  const MitraHomeTab({
    super.key,
    required this.petshop,
    this.onOpenBookings,
    this.onOpenServices,
    this.onPremiumChanged,
  });

  @override
  State<MitraHomeTab> createState() => _MitraHomeTabState();
}

class _MitraHomeTabState extends State<MitraHomeTab> {
  final _service = MitraService();
  final _premium = PremiumService();
  late Future<MitraReport> _future;

  /// Periode filter pendapatan dan hasilnya (dihitung di database).
  String _period = '1_bulan';
  late Future<MitraRevenue> _revenue;

  /// Booking klinik diproses admin klinik; owner hanya memantau.
  bool get _isClinic =>
      '${widget.petshop.mitraType}'.toUpperCase() == 'PAW_HEALTH';

  /// Pemilik kucing berbeda yang mengetuk layananmu (7 hari terakhir) saat
  /// booking online masih terkunci. 0 = tidak ada / sudah premium.
  int _interest = 0;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _fetch();
      _revenue = _service.getRevenue(widget.petshop.id, _period);
    });
  }

  void _setPeriod(String key) {
    if (key == _period) return;
    setState(() {
      _period = key;
      _revenue = _service.getRevenue(widget.petshop.id, key);
    });
  }

  Future<MitraReport> _fetch() async {
    final (report, interest) = await (
      _service.getReport(widget.petshop.id),
      _loadInterest(),
    ).wait;
    _interest = interest;
    return report;
  }

  /// Gagal memuat angka minat tidak boleh merusak laporan Beranda.
  Future<int> _loadInterest() async {
    try {
      final status = await _premium.getMyStatus();
      if (status.active) return 0;
      return (await _premium.getBookingInterestCount(widget.petshop.id)) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _openPremium() async {
    final changed = await showPremiumOffer(
      context,
      reason: '$_interest pemilik kucing tertarik memesan layananmu dalam 7 '
          'hari terakhir. Aktifkan booking online supaya mereka bisa '
          'langsung memesan.',
    );
    if (!mounted) return;
    if (changed == true) {
      widget.onPremiumChanged?.call();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;

    return FutureBuilder<MitraReport>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: PawLoader(size: 26, color: info.color));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Gagal memuat laporan: ${snapshot.error}',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            ),
          );
        }
        final r = snapshot.data!;

        return RefreshIndicator(
          color: info.color,
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              _HeaderBanner(petshop: widget.petshop, info: info),
              const SizedBox(height: 16),
              if (r.layananAktif == 0) ...[
                _NudgeCard(
                  icon: Icons.add_circle_outline_rounded,
                  color: info.deep,
                  soft: info.soft,
                  title: 'Belum ada layanan aktif',
                  message:
                      'Tambahkan layanan dulu supaya ${info.label} kamu bisa dibooking.',
                  actionLabel: 'Tambah layanan',
                  onTap: widget.onOpenServices,
                ),
                const SizedBox(height: 12),
              ],
              if (r.menunggu > 0 && !_isClinic) ...[
                _NudgeCard(
                  icon: Icons.notifications_active_rounded,
                  color: AppColors.statusPending,
                  soft: AppColors.warningSoft,
                  title: '${r.menunggu} booking menunggu responsmu',
                  message:
                      'Terima atau tolak sebelum jadwalnya lewat, kalau tidak booking otomatis kedaluwarsa.',
                  actionLabel: 'Lihat booking',
                  onTap: widget.onOpenBookings,
                ),
                const SizedBox(height: 12),
              ],
              if (_interest > 0) ...[
                _NudgeCard(
                  icon: Icons.groups_rounded,
                  color: info.deep,
                  soft: info.soft,
                  title: '$_interest pemilik kucing tertarik memesan',
                  message:
                      'Dalam 7 hari terakhir mereka membuka layananmu, tapi '
                      'booking online belum aktif.',
                  actionLabel: 'Aktifkan booking online',
                  onTap: _openPremium,
                ),
                const SizedBox(height: 12),
              ],
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Booking hari ini',
                        value: '${r.bookingHariIni}',
                        icon: Icons.today_rounded,
                        color: info.deep,
                        softColor: info.soft,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        label: 'Selesai',
                        value: '${r.selesai}',
                        icon: Icons.celebration_rounded,
                        color: AppColors.statusDone,
                        softColor: AppColors.successSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _RevenueRatingCard(
                report: r,
                info: info,
                period: _period,
                revenue: _revenue,
                onPeriod: _setPeriod,
              ),
              const SizedBox(height: 28),
              _SectionTitle(
                icon: Icons.event_available_rounded,
                color: info.color,
                text: info.code == 'PAW_HOTEL'
                    ? 'Tamu hari ini'
                    : 'Jadwal hari ini',
              ),
              const SizedBox(height: 14),
              if (r.jadwalHariIni.isEmpty)
                _EmptyCard(
                  info: info,
                  icon: Icons.event_busy_rounded,
                  message: info.code == 'PAW_HOTEL'
                      ? 'Tidak ada tamu menginap hari ini'
                      : 'Tidak ada jadwal aktif hari ini',
                )
              else
                _SurfaceCard(
                  child: Column(
                    children: [
                      for (int i = 0; i < r.jadwalHariIni.length && i < 5; i++)
                        _TodayRow(
                          booking: r.jadwalHariIni[i],
                          isLast: i == r.jadwalHariIni.length - 1 || i == 4,
                          inServiceLabel: info.inServiceLabel,
                          info: info,
                        ),
                      if (r.jadwalHariIni.length > 5)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            '+${r.jadwalHariIni.length - 5} jadwal lainnya di tab Booking',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 28),
              _SectionTitle(
                icon: Icons.local_fire_department_rounded,
                color: info.color,
                text: 'Layanan Terlaris',
              ),
              const SizedBox(height: 14),
              if (r.rincianPerLayanan.isEmpty)
                _EmptyCard(
                  info: info,
                  icon: Icons.pets_rounded,
                  message: 'Belum ada booking masuk nih',
                )
              else
                _SurfaceCard(child: _TopServices(report: r, info: info)),
              const SizedBox(height: 24),
              if (widget.petshop.status == 'approved')
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: info.soft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.check_circle_rounded,
                            size: 19, color: info.color),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          info.activeMessage,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HeaderBanner extends StatelessWidget {
  final Petshop petshop;
  final MitraTypeInfo info;
  const _HeaderBanner({required this.petshop, required this.info});

  @override
  Widget build(BuildContext context) {
    final logo = petshop.logoUrl;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: info.strongGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: info.color.withValues(alpha: 0.30),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: ClipOval(
              child: logo != null
                  ? Image.network(
                      logo,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Icon(info.icon, color: info.color, size: 28),
                    )
                  : Icon(info.icon, color: info.color, size: 28),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Halo, ${petshop.name}! 👋',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: info.onColor,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(info.icon, size: 12, color: info.deep),
                      const SizedBox(width: 5),
                      Text(
                        info.brand,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: info.deep,
                        ),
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
}

class _NudgeCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color soft;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onTap;

  const _NudgeCard({
    required this.icon,
    required this.color,
    required this.soft,
    required this.title,
    required this.message,
    required this.actionLabel,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: AppColors.textPrimary)),
                const SizedBox(height: 3),
                Text(message, style: Theme.of(context).textTheme.bodyMedium),
                if (onTap != null) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: onTap,
                    child: Text(
                      actionLabel,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Total pendapatan dengan filter periode + rating. Pendapatan dihitung di
/// database (hanya booking selesai, harga saat booking dibuat, hotel per malam).
class _RevenueRatingCard extends StatelessWidget {
  final MitraReport report;
  final MitraTypeInfo info;
  final String period;
  final Future<MitraRevenue> revenue;
  final ValueChanged<String> onPeriod;
  const _RevenueRatingCard({
    required this.report,
    required this.info,
    required this.period,
    required this.revenue,
    required this.onPeriod,
  });

  @override
  Widget build(BuildContext context) {
    final hasRating = report.avgRating != null && report.reviewCount > 0;
    final label = MitraService.revenuePeriods[period] ?? '';
    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.payments_rounded, size: 15, color: info.color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Total pendapatan · $label',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FutureBuilder<MitraRevenue>(
            future: revenue,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PawLoader(size: 16, color: info.color),
                  ),
                );
              }
              if (snap.hasError || snap.data == null) {
                return const Text(
                  'Pendapatan belum bisa dimuat. Tarik layar ke bawah untuk mencoba lagi.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                );
              }
              final r = snap.data!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatRupiah(r.total),
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: info.deep),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'dari ${r.count} booking selesai',
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final e in MitraService.revenuePeriods.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: e.key == period,
                      onSelected: (_) => onPeriod(e.key),
                      showCheckmark: false,
                      selectedColor: info.color,
                      backgroundColor: info.soft,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: e.key == period
                            ? info.onColor
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Hanya booking selesai, harga saat booking dibuat.'
            '${info.code == 'PAW_HOTEL' ? ' Hotel dihitung per malam.' : ''}',
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppColors.divider),
          ),
          Row(
            children: [
              const Icon(Icons.star_rounded,
                  size: 22, color: AppColors.warning),
              const SizedBox(width: 6),
              Text(
                hasRating ? report.avgRating!.toStringAsFixed(1) : '-',
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasRating
                      ? 'Rating dari ${report.reviewCount} ulasan'
                      : 'Belum ada ulasan',
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TodayRow extends StatelessWidget {
  final Booking booking;
  final bool isLast;
  final String inServiceLabel;
  final MitraTypeInfo info;

  /// Tampilkan nama dokter yang menangani (klinik).
  final bool showDoctor;
  const _TodayRow({
    required this.booking,
    required this.isLast,
    required this.inServiceLabel,
    required this.info,
    this.showDoctor = false,
  });

  @override
  Widget build(BuildContext context) {
    final inService = booking.status == 'dilayani';
    final color = inService
        ? AppColors.statusInService
        : booking.status == 'dikonfirmasi'
            ? info.deep
            : AppColors.statusPending;
    final statusText = inService ? inServiceLabel : booking.statusLabel;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
      child: Row(
        children: [
          SizedBox(
            width: 54,
            child: Text(
              booking.isStay
                  ? 'Inap'
                  : booking.slotTime != null && booking.slotTime!.length >= 5
                      ? booking.slotTime!.substring(0, 5)
                      : '-',
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: info.deep),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${booking.catName ?? 'Kucing'} • #${booking.queueNumber ?? '-'}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: AppColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                    booking.isStay
                        ? '${booking.serviceName ?? 'Layanan'} • ${booking.stayLabel}'
                        : booking.serviceName ?? 'Layanan',
                    style: Theme.of(context).textTheme.bodyMedium),
                if (showDoctor && booking.doctorName != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Dokter: ${booking.doctorName}',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: info.deep),
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopServices extends StatelessWidget {
  final MitraReport report;
  final MitraTypeInfo info;
  const _TopServices({required this.report, required this.info});

  @override
  Widget build(BuildContext context) {
    final total =
        report.rincianPerLayanan.fold<int>(0, (a, e) => a + e.value);
    return Column(
      children: report.rincianPerLayanan.map((entry) {
        final isTop = entry.key == report.layananTerlaris;
        final pct = total == 0 ? 0.0 : entry.value / total;
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (isTop)
                    const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Icon(Icons.star_rounded,
                          size: 16, color: AppColors.warning),
                    ),
                  Expanded(
                    child: Text(entry.key,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: AppColors.textPrimary)),
                  ),
                  Text('${entry.value} booking',
                      style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: pct,
                  minHeight: 8,
                  backgroundColor: info.soft,
                  valueColor: AlwaysStoppedAnimation(
                    isTop ? info.color : info.color.withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _SectionTitle(
      {required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.headlineSmall),
      ],
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  final Widget child;
  const _SurfaceCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final MitraTypeInfo info;
  final IconData icon;
  final String message;
  const _EmptyCard(
      {required this.info, required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      child: Column(
        children: [
          const SizedBox(height: 6),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: info.soft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: info.color),
          ),
          const SizedBox(height: 12),
          Text(message, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color softColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.softColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      decoration: BoxDecoration(
        color: softColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: color)),
                const SizedBox(height: 2),
                Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Beranda ADMIN KLINIK. Angka "booking masuk" memakai tanggal booking dibuat
/// (WIB) dan tidak menghitung kedaluwarsa; kartu status memakai 30 hari
/// terakhir. Sengaja tanpa pendapatan dan rating (itu hanya untuk owner).
class ClinicAdminHomeTab extends StatefulWidget {
  final Petshop petshop;
  final VoidCallback? onOpenBookings;
  const ClinicAdminHomeTab({
    super.key,
    required this.petshop,
    this.onOpenBookings,
  });

  @override
  State<ClinicAdminHomeTab> createState() => _ClinicAdminHomeTabState();
}

class _ClinicAdminHomeTabState extends State<ClinicAdminHomeTab> {
  final _service = MitraService();
  late Future<ClinicReport> _future;

  MitraTypeInfo get _info => mitraTypeInfo(widget.petshop.mitraType);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getClinicReport(widget.petshop.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;

    return FutureBuilder<ClinicReport>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(child: PawLoader(size: 26, color: info.color));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Gagal memuat ringkasan: ${snapshot.error}',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                      onPressed: _load, child: const Text('Coba lagi')),
                ],
              ),
            ),
          );
        }
        final r = snapshot.data!;

        Widget pair(Widget a, Widget b) => IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 12),
                  Expanded(child: b),
                ],
              ),
            );

        return RefreshIndicator(
          color: info.color,
          onRefresh: () async => _load(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              _HeaderBanner(petshop: widget.petshop, info: info),
              const SizedBox(height: 16),
              if (r.menunggu > 0) ...[
                _NudgeCard(
                  icon: Icons.notifications_active_rounded,
                  color: AppColors.statusPending,
                  soft: AppColors.warningSoft,
                  title: '${r.menunggu} booking menunggu konfirmasimu',
                  message:
                      'Terima atau tolak sebelum jadwalnya lewat, kalau tidak booking otomatis kedaluwarsa.',
                  actionLabel: 'Lihat booking',
                  onTap: widget.onOpenBookings,
                ),
                const SizedBox(height: 12),
              ],
              _SectionTitle(
                icon: Icons.inbox_rounded,
                color: info.color,
                text: 'Booking masuk',
              ),
              const SizedBox(height: 12),
              pair(
                _StatCard(
                  label: 'Hari ini',
                  value: '${r.hariIni}',
                  icon: Icons.today_rounded,
                  color: info.deep,
                  softColor: info.soft,
                ),
                _StatCard(
                  label: '7 hari terakhir',
                  value: '${r.tujuhHari}',
                  icon: Icons.date_range_rounded,
                  color: AppColors.booking,
                  softColor: AppColors.bookingSoft,
                ),
              ),
              const SizedBox(height: 12),
              pair(
                _StatCard(
                  label: '30 hari terakhir',
                  value: '${r.tigaPuluhHari}',
                  icon: Icons.calendar_month_rounded,
                  color: AppColors.petshop,
                  softColor: AppColors.petshopSoft,
                ),
                _StatCard(
                  label: 'Selesai',
                  value: '${r.selesai}',
                  icon: Icons.celebration_rounded,
                  color: AppColors.statusDone,
                  softColor: AppColors.successSoft,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Dihitung dari tanggal booking masuk, tanpa booking kedaluwarsa.'
                '${r.terjadwal > 0 ? ' ${r.terjadwal} booking terjadwal setelah hari ini.' : ''}',
                style: const TextStyle(
                    fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 22),
              _SectionTitle(
                icon: Icons.donut_small_rounded,
                color: info.color,
                text: 'Status (30 hari terakhir)',
              ),
              const SizedBox(height: 12),
              pair(
                _StatCard(
                  label: 'Aktif',
                  value: '${r.aktif}',
                  icon: Icons.check_circle_rounded,
                  color: AppColors.statusConfirmed,
                  softColor: AppColors.primarySoft,
                ),
                _StatCard(
                  label: 'Menunggu',
                  value: '${r.menunggu}',
                  icon: Icons.hourglass_top_rounded,
                  color: AppColors.statusPending,
                  softColor: AppColors.warningSoft,
                ),
              ),
              const SizedBox(height: 12),
              pair(
                _StatCard(
                  label: 'Ditolak',
                  value: '${r.ditolak}',
                  icon: Icons.block_rounded,
                  color: AppColors.danger,
                  softColor: AppColors.dangerSoft,
                ),
                _StatCard(
                  label: 'Dibatalkan',
                  value: '${r.dibatalkan}',
                  icon: Icons.cancel_rounded,
                  color: AppColors.danger,
                  softColor: AppColors.dangerSoft,
                ),
              ),
              const SizedBox(height: 28),
              _SectionTitle(
                icon: Icons.event_available_rounded,
                color: info.color,
                text: 'Jadwal hari ini',
              ),
              const SizedBox(height: 14),
              if (r.jadwalHariIni.isEmpty)
                _EmptyCard(
                  info: info,
                  icon: Icons.event_busy_rounded,
                  message: 'Tidak ada jadwal aktif hari ini',
                )
              else
                _SurfaceCard(
                  child: Column(
                    children: [
                      for (int i = 0;
                          i < r.jadwalHariIni.length && i < 5;
                          i++)
                        _TodayRow(
                          booking: r.jadwalHariIni[i],
                          isLast: i == r.jadwalHariIni.length - 1 || i == 4,
                          inServiceLabel: info.inServiceLabel,
                          info: info,
                          showDoctor: true,
                        ),
                      if (r.jadwalHariIni.length > 5)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            '+${r.jadwalHariIni.length - 5} jadwal lainnya di tab Booking',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 28),
              _SectionTitle(
                icon: Icons.local_fire_department_rounded,
                color: info.color,
                text: 'Layanan Terlaris',
              ),
              const SizedBox(height: 14),
              if (r.layananTerlaris.isEmpty)
                _EmptyCard(
                  info: info,
                  icon: Icons.pets_rounded,
                  message: 'Belum ada booking masuk nih',
                )
              else
                _SurfaceCard(
                  child: _ClinicTopServices(
                      entries: r.layananTerlaris, info: info),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Layanan terlaris (jumlah booking saja, tanpa harga).
class _ClinicTopServices extends StatelessWidget {
  final List<MapEntry<String, int>> entries;
  final MitraTypeInfo info;
  const _ClinicTopServices({required this.entries, required this.info});

  @override
  Widget build(BuildContext context) {
    final maxValue =
        entries.fold<int>(1, (a, e) => e.value > a ? e.value : a);
    return Column(
      children: [
        for (int i = 0; i < entries.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == entries.length - 1 ? 0 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (i == 0)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Icons.star_rounded,
                            size: 16, color: AppColors.warning),
                      ),
                    Expanded(
                      child: Text(entries[i].key,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textPrimary)),
                    ),
                    Text('${entries[i].value} booking',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: entries[i].value / maxValue,
                    minHeight: 8,
                    backgroundColor: info.soft,
                    valueColor: AlwaysStoppedAnimation(
                      i == 0 ? info.color : info.color.withValues(alpha: 0.4),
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