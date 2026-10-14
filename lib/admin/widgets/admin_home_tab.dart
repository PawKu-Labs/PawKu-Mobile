import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/admin/services/admin_service.dart';
import 'package:pawku/admin/widgets/admin_charts.dart';

/// FR-28: memonitor aktivitas keseluruhan sistem
/// (statistik pengguna, aktivitas penggunaan aplikasi, dan transaksi).
class AdminHomeTab extends StatefulWidget {
  const AdminHomeTab({super.key});

  @override
  State<AdminHomeTab> createState() => _AdminHomeTabState();
}

class _AdminHomeTabState extends State<AdminHomeTab> {
  final _service = AdminService();

  AdminStats? _stats;
  AdminTrends? _trends;
  int _days = 7;
  bool _trendsLoading = false;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Dipakai buat load awal, pull-to-refresh, dan tombol coba lagi.
  /// Data lama tetap tampil selama refresh, jadi layar gak kedip jadi
  /// spinner penuh.
  Future<void> _load() async {
    if (_stats == null) setState(() => _loading = true);
    try {
      final r = await Future.wait<Object>([
        _service.getStats(),
        _service.getTrends(days: _days),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = r[0] as AdminStats;
        _trends = r[1] as AdminTrends;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  /// Ganti rentang grafik (7 / 30 hari) tanpa muat ulang statistik lain.
  Future<void> _changeRange(int days) async {
    if (days == _days) return;
    setState(() {
      _days = days;
      _trendsLoading = true;
    });
    try {
      final t = await _service.getTrends(days: days);
      if (!mounted) return;
      setState(() {
        _trends = t;
        _trendsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _trendsLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _stats == null) {
      return const Center(child: CircularProgressIndicator());
    }

    // Error pas belum ada data sama sekali: tampilkan pesan + coba lagi,
    // tetap bisa pull-to-refresh.
    if (_stats == null) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(height: MediaQuery.of(context).size.height * 0.3),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Icon(Icons.error_outline_rounded,
                      size: 40, color: AppColors.danger),
                  const SizedBox(height: 12),
                  Text('Gagal memuat statistik\n$_error',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final s = _stats!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // Header full-bleed dengan padding top dihitung manual dari
          // MediaQuery — sengaja gak cuma ngandelin SafeArea, biar
          // gak ada lagi kasus judul numpuk sama jam/status bar.
          _HeaderBanner(pendingCount: s.petshopPending),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- Pengguna ----------
                const _SectionLabel('Statistik Pengguna'),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Total Pengguna',
                      value: '${s.totalUsers}',
                      icon: Icons.groups_rounded,
                      color: AppColors.primary,
                      colorSoft: AppColors.primarySoft),
                  _StatCard(
                      label: 'Pemilik Kucing',
                      value: '${s.totalOwners}',
                      icon: Icons.pets_rounded,
                      color: AppColors.pregnancy,
                      colorSoft: AppColors.pregnancySoft),
                ]),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Mitra Petshop',
                      value: '${s.totalMitra}',
                      icon: Icons.storefront_rounded,
                      color: AppColors.petshop,
                      colorSoft: AppColors.petshopSoft),
                  _StatCard(
                      label: 'Admin',
                      value: '${s.totalAdmins}',
                      icon: Icons.admin_panel_settings_rounded,
                      color: AppColors.bathing,
                      colorSoft: AppColors.bathingSoft),
                ]),
                const SizedBox(height: 24),

                // ---------- Aktivitas 7 hari ----------
                const _SectionLabel('Aktivitas 7 Hari Terakhir'),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Pengguna Baru',
                      value: '${s.newUsersLast7Days}',
                      icon: Icons.person_add_alt_1_rounded,
                      color: AppColors.primary,
                      colorSoft: AppColors.primarySoft),
                  _StatCard(
                      label: 'Booking Baru',
                      value: '${s.bookingsLast7Days}',
                      icon: Icons.event_available_rounded,
                      color: AppColors.booking,
                      colorSoft: AppColors.bookingSoft),
                  _StatCard(
                      label: 'Kucing Baru',
                      value: '${s.newCatsLast7Days}',
                      icon: Icons.pets_rounded,
                      color: AppColors.pregnancy,
                      colorSoft: AppColors.pregnancySoft),
                ]),
                const SizedBox(height: 24),

                // ---------- Transaksi (booking) ----------
                const _SectionLabel('Transaksi (Booking)'),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Total Transaksi',
                      value: '${s.totalBookings}',
                      icon: Icons.receipt_long_rounded,
                      color: AppColors.booking,
                      colorSoft: AppColors.bookingSoft),
                  _StatCard(
                      label: 'Profil Kucing',
                      value: '${s.totalCats}',
                      icon: Icons.pets_rounded,
                      color: AppColors.pregnancy,
                      colorSoft: AppColors.pregnancySoft),
                ]),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Menunggu',
                      value: '${s.bookingsMenunggu}',
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.warning,
                      colorSoft: AppColors.feedingSoft),
                  _StatCard(
                      label: 'Diterima',
                      value: '${s.bookingsDiterima}',
                      icon: Icons.thumb_up_alt_rounded,
                      color: AppColors.petshop,
                      colorSoft: AppColors.petshopSoft),
                  _StatCard(
                      label: 'Selesai',
                      value: '${s.bookingsSelesai}',
                      icon: Icons.check_circle_rounded,
                      color: AppColors.success,
                      colorSoft: AppColors.weightAccentSoft),
                ]),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Ditolak',
                      value: '${s.bookingsDitolak}',
                      icon: Icons.cancel_rounded,
                      color: AppColors.danger,
                      colorSoft: AppColors.vaccineSoft),
                  _StatCard(
                      label: 'Kedaluwarsa',
                      value: '${s.bookingsKedaluwarsa}',
                      icon: Icons.timer_off_rounded,
                      color: AppColors.textSecondary,
                      colorSoft: AppColors.background),
                  const SizedBox.shrink(),
                ]),
                const SizedBox(height: 24),

                // ---------- Grafik & tren ----------
                Row(
                  children: [
                    const Expanded(child: _SectionLabel('Grafik & Tren')),
                    for (final d in const [7, 30])
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          label: Text('$d hari',
                              style: const TextStyle(fontSize: 11.5)),
                          selected: _days == d,
                          selectedColor: AppColors.primarySoft,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => _changeRange(d),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_trendsLoading) ...[
                  const LinearProgressIndicator(minHeight: 2),
                  const SizedBox(height: 10),
                ],
                if (_trends != null) ...[
                  ChartCard(
                    title: 'Booking per Hari',
                    subtitle: 'Transaksi yang tercatat, $_days hari terakhir',
                    child: BarTrendChart(
                      dates: _trends!.days,
                      values: _trends!.bookings,
                      color: AppColors.booking,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ChartCard(
                    title: 'Pengguna Baru per Hari',
                    subtitle: 'Pendaftaran akun, $_days hari terakhir',
                    child: LineTrendChart(
                      dates: _trends!.days,
                      values: _trends!.newUsers,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                ChartCard(
                  title: 'Komposisi Status Booking',
                  subtitle: 'Seluruh transaksi sepanjang waktu',
                  child: DonutChart(
                    centerLabel: 'booking',
                    slices: [
                      DonutSlice('Menunggu', s.bookingsMenunggu, AppColors.warning),
                      DonutSlice('Diterima', s.bookingsDiterima, AppColors.petshop),
                      DonutSlice('Selesai', s.bookingsSelesai, AppColors.success),
                      DonutSlice('Ditolak', s.bookingsDitolak, AppColors.danger),
                      DonutSlice(
                          'Kedaluwarsa', s.bookingsKedaluwarsa, AppColors.textSecondary),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ---------- Status petshop ----------
                const _SectionLabel('Status Petshop'),
                const SizedBox(height: 10),
                _StatRow(children: [
                  _StatCard(
                      label: 'Disetujui',
                      value: '${s.petshopApproved}',
                      icon: Icons.check_circle_rounded,
                      color: AppColors.success,
                      colorSoft: AppColors.weightAccentSoft),
                  _StatCard(
                      label: 'Menunggu',
                      value: '${s.petshopPending}',
                      icon: Icons.hourglass_top_rounded,
                      color: AppColors.warning,
                      colorSoft: AppColors.feedingSoft),
                  _StatCard(
                      label: 'Ditolak',
                      value: '${s.petshopRejected}',
                      icon: Icons.cancel_rounded,
                      color: AppColors.danger,
                      colorSoft: AppColors.vaccineSoft),
                ]),

                if (s.petshopPending > 0) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.feedingSoft,
                      borderRadius: BorderRadius.circular(20),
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
                          child: const Icon(Icons.notifications_active_rounded,
                              color: AppColors.warning, size: 18),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${s.petshopPending} petshop menunggu persetujuan kamu di tab Persetujuan',
                            style: Theme.of(context).textTheme.bodyMedium,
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
    );
  }
}

/// Baris kartu dengan lebar sama rata. Slot kosong ([SizedBox.shrink])
/// tetap makan ruang, jadi kartu di baris terakhir gak melebar sendiri.
class _StatRow extends StatelessWidget {
  final List<Widget> children;
  const _StatRow({required this.children});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(const SizedBox(width: 10));
      items.add(Expanded(child: children[i]));
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    );
  }
}

/// Banner gradient full-bleed di atas — ganti dari Row polos yang
/// ketiban status bar. Padding atasnya dihitung eksplisit dari
/// MediaQuery, bukan cuma SafeArea, biar aman di semua device.
class _HeaderBanner extends StatelessWidget {
  final int pendingCount;
  const _HeaderBanner({required this.pendingCount});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 20,
        20,
        26,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, const Color(0xFF9775FA)],
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.dashboard_rounded,
                color: Colors.white, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Monitoring Sistem',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Statistik pengguna, aktivitas, dan transaksi',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (pendingCount > 0)
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$pendingCount baru',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 16,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(text,
            style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color colorSoft;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.colorSoft,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: colorSoft, shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(height: 10),
          Text(value,
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary),
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}