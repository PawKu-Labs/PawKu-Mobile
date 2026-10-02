import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

/// Kalkulator Vaksin (port dari versi web).
/// Nama & tanggal lahir diambil otomatis dari profil kucing.
class VaccineCalculatorScreen extends StatefulWidget {
  final Cat cat;
  const VaccineCalculatorScreen({super.key, required this.cat});

  @override
  State<VaccineCalculatorScreen> createState() =>
      _VaccineCalculatorScreenState();
}

class _Schedule {
  final String title;
  final DateTime date;
  final String desc;
  const _Schedule(this.title, this.date, this.desc);
}

enum _VaccineStatus { baru, booster }

class _VaccineCalculatorScreenState extends State<VaccineCalculatorScreen> {
  _VaccineStatus _status = _VaccineStatus.baru;
  DateTime? _lastVaccineDate;
  List<_Schedule>? _results;

  // ⚠️ Sesuaikan dengan nama field di model Cat kamu.
  DateTime? get _birthDate => widget.cat.birthDate;

  static const _months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  String _fmt(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  DateTime _addDays(DateTime d, int days) => d.add(Duration(days: days));

  Future<void> _pickLastVaccine() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastVaccineDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'Tanggal vaksin terakhir',
    );
    if (picked != null) setState(() => _lastVaccineDate = picked);
  }

  void _calculate() {
    final birth = _birthDate;
    if (_status == _VaccineStatus.baru) {
      if (birth == null) {
        _snack('Tanggal lahir ${widget.cat.name} belum diisi di profil');
        return;
      }
      final v1 = _addDays(birth, 56); // 8 minggu
      final v2 = _addDays(v1, 28); // 4 minggu setelah V1
      final rabies = _addDays(birth, 84); // 12 minggu
      final boosterKitten = _addDays(v2, 28);

      final list = [
        _Schedule('Vaksin Tahap 1 (F3)', v1,
            'Mencegah Panleukopenia, Calici, dan Rhinotracheitis.'),
        _Schedule('Vaksin Rabies', rabies,
            'Diberikan mulai usia minimal 12 minggu.'),
        _Schedule('Vaksin Tahap 2 (F4)', v2,
            'Penguat F3 + perlindungan terhadap Chlamydia.'),
        _Schedule('Booster Rangkaian Dasar', boosterKitten,
            'Memastikan pembentukan antibodi maksimal.'),
      ]..sort((a, b) => a.date.compareTo(b.date));

      setState(() => _results = list);
    } else {
      final last = _lastVaccineDate;
      if (last == null) {
        _snack('Pilih tanggal vaksin terakhir dulu');
        return;
      }
      setState(() => _results = [
            _Schedule(
              'Booster Rutin Tahunan (F4 & Rabies)',
              _addDays(last, 365),
              'Pengulangan rutin tahunan untuk menjaga daya tahan tubuh kucing.',
            ),
          ]);
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final cat = widget.cat;
    final results = _results;

    return Scaffold(
      appBar: AppBar(title: const Text('Kalkulator Vaksin')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // Info kucing (otomatis dari profil)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.vaccineSoft,
                child: const Icon(Icons.pets, color: AppColors.vaccine),
              ),
              title: Text(cat.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(_birthDate == null
                  ? 'Tanggal lahir belum diisi'
                  : 'Lahir: ${_fmt(_birthDate!)}'),
            ),
          ),
          const SizedBox(height: 16),

          Text('Status vaksinasi saat ini',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<_VaccineStatus>(
            segments: const [
              ButtonSegment(
                value: _VaccineStatus.baru,
                label: Text('Belum Pernah'),
                icon: Icon(Icons.fiber_new_rounded),
              ),
              ButtonSegment(
                value: _VaccineStatus.booster,
                label: Text('Booster'),
                icon: Icon(Icons.replay_rounded),
              ),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() {
              _status = s.first;
              _results = null;
            }),
          ),

          if (_status == _VaccineStatus.booster) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                leading: const Icon(Icons.vaccines_rounded,
                    color: AppColors.vaccine),
                title: Text(_lastVaccineDate == null
                    ? 'Pilih tanggal vaksin terakhir'
                    : _fmt(_lastVaccineDate!)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _pickLastVaccine,
              ),
            ),
          ],

          const SizedBox(height: 18),
          FilledButton(
            onPressed: _calculate,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.vaccine,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Text('Hitung Jadwal Vaksin',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),

          if (results != null) ...[
            const SizedBox(height: 24),
            Text('Jadwal Vaksin untuk ${cat.name}',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            ...results.map(
              (r) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Container(
                  decoration: const BoxDecoration(
                    border: Border(
                        left: BorderSide(color: AppColors.vaccine, width: 4)),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppColors.vaccine)),
                      const SizedBox(height: 4),
                      Text('Rekomendasi Tanggal: ${_fmt(r.date)}',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(r.desc,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E7),
                border: Border.all(color: const Color(0xFFFFE5B4)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                '⚠️ Syarat & Sanggahan Medis:\n'
                '• Berat badan kucing minimal 800 g – 1 kg dan suhu tubuh normal (38°C–39°C).\n'
                '• Kucing harus sehat (tidak diare, bersin, atau jamuran).\n'
                '• Jadwal ini estimasi berbasis standar WSAVA. Pemeriksaan fisik dan keputusan akhir tetap oleh dokter hewan.',
                style: TextStyle(
                    fontSize: 11.5, height: 1.4, color: Color(0xFF8A6D3B)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}