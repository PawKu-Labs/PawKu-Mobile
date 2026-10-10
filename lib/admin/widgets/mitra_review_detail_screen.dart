import 'package:flutter/material.dart';
import 'package:pawku/admin/services/admin_service.dart';
import 'package:pawku/admin/widgets/reject_reason_dialog.dart';
import 'package:pawku/core/supabase_client.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/models/mitra_type.dart';
import 'package:pawku/mitra/widgets/location_map_picker.dart';

const _bulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

String _fmtDay(DateTime? d) {
  if (d == null) return '-';
  final w = d.toUtc().add(const Duration(hours: 7));
  return '${w.day} ${_bulan[w.month - 1]} ${w.year}';
}

String _fmtDateTime(DateTime? d) {
  if (d == null) return '-';
  final w = d.toUtc().add(const Duration(hours: 7));
  final hh = w.hour.toString().padLeft(2, '0');
  final mm = w.minute.toString().padLeft(2, '0');
  return '${_fmtDay(d)}, $hh:$mm WIB';
}

class _Detail {
  final Petshop mitra;
  final DateTime? createdAt;
  final Map<String, dynamic>? owner;
  final int otherMitras;
  final List<OperatingHour> hours;

  _Detail({
    required this.mitra,
    required this.createdAt,
    required this.owner,
    required this.otherMitras,
    required this.hours,
  });
}

/// Halaman admin untuk meninjau satu pendaftaran Mitra secara lengkap:
/// foto, identitas usaha, pemilik, deskripsi, aturan, lokasi, jam operasional,
/// dan ringkasan kelengkapan -- baru setelah itu disetujui atau ditolak.
/// Penolakan wajib disertai alasan yang nanti dibaca pemilik di aplikasinya.
/// Mengembalikan `true` ke halaman sebelumnya kalau status berubah.
class MitraReviewDetailScreen extends StatefulWidget {
  final String mitraId;
  const MitraReviewDetailScreen({super.key, required this.mitraId});

  @override
  State<MitraReviewDetailScreen> createState() =>
      _MitraReviewDetailScreenState();
}

class _MitraReviewDetailScreenState extends State<MitraReviewDetailScreen> {
  final _admin = AdminService();
  final _pageController = PageController();

  bool _loading = true;
  bool _busy = false;
  String? _error;
  _Detail? _data;
  int _photoIndex = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final row = await supabase
          .from('mitras')
          .select()
          .eq('id', widget.mitraId)
          .single();
      final mitra = Petshop.fromJson(row);
      final createdAt = DateTime.tryParse(row['created_at'] as String? ?? '');

      Map<String, dynamic>? owner;
      var others = 0;
      if (mitra.ownerId != null) {
        owner = await supabase
            .from('profiles')
            .select('full_name, username, phone_number, avatar_url, created_at')
            .eq('id', mitra.ownerId!)
            .maybeSingle();
        final all = await supabase
            .from('mitras')
            .select('id')
            .eq('owner_id', mitra.ownerId!);
        others = ((all as List).length - 1).clamp(0, 1000);
      }

