import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/services/mitra_service.dart';

/// Sama kayak langkah Jam Operasional di wizard pendaftaran, tapi bisa
/// dibuka kapan aja lewat tab Profil buat mitra yang mau update jam bukanya.
class EditOperatingHoursScreen extends StatefulWidget {
  final Petshop petshop;
  const EditOperatingHoursScreen({super.key, required this.petshop});

  @override
  State<EditOperatingHoursScreen> createState() =>
      _EditOperatingHoursScreenState();
}

class _HourEdit {
  final int dayOfWeek;
  bool isClosed;
  bool is24h;
  TimeOfDay? openTime;
  TimeOfDay? closeTime;

  _HourEdit({
    required this.dayOfWeek,
    this.isClosed = false,
    this.is24h = false,
    this.openTime,
    this.closeTime,
  });
}

TimeOfDay? _parseTime(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final parts = raw.split(':');
  if (parts.length < 2) return null;
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

String? _formatTime(TimeOfDay? t) {
  if (t == null) return null;
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';
}

class _EditOperatingHoursScreenState extends State<EditOperatingHoursScreen> {
  final _service = MitraService();
  bool _isLoading = true;
  bool _isSaving = false;
  late List<_HourEdit> _hours;

  @override
  void initState() {
    super.initState();
    // Default 09:00-17:00 supaya hari tanpa data tidak tersimpan kosong.
    _hours = List.generate(
      7,
      (i) => _HourEdit(
        dayOfWeek: i,
        openTime: const TimeOfDay(hour: 9, minute: 0),
        closeTime: const TimeOfDay(hour: 17, minute: 0),
      ),
    );
    _load();
  }

  Future<void> _load() async {
    try {
      final existing = await _service.getOperatingHours(widget.petshop.id);
      for (final h in existing) {
        if (h.dayOfWeek < 0 || h.dayOfWeek > 6) continue;
        _hours[h.dayOfWeek] = _HourEdit(
          dayOfWeek: h.dayOfWeek,
          isClosed: h.isClosed,
          is24h: h.is24h,
          openTime: _parseTime(h.openTime),
          closeTime: _parseTime(h.closeTime),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal memuat: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    final models = _hours
        .map((h) => OperatingHour(
              dayOfWeek: h.dayOfWeek,
              isClosed: h.isClosed,
              is24h: h.is24h,
              openTime: _formatTime(h.openTime),
              closeTime: _formatTime(h.closeTime),
            ))
        .toList();

    final error = OperatingHour.validateWeek(models);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _service.upsertOperatingHours(widget.petshop.id, models);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Jam operasional disimpan (berlaku untuk jadwal baru)')));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Jam Operasional')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: _hours.map((h) {
                final dayName = OperatingHour(dayOfWeek: h.dayOfWeek).dayName;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: h.isClosed
                                  ? AppColors.danger.withValues(alpha: 0.1)
                                  : AppColors.weightAccentSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              dayName,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                                color: h.isClosed
                                    ? AppColors.danger
                                    : AppColors.weightAccent,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text('Libur',
                              style: Theme.of(context).textTheme.bodyMedium),
                          Switch(
                            value: h.isClosed,
                            activeThumbColor: AppColors.danger,
                            onChanged: (v) => setState(() {
                              h.isClosed = v;
                              if (v) h.is24h = false;
                            }),
                          ),
                        ],
                      ),
                      if (!h.isClosed) ...[
                        Row(
                          children: [
                            Text('Buka 24 Jam',
                                style: Theme.of(context).textTheme.bodyMedium),
                            Switch(
                              value: h.is24h,
                              activeThumbColor: AppColors.primary,
                              onChanged: (v) => setState(() => h.is24h = v),
                            ),
                            const Spacer(),
                          ],
                        ),
                        if (!h.is24h)
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    final t = await showTimePicker(
                                      context: context,
                                      initialTime: h.openTime ??
                                          const TimeOfDay(hour: 9, minute: 0),
                                    );
                                    if (t != null) {
                                      setState(() => h.openTime = t);
                                    }
                                  },
                                  child: Text(h.openTime == null
                                      ? 'Jam Buka'
                                      : h.openTime!.format(context)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () async {
                                    final t = await showTimePicker(
                                      context: context,
                                      initialTime: h.closeTime ??
                                          const TimeOfDay(
                                              hour: 17, minute: 0),
                                    );
                                    if (t != null) {
                                      setState(() => h.closeTime = t);
                                    }
                                  },
                                  child: Text(h.closeTime == null
                                      ? 'Jam Tutup'
                                      : h.closeTime!.format(context)),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(20),
        child: ElevatedButton(
          onPressed: _isSaving || _isLoading ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Text('Simpan Jam Operasional'),
        ),
      ),
    );
  }
}