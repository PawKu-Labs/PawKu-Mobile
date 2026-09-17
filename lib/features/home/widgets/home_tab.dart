import 'package:flutter/material.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';
import 'package:pawku/features/cat_profile/services/cat_service.dart';
import 'package:pawku/features/cat_profile/cat_list_screen.dart';
import 'package:pawku/features/health_tracker/models/health_models.dart';
import 'package:pawku/features/health_tracker/services/health_service.dart';
import 'package:pawku/features/health_tracker/health_detail_screen.dart';
import 'package:pawku/features/health_tracker/weight_screen.dart';
import 'package:pawku/features/health_tracker/vaccine_screen.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/features/booking/services/booking_service.dart';
import 'package:pawku/features/booking/petshop_list_screen.dart';
import 'package:pawku/features/booking/booking_history_screen.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _catService = CatService();
  final _healthService = HealthService();
  final _bookingService = BookingService();
  late Future<_HomeData> _dataFuture;
  int _activeCatIndex = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    setState(() {
      _dataFuture = _fetchHomeData();
    });
  }

  Future<_HomeData> _fetchHomeData() async {
    final userId = supabase.auth.currentUser?.id;
    String username = 'Sobat Pawku';
    if (userId != null) {
      final profile = await supabase
          .from('profiles')
          .select('username')
          .eq('id', userId)
          .maybeSingle();
      if (profile != null && profile['username'] != null) {
        username = profile['username'] as String;
      }
    }

    final cats = await _catService.getMyCats();
    final lastBooking = await _bookingService.getLatestBooking();
    final shops = await _bookingService.searchPetshops();

    if (cats.isEmpty) {
      return _HomeData(
        username: username,
        cats: const [],
        lastBooking: lastBooking,
        petshops: shops,
      );
    }

    if (_activeCatIndex >= cats.length) _activeCatIndex = 0;
    final active = cats[_activeCatIndex];

    final obesity = await _healthService.calculateObesity(active);
    final vaccine = await _healthService.getUpcomingVaccine(active.id!);
    final latest = await _healthService.getLatestWeight(active.id!);

    return _HomeData(
      username: username,
      cats: cats,
      obesity: obesity,
      upcomingVaccine: vaccine,
      latestWeight: latest,
      lastBooking: lastBooking,
      petshops: shops,
    );
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => screen));
    _loadData();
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

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_HomeData>(
      future: _dataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Gagal memuat: ${snapshot.error}'));
        }
        final data = snapshot.data!;
        final hasCats = data.cats.isNotEmpty;
        final activeCat = hasCats ? data.cats[_activeCatIndex] : null;

        return RefreshIndicator(
          onRefresh: () async => _loadData(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Text('Hai, ${data.username}!',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text('Yuk rawat paw-mu hari ini',
                  style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 18),

              if (!hasCats)
                _EmptyCatsCard(
                  onAddCat: () => _go(const CatListScreen()),
                )
              else
                _CatCarousel(
                  cats: data.cats,
                  activeIndex: _activeCatIndex,
                  onPageChanged: (i) {
                    setState(() => _activeCatIndex = i);
                    _loadData();
                  },
                  onTapCat: (cat) => _go(HealthDetailScreen(cat: cat)),
                ),

              if (hasCats) ...[
                const SizedBox(height: 24),
                Text('Hari ini',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.monitor_weight_outlined,
                        title: 'Update Berat',
                        subtitle: data.latestWeight != null
                            ? 'Terakhir ${data.latestWeight!.weightKg} kg'
                            : 'Belum ada catatan',
                        color: AppColors.weightAccent,
                        colorSoft: AppColors.weightAccentSoft,
                        onTap: () => _go(WeightScreen(cat: activeCat!)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickActionCard(
                        icon: Icons.vaccines_outlined,
                        title: 'Vaksin',
                        subtitle: data.upcomingVaccine?.daysUntilDue != null
                            ? '${data.upcomingVaccine!.daysUntilDue} hari lagi'
                            : 'Belum ada jadwal',
                        color: AppColors.vaccine,
                        colorSoft: AppColors.vaccineSoft,
                        onTap: () => _go(VaccineScreen(cat: activeCat!)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                Text('Kesehatan ${activeCat!.name}',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 10),
                Card(
                  child: Column(
                    children: [
                      _HealthRow(
                        icon: Icons.monitor_weight_outlined,
                        color: AppColors.weightAccent,
                        label: 'Berat badan',
                        value: data.latestWeight != null
                            ? '${data.latestWeight!.weightKg} kg'
                            : 'Belum ada',
                      ),
                      const Divider(height: 1),
                      _HealthRow(
                        icon: Icons.favorite_border,
                        color: AppColors.vaccine,
                        label: 'Status kesehatan',
                        value: data.obesity?.label ?? 'Belum ada',
                        valueColor: data.obesity != null
                            ? _statusColor(data.obesity!.status)
                            : null,
                      ),
                      const Divider(height: 1),
                      _HealthRow(
                        icon: Icons.edit_calendar_outlined,
                        color: AppColors.bathing,
                        label: 'Vaksin berikutnya',
                        value: data.upcomingVaccine?.nextDueDate != null
                            ? '${data.upcomingVaccine!.nextDueDate!.day}/${data.upcomingVaccine!.nextDueDate!.month}/${data.upcomingVaccine!.nextDueDate!.year}'
                            : 'Belum ada',
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () =>
                                _go(HealthDetailScreen(cat: activeCat)),
                            child: const Text('Lihat detail kesehatan'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              Text('Aktivitas Terakhir',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (data.lastBooking == null)
                const _EmptyStateTile(text: 'Belum ada aktivitas booking')
              else
                _LastBookingCard(
                  booking: data.lastBooking!,
                  onTap: () => _go(const BookingHistoryScreen()),
                ),

              const SizedBox(height: 24),
              Text('Pet center terdekat',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 10),
              if (data.petshops.isEmpty)
                const _EmptyStateTile(
                  text: 'Belum ada petshop terdaftar.\n'
                      'Petshop baru perlu disetujui admin dulu.',
                )
              else ...[
                ...data.petshops.take(2).map(
                      (shop) => _PetshopMiniCard(
                        petshop: shop,
                        onTap: () => _go(const PetshopListScreen()),
                      ),
                    ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _go(const PetshopListScreen()),
                    child: const Text('Temukan petshop lainnya'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _HomeData {
  final String username;
  final List<Cat> cats;
  final ObesityResult? obesity;
  final VaccineRecord? upcomingVaccine;
  final WeightLog? latestWeight;
  final Booking? lastBooking;
  final List<Petshop> petshops;

  _HomeData({
    required this.username,
    required this.cats,
    this.obesity,
    this.upcomingVaccine,
    this.latestWeight,
    this.lastBooking,
    this.petshops = const [],
  });
}

class _LastBookingCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onTap;
  const _LastBookingCard({required this.booking, required this.onTap});

  Color _statusColor(String status) {
    switch (status) {
      case 'menunggu':
        return AppColors.warning;
      case 'dilayani':
        return AppColors.primary;
      case 'selesai':
        return AppColors.success;
      default:
        return AppColors.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.bookingSoft,
                child: Icon(Icons.receipt_long_outlined,
                    size: 18, color: AppColors.booking),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.serviceName ?? 'Layanan',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(
                      '${booking.petshopName ?? 'Petshop'} • ${booking.catName ?? 'Kucing'}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor(booking.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  booking.statusLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _statusColor(booking.status),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PetshopMiniCard extends StatelessWidget {
  final Petshop petshop;
  final VoidCallback onTap;
  const _PetshopMiniCard({required this.petshop, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.petshopSoft,
                  borderRadius: BorderRadius.circular(10),
                  image: petshop.photoUrl != null
                      ? DecorationImage(
                          image: NetworkImage(petshop.photoUrl!),
                          fit: BoxFit.cover)
                      : null,
                ),
                child: petshop.photoUrl == null
                    ? const Icon(Icons.storefront_outlined,
                        size: 20, color: AppColors.petshop)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(petshop.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14)),
                    if (petshop.address != null)
                      Text(petshop.address!,
                          style: Theme.of(context).textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right,
                  color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatCarousel extends StatefulWidget {
  final List<Cat> cats;
  final int activeIndex;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<Cat> onTapCat;

  const _CatCarousel({
    required this.cats,
    required this.activeIndex,
    required this.onPageChanged,
    required this.onTapCat,
  });

  @override
  State<_CatCarousel> createState() => _CatCarouselState();
}

class _CatCarouselState extends State<_CatCarousel> {
  late final PageController _controller =
      PageController(initialPage: widget.activeIndex);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 112,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.cats.length,
            onPageChanged: widget.onPageChanged,
            itemBuilder: (context, i) {
              final cat = widget.cats[i];
              return GestureDetector(
                onTap: () => widget.onTapCat(cat),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: AppColors.primarySoft,
                          backgroundImage: cat.photoUrl != null
                              ? NetworkImage(cat.photoUrl!)
                              : null,
                          child: cat.photoUrl == null
                              ? const Icon(Icons.pets,
                                  color: AppColors.primary)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                cat.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16),
                              ),
                              const SizedBox(height: 2),
                              Text(cat.breed ?? 'Ras tidak diketahui',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium),
                              Text(cat.ageLabel,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right,
                            color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (widget.cats.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              widget.cats.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: widget.activeIndex == i ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: widget.activeIndex == i
                      ? AppColors.primary
                      : AppColors.dotInactive,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyCatsCard extends StatelessWidget {
  final VoidCallback onAddCat;
  const _EmptyCatsCard({required this.onAddCat});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.pets, size: 40, color: AppColors.primary),
            const SizedBox(height: 12),
            Text('Belum ada kucing terdaftar',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Tambahkan profil kucing dulu buat mulai\nmemantau kesehatannya',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
                onPressed: onAddCat, child: const Text('Tambah Kucing')),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final Color colorSoft;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.colorSoft,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 10),
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _HealthRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final Color? valueColor;

  const _HealthRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: Icon(icon, color: color, size: 20),
      title: Text(label, style: const TextStyle(fontSize: 14)),
      trailing: Text(
        value,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: valueColor ?? AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _EmptyStateTile extends StatelessWidget {
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyStateTile({required this.text, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(text,
                style: Theme.of(context).textTheme.bodyMedium,
                textAlign: TextAlign.center),
            if (actionLabel != null) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                    onPressed: onAction, child: Text(actionLabel!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}