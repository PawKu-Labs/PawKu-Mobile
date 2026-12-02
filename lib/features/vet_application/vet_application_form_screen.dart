import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/core/utils/app_feedback.dart';
import 'package:pawku/features/vet_application/models/vet_application.dart';
import 'package:pawku/features/vet_application/services/vet_application_service.dart';

/// Form pengajuan praktik dokter hewan, 3 langkah:
/// Data Diri, Legalitas & Dokumen, Profil Praktik.
///
/// Dipakai untuk: pengajuan baru, melanjutkan draf, memperbaiki pengajuan yang
/// ditolak, dan mengubah profil setelah disetujui (tidak ada tombol kirim).
/// Menutup layar dengan hasil `true` bila ada data yang tersimpan.
class VetApplicationFormScreen extends StatefulWidget {
  final VetApplication? existing;
  const VetApplicationFormScreen({super.key, this.existing});

  @override
  State<VetApplicationFormScreen> createState() =>
      _VetApplicationFormScreenState();
}

class _VetApplicationFormScreenState extends State<VetApplicationFormScreen> {
  static const _stepTitles = ['Data Diri', 'Legalitas & Dokumen', 'Profil Praktik'];
  static const _genders = {'laki-laki': 'Laki-laki', 'perempuan': 'Perempuan'};
  static const _languageOptions = [
    'Indonesia',
    'Inggris',
    'Mandarin',
    'Jawa',
    'Sunda',
  ];
  static const _serviceOptions = [
    'Pemeriksaan umum',
    'Vaksinasi',
    'Bedah',
    'Perawatan gigi',
    'Dermatologi',
    'Pemeriksaan laboratorium',
    'Konsultasi nutrisi',
    'Kesehatan reproduksi',
    'Perawatan darurat',
  ];

  final _service = VetApplicationService();
  final _formKey = GlobalKey<FormState>();

  final _title = TextEditingController();
  final _str = TextEditingController();
  final _sip = TextEditingController();
  final _issuer = TextEditingController();
  final _university = TextEditingController();
  final _gradYear = TextEditingController();
  final _specialization = TextEditingController();
  final _experience = TextEditingController();
  final _bio = TextEditingController();

  DateTime? _birth;
  DateTime? _licenseExp;
  String? _gender;
  final Set<String> _languages = {};
  final Set<String> _services = {};

  late List<String> _keep;
  final List<VetDocFile> _newFiles = [];

  int _step = 0;
  bool _strict = false;
  bool _saving = false;
  bool _dirty = false;
  String? _docError;