      final hours = await _admin.getOperatingHours(widget.mitraId);
      hours.sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));

      if (!mounted) return;
      setState(() {
        _data = _Detail(
          mitra: mitra,
          createdAt: createdAt,
          owner: owner,
          otherMitras: others,
          hours: hours,
        );
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ---------------------------------------------------------------
  // Keputusan
  // ---------------------------------------------------------------
  Future<void> _approve() async {
    final m = _data!.mitra;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Setujui Pendaftaran'),
        content: Text('Setujui "${m.name}"? Mitra langsung tampil di '
            'pencarian dan pemiliknya bisa mengakses dashboard.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Setujui',
                style: TextStyle(
                    color: AppColors.success, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await _admin.approvePetshop(m.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${m.name} disetujui')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    }
  }

  /// Menolak pendaftaran. Alasan wajib diisi lewat dialog, lalu disimpan
  /// setelah status berubah jadi 'rejected' (trigger database mengosongkan
  /// alasan kalau statusnya bukan 'rejected', jadi urutannya tidak boleh
  /// dibalik).
  Future<void> _reject() async {
    final m = _data!.mitra;
    final reason = await showRejectReasonDialog(context, mitraName: m.name);
    if (reason == null) return;

    setState(() => _busy = true);
    try {
      await _admin.rejectPetshop(m.id);
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
      return;
    }

    String? reasonError;
    try {
      final res = await supabase
          .from('mitras')
          .update({'rejection_reason': reason})
          .eq('id', m.id)
          .select();
      if ((res as List).isEmpty) reasonError = '0 baris berubah';
    } catch (e) {
      reasonError = '$e';
    }
    if (!mounted) return;
    if (reasonError != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Ditolak, tetapi alasan gagal disimpan: $reasonError')));
    }
    Navigator.of(context).pop(true);
  }

  void _openViewer(List<String> urls, int index) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PhotoViewer(urls: urls, initial: index),
    ));
  }

  // ---------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Tinjau Pendaftaran')),
      body: _buildBody(),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null || _data == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text('Gagal memuat data:\n${_error ?? '-'}',
                  textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    final d = _data!;
    final m = d.mitra;
    final t = MitraTypeX.fromCode(m.mitraType);
    final hasLocation = m.latitude != null && m.longitude != null;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildGallery(m, t),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(d, t),
              const SizedBox(height: 14),
              _buildStatusBanner(m.status),
              if (m.status == 'rejected' &&
                  (m.rejectionReason ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Alasan penolakan',
                          style: TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 12.5)),
                      const SizedBox(height: 4),
                      SelectableText(m.rejectionReason!.trim(),
                          style:
                              const TextStyle(fontSize: 13.5, height: 1.45)),
                    ],
                  ),
                ),
              ],
              if (m.status == 'pending' && m.resubmittedAt != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.replay_rounded,
                              size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Diajukan ulang ${_fmtDateTime(m.resubmittedAt)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                      if ((m.rejectionReason ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text('Alasan penolakan sebelumnya',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12)),
                        const SizedBox(height: 2),
                        SelectableText(m.rejectionReason!.trim(),
                            style:
                                const TextStyle(fontSize: 13.5, height: 1.45)),
                      ],
                      if ((m.ownerNote ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text('Catatan dari pemilik',
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12)),
                        const SizedBox(height: 2),
                        SelectableText(m.ownerNote!.trim(),
                            style:
                                const TextStyle(fontSize: 13.5, height: 1.45)),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              _section('KELENGKAPAN DATA', child: _buildChecklist(d)),
              _section('PEMILIK', child: _buildOwner(d)),
              _section(
                'DESKRIPSI',
                child: _textBlock(m.description, 'Tidak diisi'),
              ),
              _section(
                'ATURAN & INFORMASI LAYANAN',
                child: _textBlock(m.rulesText, 'Tidak diisi', selectable: true),
              ),
              _section(
                'LOKASI',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on_rounded,
                            size: 18, color: AppColors.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SelectableText(
                            (m.address == null || m.address!.isEmpty)
                                ? 'Alamat tidak diisi'
                                : m.address!,
                            style: const TextStyle(fontSize: 13.5),
                          ),
                        ),
                      ],
                    ),
                    if (hasLocation) ...[
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.only(left: 26),
                        child: Text(
                          'Koordinat: ${m.latitude!.toStringAsFixed(5)}, '
                          '${m.longitude!.toStringAsFixed(5)}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: LocationMapPicker(
                          readOnly: true,
                          height: 200,
                          initialLat: m.latitude,
                          initialLng: m.longitude,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              _section('JAM OPERASIONAL', child: _buildHours(d.hours)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGallery(Petshop m, MitraType t) {
    final urls = <String>[...m.galleryPhotoUrls];
    if (urls.isEmpty && m.displayImageUrl != null) urls.add(m.displayImageUrl!);

    if (urls.isEmpty) {
      return Container(
        height: 180,
        color: t.colorSoft,
        child: Center(child: Icon(t.icon, size: 56, color: t.color)),
      );
    }

    return SizedBox(
      height: 250,
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _photoIndex = i),
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => _openViewer(urls, i),
              child: Image.network(
                urls[i],
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.dotInactive.withValues(alpha: 0.3),
                  child: const Center(
                    child: Icon(Icons.broken_image_outlined,
                        size: 36, color: AppColors.textSecondary),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            bottom: 12,
            child: _overlayPill(Icons.zoom_out_map_rounded, 'Ketuk untuk perbesar'),
          ),
          Positioned(
            right: 14,
            bottom: 12,
            child: _overlayPill(null, '${_photoIndex + 1}/${urls.length}'),
          ),
        ],
      ),
    );
  }

  Widget _overlayPill(IconData? icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: Colors.white),
              const SizedBox(width: 5),
            ],
            Text(text,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Widget _buildHeader(_Detail d, MitraType t) {
    final m = d.mitra;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: t.colorSoft,
              backgroundImage:
                  m.logoUrl != null ? NetworkImage(m.logoUrl!) : null,
              child: m.logoUrl == null
                  ? Icon(t.icon, color: t.color, size: 26)
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 19),
                  ),
                  const SizedBox(height: 6),
                  _Pill(icon: t.icon, text: t.label, color: t.color),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.event_note_rounded,
                size: 15, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Text('Diajukan ${_fmtDateTime(d.createdAt)}',
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBanner(String status) {
    late Color color;
    late IconData icon;
    late String text;
    switch (status) {
      case 'approved':
        color = AppColors.success;
        icon = Icons.verified_rounded;
        text = 'Sudah disetujui';
        break;
      case 'rejected':
        color = AppColors.danger;
        icon = Icons.cancel_rounded;
        text = 'Pendaftaran ditolak';
        break;
      default:
        color = AppColors.warning;
        icon = Icons.hourglass_top_rounded;
        text = 'Menunggu keputusan Admin';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Text(text,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w700, fontSize: 13.5)),
        ],
      ),
    );
  }

  Widget _section(String title, {required Widget child}) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.divider),
              ),
              child: child,
            ),
          ],
        ),
      );

  Widget _textBlock(String? text, String emptyText, {bool selectable = false}) {
    final value = text?.trim() ?? '';
    if (value.isEmpty) {
      return Text(
        emptyText,
        style: const TextStyle(
            fontStyle: FontStyle.italic, color: AppColors.textSecondary),
      );
    }
    const style = TextStyle(fontSize: 13.5, height: 1.45);
    return selectable
        ? SelectableText(value, style: style)
        : Text(value, style: style);
  }

  Widget _buildOwner(_Detail d) {
    String? clean(dynamic v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    final o = d.owner;
    final fullName = clean(o?['full_name']);
    final username = clean(o?['username']);
    final phone = clean(o?['phone_number']);
    final avatar = clean(o?['avatar_url']);
    final joined = DateTime.tryParse(o?['created_at'] as String? ?? '');
    final name = fullName ?? username ?? 'Tanpa nama';

    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 86,
                child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
              ),
              Expanded(
                child: Text(value,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13.5)),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.dotInactive,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null
                  ? const Icon(Icons.person, color: AppColors.primary)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (username != null && username != name) row('Username', username),
        if (phone != null) row('No. HP', phone),
        row('Akun sejak', _fmtDay(joined)),
        row(
          'Mitra lain',
          d.otherMitras == 0 ? 'Belum ada' : '${d.otherMitras} Mitra',
        ),
      ],
    );
  }

  Widget _buildHours(List<OperatingHour> hours) {
    final byDay = {for (final h in hours) h.dayOfWeek: h};
    return Column(
      children: List.generate(7, (i) {
        final h = byDay[i];
        final text = h?.label ?? 'Belum diatur';
        final closed = h?.isClosed ?? false;
        final bad = h == null || h.validationError != null;
        final color = closed
            ? AppColors.danger
            : bad
                ? AppColors.warning
                : null;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    child: Text(OperatingHour.dayNames[i],
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                  if (bad && !closed)
                    const Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppColors.warning),
                ],
              ),
            ),
            if (i < 6) const Divider(height: 1),
          ],
        );
      }),
    );
  }

  Widget _buildChecklist(_Detail d) {
    final m = d.mitra;
    bool hasText(String? s) => s != null && s.trim().isNotEmpty;
    final hoursOk = d.hours.length == 7 &&
        d.hours.every((h) => h.validationError == null) &&
        !d.hours.every((h) => h.isClosed);
    final hasLocation = hasText(m.address) &&
        m.latitude != null &&
        m.longitude != null;

    return Column(
      children: [
        _CheckRow(
          label: 'Foto usaha',
          ok: m.galleryPhotoUrls.isNotEmpty,
          detail: '${m.galleryPhotoUrls.length} foto',
        ),
        _CheckRow(
          label: 'Logo',
          ok: m.logoUrl != null,
          optional: true,
          detail: m.logoUrl != null ? 'Ada' : 'Tidak ada (opsional)',
        ),
        _CheckRow(
          label: 'Deskripsi',
          ok: hasText(m.description),
          detail: hasText(m.description) ? 'Terisi' : 'Kosong',
        ),
        _CheckRow(
          label: 'Aturan & informasi',
          ok: hasText(m.rulesText),
          detail: hasText(m.rulesText) ? 'Terisi' : 'Kosong',
        ),
        _CheckRow(
          label: 'Alamat & titik peta',
          ok: hasLocation,
          detail: hasLocation ? 'Lengkap' : 'Belum lengkap',
        ),
        _CheckRow(
          label: 'Jam operasional',
          ok: hoursOk,
          detail: hoursOk ? '7 hari valid' : 'Perlu dicek',
          last: true,
        ),
      ],
    );
  }

  Widget? _buildBottomBar() {
    final d = _data;
    if (d == null || d.mitra.status != 'pending') return null;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 54,
                  child: OutlinedButton(
                    onPressed: _busy ? null : _reject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text('Tolak',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _busy ? null : _approve,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('Setujui',
                            style: TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 15)),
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

class _Pill extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color color;
  const _Pill({this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
          ],
          Text(text,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  final String label;
  final bool ok;
  final bool optional;
  final String detail;
  final bool last;

  const _CheckRow({
    required this.label,
    required this.ok,
    required this.detail,
    this.optional = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    if (ok) {
      icon = Icons.check_circle_rounded;
      color = AppColors.success;
    } else if (optional) {
      icon = Icons.remove_circle_outline_rounded;
      color = AppColors.textSecondary;
    } else {
      icon = Icons.warning_amber_rounded;
      color = AppColors.warning;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 10),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13.5)),
          ),
          Text(detail,
              style: TextStyle(
                  fontSize: 12.5, fontWeight: FontWeight.w600, color: color)),
        ],
      ),
    );
  }
}

/// Penampil foto layar penuh: geser antar foto, cubit untuk zoom.
class _PhotoViewer extends StatefulWidget {
  final List<String> urls;
  final int initial;
  const _PhotoViewer({required this.urls, required this.initial});

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _controller =
      PageController(initialPage: widget.initial);
  late int _index = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('${_index + 1}/${widget.urls.length}'),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.urls.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: Image.network(widget.urls[i], fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }
}