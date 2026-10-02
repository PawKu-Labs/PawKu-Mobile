import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

/// Kalkulator Kehamilan Kucing.
/// Masukkan tanggal kawin, hasil langsung muncul:
/// perkiraan lahir, paling awal, dan paling lambat.
class PregnancyScreen extends StatefulWidget {
  final Cat cat;
  const PregnancyScreen({super.key, required this.cat});

  @override
  State<PregnancyScreen> createState() => _PregnancyScreenState();
}

class _PregnancyScreenState extends State<PregnancyScreen> {
  static const _earliestDays = 58;
  static const _likelyDays = 65;
  static const _latestDays = 72;

  static const _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  DateTime? _matingDate;

  DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _add(DateTime d, int days) => _day(d).add(Duration(days: days));
  int _daysFromNow(DateTime d) =>
      _day(d).difference(_day(DateTime.now())).inDays;
  String _fmt(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _matingDate ?? now,
      firstDate: now.subtract(const Duration(days: 120)),
      lastDate: now,
      helpText: 'Tanggal kawin ${widget.cat.name}',
    );
    if (picked != null) setState(() => _matingDate = picked);
  }

  void _copy(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tanggal disalin')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mating = _matingDate;

    return Scaffold(
      appBar: AppBar(title: const Text('Kalkulator Kehamilan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Kartu kucing
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.pregnancySoft,
                child: const Icon(Icons.pets, color: AppColors.pregnancy),
              ),
              title: Text(widget.cat.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Hitung perkiraan tanggal lahir anak'),
            ),
          ),
          const SizedBox(height: 16),

          // Input tanggal kawin
          Text('Tanggal kawin',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _pickDate,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      mating == null
                          ? 'Pilih tanggal kawin'
                          : _fmt(mating),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: mating == null
                            ? AppColors.textSecondary
                            : null,
                      ),
                    ),
                  ),
                  const Icon(Icons.calendar_month_rounded,
                      color: AppColors.pregnancy),
                ],
              ),
            ),
          ),

          if (mating == null) ...[
            const SizedBox(height: 24),
            _infoBox(),
          ] else ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _matingDate = null),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Atur ulang'),
              ),
            ),
            const SizedBox(height: 4),
            ..._buildResult(mating),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildResult(DateTime mating) {
    final earliest = _add(mating, _earliestDays);
    final likely = _add(mating, _likelyDays);
    final latest = _add(mating, _latestDays);

    final daysPassed = _daysFromNow(mating).abs();
    final week = (daysPassed ~/ 7) + 1;
    final progress = (daysPassed / _likelyDays).clamp(0.0, 1.0);
    final toLikely = _daysFromNow(likely);

    String status;
    Color statusColor;
    if (toLikely > 0) {
      status = '$toLikely hari lagi menuju perkiraan lahir';
      statusColor = AppColors.pregnancy;
    } else if (toLikely == 0) {
      status = 'Hari ini perkiraan lahir. Pantau terus ya!';
      statusColor = Colors.orange;
    } else if (_daysFromNow(latest) >= 0) {
      status = 'Sudah melewati perkiraan, masih dalam rentang normal';
      statusColor = Colors.orange;
    } else {
      status = 'Sudah melewati batas terlambat. Periksakan ke dokter hewan';
      statusColor = Colors.red;
    }

    return [
      // Kartu utama
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.pregnancy,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Kemungkinan besar tanggal lahir',
                style: TextStyle(color: Colors.white70, fontSize: 12.5)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(_fmt(likely),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  onPressed: () => _copy(_fmt(likely)),
                  icon: const Icon(Icons.copy_rounded,
                      color: Colors.white, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
            const SizedBox(height: 8),
            Text('Hari ke-$daysPassed • Minggu ke-$week',
                style: const TextStyle(color: Colors.white, fontSize: 12.5)),
          ],
        ),
      ),
      const SizedBox(height: 12),

      // Status
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: statusColor.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline_rounded, color: statusColor, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(status,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: statusColor)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),

      _dateRow('Tanggal lahir paling awal', earliest, '58 hari'),
      const SizedBox(height: 10),
      _dateRow('Tanggal lahir paling lambat', latest, '72 hari'),
      const SizedBox(height: 16),

      // Persiapan
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lightbulb_outline_rounded,
                  color: AppColors.pregnancy),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Siapkan kotak melahirkan di tempat tenang sebelum '
                  '${_fmt(earliest)}, dan siapkan kontak dokter hewan.',
                  style: const TextStyle(fontSize: 12.5, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),

      Text(
        'Kehamilan kucing umumnya 63–65 hari, tapi bisa 58–72 hari. '
        'Ini hanya perkiraan, bukan pengganti pemeriksaan dokter hewan.',
        style: Theme.of(context).textTheme.bodySmall,
        textAlign: TextAlign.center,
      ),
    ];
  }

  Widget _dateRow(String label, DateTime date, String note) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w500)),
                Text('Hari ke-$note',
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text(_fmt(date),
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.pregnancy)),
        ],
      ),
    );
  }

  Widget _infoBox() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.pregnancySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Text(
        'Kehamilan pada kucing biasanya berlangsung 63–65 hari '
        '(sekitar sembilan minggu), namun bisa paling cepat 58 hari dan '
        'paling lama 72 hari.\n\n'
        'Pilih tanggal kawin, lalu perkiraan tanggal lahir akan muncul otomatis.',
        style: TextStyle(fontSize: 13, height: 1.45),
      ),
    );
  }
}