  bool get _isApproved => widget.existing?.isApproved ?? false;
  int get _docCount => _keep.length + _newFiles.length;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _keep = List<String>.from(a?.documentPaths ?? const <String>[]);
    if (a != null) {
      _title.text = a.titleName ?? '';
      _str.text = a.strNumber ?? '';
      _sip.text = a.sipNumber ?? '';
      _issuer.text = a.licenseIssuer ?? '';
      _university.text = a.university ?? '';
      _gradYear.text = a.graduationYear?.toString() ?? '';
      _specialization.text = a.specialization ?? '';
      _experience.text = a.experienceYears?.toString() ?? '';
      _bio.text = a.bio ?? '';
      _birth = a.birthDate;
      _licenseExp = a.licenseExpiresAt;
      _gender = _genders.containsKey(a.gender) ? a.gender : null;
      _languages.addAll(a.languages.where(_languageOptions.contains));
      _services.addAll(a.serviceTypes.where(_serviceOptions.contains));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _str,
      _sip,
      _issuer,
      _university,
      _gradYear,
      _specialization,
      _experience,
      _bio,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _mark() {
    if (!_dirty) setState(() => _dirty = true);
  }

  String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  // ---------------------------------------------------------------------
  // Aksi
  // ---------------------------------------------------------------------

  Future<void> _pickDate({required bool birth}) async {
    final today = _today;
    final first = birth ? DateTime(1930) : today;
    final last = birth ? today : DateTime(today.year + 20, today.month, today.day);
    var initial = birth ? (_birth ?? DateTime(today.year - 30)) : (_licenseExp ?? today);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (birth) {
        _birth = picked;
      } else {
        _licenseExp = picked;
      }
      _dirty = true;
    });
  }

  Future<void> _pickDocs() async {
    if (_docCount >= VetApplicationService.maxDocs) {
      AppFeedback.showWarning(
        context,
        message: 'Maksimal ${VetApplicationService.maxDocs} dokumen.',
      );
      return;
    }

    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (files.isEmpty || !mounted) return;

    var tooBig = false;
    var tooMany = false;
    final picked = <VetDocFile>[];
    for (final f in files) {
      if (_docCount + picked.length >= VetApplicationService.maxDocs) {
        tooMany = true;
        break;
      }
      final bytes = await f.readAsBytes();
      if (bytes.length > VetApplicationService.maxBytes) {
        tooBig = true;
        continue;
      }
      picked.add(VetDocFile(name: f.name, bytes: bytes));
    }
    if (!mounted) return;

    setState(() {
      _newFiles.addAll(picked);
      _dirty = true;
      _docError = null;
    });

    if (tooBig) {
      AppFeedback.showWarning(
        context,
        message: 'Sebagian file dilewati karena lebih dari 5 MB.',
      );
    } else if (tooMany) {
      AppFeedback.showWarning(
        context,
        message: 'Maksimal ${VetApplicationService.maxDocs} dokumen.',
      );
    }
  }

  VetApplicationInput _buildInput() {
    String? text(TextEditingController c) {
      final t = c.text.trim();
      return t.isEmpty ? null : t;
    }

    return VetApplicationInput(
      titleName: text(_title),
      birthDate: _birth,
      gender: _gender,
      strNumber: text(_str),
      sipNumber: text(_sip),
      licenseIssuer: text(_issuer),
      licenseExpiresAt: _licenseExp,
      university: text(_university),
      graduationYear: int.tryParse(_gradYear.text.trim()),
      specialization: text(_specialization),
      experienceYears: int.tryParse(_experience.text.trim()),
      bio: text(_bio),
      languages: _languages.toList(),
      serviceTypes: _services.toList(),
    );
  }

  /// Masalah pertama yang ditemukan beserta langkah tempatnya. Saat [strict]
  /// semua isian wajib diperiksa; selain itu hanya format isian yang terisi.
  ({int step, String message})? _firstProblem({
    required bool strict,
    required bool requireDocs,
  }) {
    final today = _today;

    if (strict) {
      if (_title.text.trim().isEmpty) {
        return (step: 0, message: 'Nama bergelar wajib diisi.');
      }
      if (_birth == null) return (step: 0, message: 'Tanggal lahir wajib diisi.');
      if (_gender == null) return (step: 0, message: 'Pilih jenis kelamin.');
      if (_str.text.trim().isEmpty) {
        return (step: 1, message: 'Nomor STR wajib diisi.');
      }
      if (_sip.text.trim().isEmpty) {
        return (step: 1, message: 'Nomor SIP wajib diisi.');
      }
      if (_licenseExp == null) {
        return (step: 1, message: 'Masa berlaku STR/SIP wajib diisi.');
      }
      if (_licenseExp!.isBefore(today)) {
        return (step: 1, message: 'Masa berlaku STR/SIP sudah habis.');
      }
    }
    if (requireDocs && _docCount < 1) {
      return (step: 1, message: 'Minimal 1 dokumen pengajuan wajib diunggah.');
    }
    if (strict) {
      if (_university.text.trim().isEmpty) {
        return (step: 2, message: 'Universitas wajib diisi.');
      }
      if (_gradYear.text.trim().isEmpty) {
        return (step: 2, message: 'Tahun lulus wajib diisi.');
      }
      if (_specialization.text.trim().isEmpty) {
        return (step: 2, message: 'Spesialisasi wajib diisi.');
      }
      if (_experience.text.trim().isEmpty) {
        return (step: 2, message: 'Pengalaman (tahun) wajib diisi.');
      }
      if (_bio.text.trim().isEmpty) {
        return (step: 2, message: 'Bio singkat wajib diisi.');
      }
    }

    final gy = int.tryParse(_gradYear.text.trim());
    if (_gradYear.text.trim().isNotEmpty &&
        (gy == null || gy < 1950 || gy > today.year)) {
      return (step: 2, message: 'Tahun lulus tidak valid.');
    }
    final ex = int.tryParse(_experience.text.trim());
    if (_experience.text.trim().isNotEmpty && (ex == null || ex < 0 || ex > 70)) {
      return (step: 2, message: 'Pengalaman harus antara 0 sampai 70 tahun.');
    }
    return null;
  }

  Future<void> _save({required bool submit}) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    // Tandai isian bermasalah (validator memakai _strict), lalu cek manual
    // untuk menentukan langkah yang harus dibuka.
    _strict = submit;
    _formKey.currentState?.validate();
    _strict = false;

    final problem = _firstProblem(strict: submit, requireDocs: submit || _isApproved);
    if (problem != null) {
      setState(() {
        _step = problem.step;
        if (problem.message.contains('dokumen')) _docError = problem.message;
      });
      AppFeedback.showWarning(context, message: problem.message);
      return;
    }

    setState(() => _saving = true);
    try {
      await _service.save(
        existing: widget.existing,
        input: _buildInput(),
        keepPaths: _keep,
        newFiles: _newFiles,
        submit: submit,
      );
      if (!mounted) return;
      _dirty = false;
      AppFeedback.showSuccess(
        context,
        message: submit
            ? 'Pengajuan dikirim dan menunggu verifikasi admin.'
            : _isApproved
                ? 'Perubahan disimpan. Jika data legalitas diubah, pengajuan '
                    'diverifikasi ulang.'
                : 'Draf disimpan.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showError(context, message: AppFeedback.getErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Isian yang belum disimpan akan hilang.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Lanjut mengisi'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Buang', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  // ---------------------------------------------------------------------
  // Validator
  // ---------------------------------------------------------------------

  String? _required(String? v, String label) =>
      _strict && (v ?? '').trim().isEmpty ? '$label wajib diisi' : null;

  String? _intRange(String? v, String label, int min, int max) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return _strict ? '$label wajib diisi' : null;
    final n = int.tryParse(t);
    if (n == null || n < min || n > max) return '$label harus $min sampai $max';
    return null;
  }

  // ---------------------------------------------------------------------
  // Tampilan
  // ---------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(_isApproved ? 'Ubah Data Praktik' : 'Form Pengajuan Dokter'),
          scrolledUnderElevation: 0,
        ),
        body: Column(
          children: [
            _StepHeader(step: _step, titles: _stepTitles),
            Expanded(
              child: Form(
                key: _formKey,
                child: IndexedStack(
                  index: _step,
                  children: [_stepPersonal(), _stepLegal(), _stepProfile()],
                ),
              ),
            ),
            _bottomBar(),
          ],
        ),
      ),
    );
  }

  InputDecoration _dec(String label, {String? hint, bool optional = false}) {
    return InputDecoration(
      labelText: optional ? '$label (opsional)' : label,
      hintText: hint,
    );
  }

  Widget _gap([double h = 14]) => SizedBox(height: h);

  EdgeInsets get _pad => const EdgeInsets.fromLTRB(20, 16, 20, 24);

  Widget _stepPersonal() {
    return ListView(
      padding: _pad,
      children: [
        if (_isApproved) _approvedNote(),
        TextFormField(
          controller: _title,
          maxLength: 150,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: _dec('Nama lengkap bergelar *', hint: 'Contoh: drh. Nama Lengkap'),
          validator: (v) => _required(v, 'Nama bergelar'),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        _dateField(
          label: 'Tanggal lahir *',
          value: _birth,
          onTap: () => _pickDate(birth: true),
          validator: (v) => _strict && v == null ? 'Tanggal lahir wajib diisi' : null,
        ),
        _gap(),
        FormField<String>(
          key: ValueKey('gender-$_gender'),
          initialValue: _gender,
          validator: (v) => _strict && v == null ? 'Pilih jenis kelamin' : null,
          builder: (state) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Jenis kelamin *', style: _labelStyle),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in _genders.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: _gender == e.key,
                      selectedColor: AppColors.primarySoft,
                      onSelected: (_) {
                        setState(() {
                          _gender = e.key;
                          _dirty = true;
                        });
                      },
                    ),
                ],
              ),
              if (state.errorText != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(state.errorText!, style: _errorStyle),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepLegal() {
    return ListView(
      padding: _pad,
      children: [
        TextFormField(
          controller: _str,
          maxLength: 50,
          textInputAction: TextInputAction.next,
          decoration: _dec('Nomor STR *'),
          validator: (v) => _required(v, 'Nomor STR'),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        TextFormField(
          controller: _sip,
          maxLength: 50,
          textInputAction: TextInputAction.next,
          decoration: _dec('Nomor SIP *'),
          validator: (v) => _required(v, 'Nomor SIP'),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        TextFormField(
          controller: _issuer,
          maxLength: 150,
          textInputAction: TextInputAction.next,
          decoration: _dec('Instansi penerbit', optional: true),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        _dateField(
          label: 'Masa berlaku STR/SIP *',
          value: _licenseExp,
          onTap: () => _pickDate(birth: false),
          validator: (v) {
            if (!_strict) return null;
            if (v == null) return 'Masa berlaku wajib diisi';
            if (v.isBefore(_today)) return 'Masa berlaku sudah habis';
            return null;
          },
        ),
        _gap(22),
        _docsSection(),
      ],
    );
  }

  Widget _stepProfile() {
    return ListView(
      padding: _pad,
      children: [
        TextFormField(
          controller: _university,
          maxLength: 150,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          decoration: _dec('Universitas *'),
          validator: (v) => _required(v, 'Universitas'),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _gradYear,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                textInputAction: TextInputAction.next,
                decoration: _dec('Tahun lulus *'),
                validator: (v) => _intRange(v, 'Tahun lulus', 1950, _today.year),
                onChanged: (_) => _mark(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _experience,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                textInputAction: TextInputAction.next,
                decoration: _dec('Pengalaman (thn) *'),
                validator: (v) => _intRange(v, 'Pengalaman', 0, 70),
                onChanged: (_) => _mark(),
              ),
            ),
          ],
        ),
        _gap(14),
        TextFormField(
          controller: _specialization,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          decoration: _dec('Spesialisasi *', hint: 'Contoh: Kucing, Bedah, Dermatologi'),
          validator: (v) => _required(v, 'Spesialisasi'),
          onChanged: (_) => _mark(),
        ),
        _gap(4),
        TextFormField(
          controller: _bio,
          maxLength: 1000,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: _dec(
            'Bio singkat *',
            hint: 'Ceritakan pengalaman dan keahlianmu. Tampil di katalog dokter.',
          ),
          validator: (v) => _required(v, 'Bio'),
          onChanged: (_) => _mark(),
        ),
        _gap(10),
        const Text('Layanan yang dilayani (opsional)', style: _labelStyle),
        const SizedBox(height: 8),
        _chipGroup(_serviceOptions, _services),
        _gap(18),
        const Text('Bahasa (opsional)', style: _labelStyle),
        const SizedBox(height: 8),
        _chipGroup(_languageOptions, _languages),
      ],
    );
  }

  Widget _chipGroup(List<String> options, Set<String> selected) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final o in options)
          FilterChip(
            label: Text(o),
            selected: selected.contains(o),
            selectedColor: AppColors.primarySoft,
            checkmarkColor: AppColors.primary,
            onSelected: (on) {
              setState(() {
                if (on) {
                  selected.add(o);
                } else {
                  selected.remove(o);
                }
                _dirty = true;
              });
            },
          ),
      ],
    );
  }

  Widget _dateField({
    required String label,
    required DateTime? value,
    required VoidCallback onTap,
    required String? Function(DateTime?) validator,
  }) {
    return FormField<DateTime>(
      key: ValueKey('$label-${value?.toIso8601String()}'),
      initialValue: value,
      validator: validator,
      builder: (state) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            errorText: state.errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
          ),
          child: Text(
            value == null ? 'Pilih tanggal' : _fmt(value),
            style: TextStyle(
              fontSize: 14,
              color: value == null ? AppColors.textSecondary : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _docsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Dokumen pengajuan *', style: _labelStyle),
            ),
            Text(
              '$_docCount/${VetApplicationService.maxDocs}',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Unggah dokumen pendukung, misalnya scan STR dan SIP. JPG, PNG, atau '
          'PDF, maksimal 5 MB per file.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 10),
        for (final p in _keep)
          _docTile(
            name: VetApplicationService.displayName(p),
            onRemove: () => setState(() {
              _keep.remove(p);
              _dirty = true;
            }),
          ),
        for (final f in _newFiles)
          _docTile(
            name: f.name,
            sub: '${(f.size / 1024).round().clamp(1, 99999)} KB, belum diunggah',
            onRemove: () => setState(() {
              _newFiles.remove(f);
              _dirty = true;
            }),
          ),
        if (_docError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(_docError!, style: _errorStyle),
          ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : _pickDocs,
            icon: const Icon(Icons.upload_file_outlined, size: 20),
            label: const Text('Tambah dokumen'),
          ),
        ),
      ],
    );
  }

  Widget _docTile({required String name, String? sub, required VoidCallback onRemove}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          const Icon(Icons.description_outlined, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                if (sub != null)
                  Text(sub,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          IconButton(
            onPressed: _saving ? null : onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.danger,
            tooltip: 'Hapus',
          ),
        ],
      ),
    );
  }

  Widget _approvedNote() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'Mengubah nomor STR/SIP, instansi, masa berlaku, atau dokumen akan '
        'mengembalikan status ke "Menunggu verifikasi". Mengubah bio, '
        'spesialisasi, atau layanan tidak memengaruhi verifikasi.',
        style: TextStyle(fontSize: 12.5, height: 1.4),
      ),
    );
  }

  Widget _bottomBar() {
    final last = _step == _stepTitles.length - 1;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0) ...[
              OutlinedButton(
                onPressed: _saving ? null : () => setState(() => _step--),
                child: const Text('Kembali'),
              ),
              const SizedBox(width: 10),
            ],
            if (!last)
              Expanded(
                child: ElevatedButton(
                  onPressed: _saving ? null : () => setState(() => _step++),
                  child: const Text('Lanjut'),
                ),
              )
            else ...[
              if (!_isApproved) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _save(submit: false),
                    child: const Text('Simpan draf'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: ElevatedButton(
                  onPressed: _saving ? null : () => _save(submit: !_isApproved),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isApproved ? 'Simpan perubahan' : 'Kirim pengajuan'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static const _labelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static const _errorStyle = TextStyle(fontSize: 12, color: AppColors.danger);
}

// ---------------------------------------------------------------------------

class _StepHeader extends StatelessWidget {
  final int step;
  final List<String> titles;
  const _StepHeader({required this.step, required this.titles});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Row(
        children: [
          for (var i = 0; i < titles.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < step
                          ? AppColors.success
                          : i == step
                              ? AppColors.primary
                              : AppColors.dotInactive,
                    ),
                    child: i < step
                        ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: i == step ? Colors.white : AppColors.textSecondary,
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    titles[i],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: i == step ? FontWeight.w700 : FontWeight.w500,
                      color: i == step ? AppColors.textPrimary : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}