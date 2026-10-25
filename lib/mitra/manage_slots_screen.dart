import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/paw_loader.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/mitra_type_style.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// FR-23: jadwal layanan. Satu jadwal = tanggal + rentang jam + kuota,
/// misalnya 13:30 - 17:30 dengan kuota 4 pelanggan.
///
/// [mitraType] (mitras.mitra_type) menentukan warna layar: kuning / pink /
/// ungu / biru, sama dengan kartu di tab Layanan. Kirim
/// `mitraType: petshop.mitraType` dari layar yang membukanya.
class ManageSlotsScreen extends StatefulWidget {
  final PetshopService service;
  final String mitraType;
  const ManageSlotsScreen({
    super.key,
    required this.service,
    this.mitraType = 'PAW_SHOP',
  });

  @override
  State<ManageSlotsScreen> createState() => _ManageSlotsScreenState();
}

class _ManageSlotsScreenState extends State<ManageSlotsScreen> {
  final _service = MitraService();
  late Future<List<ServiceSlot>> _future;

  MitraTypeInfo get _info => mitraTypeInfo(widget.mitraType);

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  static const _dayShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _future = _service.getSlots(widget.service.id);
    });
  }

  // ---------- helper ----------
  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _fmtDb(TimeOfDay t) => '${_fmt(t)}:00';

  String _dateLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  TimeOfDay _parseTime(String t) {
    final p = t.split(':');
    return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
  }

  /// Tanggal hari ini menurut WIB (sama dengan acuan database).
  DateTime _todayWib() {
    final n = ServiceSlot.nowWib;
    return DateTime(n.year, n.month, n.day);
  }

  /// Jam selesai di tanggal itu sudah lewat (WIB)?
  bool _isEnded(DateTime date, TimeOfDay end) {
    final endAt =
        DateTime.utc(date.year, date.month, date.day, end.hour, end.minute);
    return !ServiceSlot.nowWib.isBefore(endAt);
  }

  Future<TimeOfDay?> _pickTime(BuildContext ctx, TimeOfDay initial) {
    return showTimePicker(
      context: ctx,
      initialTime: initial,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  void _reportResult(AddSlotsResult r) {
    if (!mounted) return;
    final String msg;
    if (r.failed.isEmpty) {
      msg = r.created.length == 1
          ? 'Jadwal berhasil dibuat'
          : '${r.created.length} jadwal berhasil dibuat';
    } else if (r.created.isEmpty) {
      msg = 'Gagal membuat jadwal: ${r.failed.first.reason}';
    } else {
      msg = '${r.created.length} jadwal dibuat, ${r.failed.length} dilewati: '
          '${r.failed.first.reason}';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 6)),
    );
  }

  // ---------- tambah jadwal ----------
  /// Pintu masuk tombol "+ Jadwal": kalau sudah pernah punya jadwal,
  /// tawarkan salin jadwal sebelumnya atau atur manual.
  Future<void> _openAddMenu() async {
    List<ScheduleTemplate> templates = [];
    try {
      templates = await _service.getScheduleTemplates(widget.service.id);
    } catch (_) {
      // gagal ambil jadwal lama -> langsung ke input manual
    }
    if (!mounted) return;

    if (templates.isEmpty) {
      await _openManualDialog();
      return;
    }

    final info = _info;
    final choice = await showModalBottomSheet<Object>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 16),
                Text('Tambah Jadwal',
                    style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(
                  'Pakai lagi jadwal sebelumnya, tinggal pilih tanggalnya.',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                ...templates.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: info.soft,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => Navigator.pop(ctx, t),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          child: Row(
                            children: [
                              Icon(Icons.content_copy_rounded,
                                  size: 20, color: info.deep),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(t.label,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5)),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Kuota ${t.maxCapacity} • '
                                      'terakhir ${_shortDate(t.lastDate)}',
                                      style:
                                          Theme.of(ctx).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded,
                                  color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(ctx, 'manual'),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.edit_calendar_rounded,
                              size: 20, color: AppColors.textSecondary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Atur manual',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5)),
                                const SizedBox(height: 2),
                                Text(
                                  'Tentukan sendiri tanggal, jam mulai, jam selesai, dan kuota',
                                  style: Theme.of(ctx).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: AppColors.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (!mounted) return;
    if (choice is ScheduleTemplate) {
      await _openCopyDialog(choice);
    } else if (choice == 'manual') {
      await _openManualDialog();
    }
  }

  /// Salin jadwal lama ke satu atau beberapa tanggal baru.
  Future<void> _openCopyDialog(ScheduleTemplate t) async {
    final info = _info;
    final today = _todayWib();
    final end = _parseTime(t.endTime);
    final selected = <DateTime>{};
    final extra = <DateTime>{};

    final dates = await showDialog<List<DateTime>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final days = <DateTime>{
            for (var i = 0; i < 14; i++)
              DateTime(today.year, today.month, today.day + i),
            ...extra,
          }.toList()
            ..sort();

          String chipLabel(DateTime d) {
            final diff = d.difference(today).inDays;
            if (diff == 0) return 'Hari ini';
            if (diff == 1) return 'Besok';
            return '${_dayShort[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
          }

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: info.soft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.content_copy_rounded,
                              color: info.deep),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Pakai Jadwal Ini',
                              style: Theme.of(ctx).textTheme.headlineSmall),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: info.soft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 18, color: info.deep),
                          const SizedBox(width: 10),
                          Text(
                            '${t.label} • kuota ${t.maxCapacity}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: info.deep),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Pilih tanggal (boleh lebih dari satu)',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: days.map((d) {
                        final ended = _isEnded(d, end);
                        return FilterChip(
                          label: Text(chipLabel(d),
                              style: const TextStyle(fontSize: 12)),
                          selected: selected.contains(d),
                          selectedColor: info.color.withValues(alpha: 0.25),
                          checkmarkColor: info.deep,
                          onSelected: ended
                              ? null
                              : (v) => setDialog(() {
                                    if (v) {
                                      selected.add(d);
                                    } else {
                                      selected.remove(d);
                                    }
                                  }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        style:
                            TextButton.styleFrom(foregroundColor: info.deep),
                        onPressed: () async {
                          final p = await showDatePicker(
                            context: ctx,
                            initialDate: today,
                            firstDate: today,
                            lastDate: today.add(const Duration(days: 90)),
                          );
                          if (p == null) return;
                          final d = DateTime(p.year, p.month, p.day);
                          if (_isEnded(d, end)) return;
                          setDialog(() {
                            extra.add(d);
                            selected.add(d);
                          });
                        },
                        icon: const Icon(Icons.calendar_month_rounded,
                            size: 18),
                        label: const Text('Tanggal lain...'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: info.color,
                              foregroundColor: info.onColor,
                            ),
                            onPressed: selected.isEmpty
                                ? null
                                : () => Navigator.pop(
                                    ctx, selected.toList()..sort()),
                            child: Text(selected.isEmpty
                                ? 'Buat Jadwal'
                                : 'Buat ${selected.length} Jadwal'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (dates == null || dates.isEmpty) return;
    final result = await _service.addSlotsForDates(
      serviceId: widget.service.id,
      dates: dates,
      startTime: t.startTime,
      endTime: t.endTime,
      maxCapacity: t.maxCapacity,
    );
    _reportResult(result);
    _load();
  }

  /// Input manual: satu tanggal, jam mulai, jam selesai, dan kuota.
  Future<void> _openManualDialog() async {
    final info = _info;
    final today = _todayWib();
    DateTime date = DateTime(today.year, today.month, today.day + 1);
    TimeOfDay start = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay end = const TimeOfDay(hour: 12, minute: 0);
    int capacity = 3;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) {
          final invalidRange =
              (end.hour * 60 + end.minute) <= (start.hour * 60 + start.minute);
          final ended = !invalidRange && _isEnded(date, end);
          final blocked = invalidRange || ended;

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: info.soft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.edit_calendar_rounded,
                              color: info.deep),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Atur Jadwal',
                              style: Theme.of(ctx).textTheme.headlineSmall),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _PickerTile(
                      icon: Icons.calendar_today_rounded,
                      label: 'Tanggal',
                      value: _dateLabel(date),
                      info: info,
                      onTap: () async {
                        final p = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: today,
                          lastDate: today.add(const Duration(days: 90)),
                        );
                        if (p != null) {
                          setDialog(
                              () => date = DateTime(p.year, p.month, p.day));
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _PickerTile(
                            icon: Icons.play_arrow_rounded,
                            label: 'Jam mulai',
                            value: _fmt(start),
                            info: info,
                            onTap: () async {
                              final p = await _pickTime(ctx, start);
                              if (p != null) setDialog(() => start = p);
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _PickerTile(
                            icon: Icons.stop_rounded,
                            label: 'Jam selesai',
                            value: _fmt(end),
                            info: info,
                            onTap: () async {
                              final p = await _pickTime(ctx, end);
                              if (p != null) setDialog(() => end = p);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.divider),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text('Kuota pelanggan',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5)),
                          ),
                          _StepperButton(
                            icon: Icons.remove_rounded,
                            info: info,
                            onTap: capacity > 1
                                ? () => setDialog(() => capacity--)
                                : null,
                          ),
                          SizedBox(
                            width: 32,
                            child: Text(
                              '$capacity',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15.5),
                            ),
                          ),
                          _StepperButton(
                            icon: Icons.add_rounded,
                            info: info,
                            onTap: () => setDialog(() => capacity++),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (invalidRange)
                      const _InfoBox(
                        icon: Icons.error_outline_rounded,
                        color: AppColors.danger,
                        text: 'Jam selesai harus setelah jam mulai.',
                      )
                    else if (ended)
                      const _InfoBox(
                        icon: Icons.error_outline_rounded,
                        color: AppColors.danger,
                        text: 'Jam selesai sudah lewat, jadwal ini tidak bisa '
                            'dipesan. Pilih tanggal atau jam yang masih ke depan.',
                      )
                    else
                      const _InfoBox(
                        icon: Icons.info_outline_rounded,
                        color: AppColors.textSecondary,
                        text: 'Pemilik kucing bisa memesan selama jadwal '
                            'terbuka, sampai jam selesai atau kuota penuh.',
                      ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: info.color,
                              foregroundColor: info.onColor,
                            ),
                            onPressed:
                                blocked ? null : () => Navigator.pop(ctx, true),
                            child: const Text('Simpan'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (saved != true) return;
    final result = await _service.addSlotsForDates(
      serviceId: widget.service.id,
      dates: [date],
      startTime: _fmtDb(start),
      endTime: _fmtDb(end),
      maxCapacity: capacity,
    );
    _reportResult(result);
    _load();
  }

  // ---------- hapus jadwal ----------
  Future<void> _delete(ServiceSlot s) async {
    if (s.bookedCount > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Jadwal ini sudah ada yang booking, tidak bisa dihapus')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jadwal'),
        content: Text(
            'Hapus jadwal ${s.rangeLabel} tanggal ${s.date.day}/${s.date.month}?'),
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
      await _service.deleteSlot(s.id);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus: $e'),
            duration: const Duration(seconds: 8),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Jadwal — ${widget.service.name}'),
        backgroundColor: AppColors.background,
        scrolledUnderElevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: info.color,
        foregroundColor: info.onColor,
        onPressed: _openAddMenu,
        icon: const Icon(Icons.add),
        label: const Text('Jadwal',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: FutureBuilder<List<ServiceSlot>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: PawLoader(size: 26, color: info.color));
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
                        color: info.soft,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.event_available_rounded,
                          size: 38, color: info.color),
                    ),
                    const SizedBox(height: 18),
                    Text('Belum ada jadwal',
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Buka jadwal beserta rentang jam dan kuotanya\nsupaya pemilik kucing bisa memesan layanan ini',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final grouped = <String, List<ServiceSlot>>{};
          for (final s in list) {
            final key = '${s.date.year}-${s.date.month}-${s.date.day}';
            grouped.putIfAbsent(key, () => []).add(s);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
            children: [
              const _InfoBox(
                icon: Icons.info_outline_rounded,
                color: AppColors.textSecondary,
                text: 'Pemilik kucing bisa memesan selama jadwal terbuka, '
                    'sampai jam selesai atau kuota penuh. Setelah jam selesai, '
                    'booking yang belum kamu setujui kedaluwarsa otomatis.',
              ),
              const SizedBox(height: 8),
              ...grouped.entries.map((entry) {
                final d = entry.value.first.date;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10, top: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 4,
                            height: 16,
                            decoration: BoxDecoration(
                              color: info.color,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _dateLabel(d),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                    ...entry.value.map((s) {
                      final closed = s.isClosed;
                      final running = s.isRunning;

                      final accent = closed
                          ? AppColors.textSecondary
                          : (s.isFull ? AppColors.danger : info.deep);

                      final fill = s.isFull
                          ? 'Penuh (${s.bookedCount}/${s.maxCapacity})'
                          : 'Terisi ${s.bookedCount}/${s.maxCapacity}';
                      final String statusText;
                      if (closed) {
                        statusText =
                            'Sudah selesai • Terisi ${s.bookedCount}/${s.maxCapacity}';
                      } else if (running) {
                        statusText = 'Sedang dibuka • $fill';
                      } else {
                        statusText = fill;
                      }

                      final IconData icon = closed
                          ? Icons.timer_off_rounded
                          : (s.isFull
                              ? Icons.event_busy_rounded
                              : Icons.event_available_rounded);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: accent.withValues(alpha: 0.2)),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.08),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 2),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: closed || s.isFull
                                  ? accent.withValues(alpha: 0.12)
                                  : info.soft,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(icon, color: accent, size: 20),
                          ),
                          title: Text(s.rangeLabel,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 14.5)),
                          subtitle: Text(
                            statusText,
                            style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w600,
                                fontSize: 12),
                          ),
                          // Jadwal yang sudah selesai tidak bisa dipesan lagi
                          // dan hilang dari daftar ini besok, jadi tidak
                          // perlu dihapus (riwayat bookingnya tetap aman).
                          trailing: closed
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded,
                                      size: 20,
                                      color: AppColors.textSecondary),
                                  onPressed: () => _delete(s),
                                ),
                        ),
                      );
                    }),
                    const SizedBox(height: 4),
                  ],
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

/// Kotak pilihan (ikon + label kecil + nilai) untuk tanggal & jam.
class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final MitraTypeInfo info;
  final VoidCallback onTap;
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.info,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: info.soft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: info.deep),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text(value,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kotak informasi kecil (ikon + teks) buat catatan & peringatan.
class _InfoBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _InfoBox({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12, height: 1.4, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final MitraTypeInfo info;
  final VoidCallback? onTap;
  const _StepperButton({
    required this.icon,
    required this.info,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: enabled
                ? info.soft
                : AppColors.dotInactive.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 17,
            color: enabled ? info.deep : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}