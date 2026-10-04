import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/booking/models/booking_models.dart';
import 'package:pawku/mitra/create_mitra_wizard_screen.dart';
import 'package:pawku/mitra/mitra_dashboard_screen.dart';
import 'package:pawku/mitra/models/mitra_type.dart';
import 'package:pawku/mitra/pending_approval_screen.dart';

/// "Mitra Saya": satu akun bisa punya beberapa Mitra (mis. Cat Hotel + Petshop).
/// Ketuk Mitra yang sudah disetujui untuk membuka dashboard-nya, atau
/// Mitra yang belum disetujui untuk melihat statusnya.
class MitraListScreen extends StatelessWidget {
  final List<Petshop> mitras;
  final VoidCallback onRefresh;

  const MitraListScreen({
    super.key,
    required this.mitras,
    required this.onRefresh,
  });

  Future<void> _open(BuildContext context, Petshop m) async {
    final Widget screen = m.status == 'approved'
        ? MitraDashboardScreen(petshop: m)
        : PendingApprovalScreen(petshop: m, onRefresh: onRefresh);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    onRefresh();
  }

  Future<void> _registerNew(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => CreateMitraWizardScreen(
          prefillFrom: mitras.isEmpty ? null : mitras.first,
          onSubmitted: () => Navigator.of(ctx).pop(),
        ),
      ),
    );
    onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final approved = mitras.where((m) => m.status == 'approved').length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mitra Saya')),
      body: RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14, left: 2),
              child: Text(
                '${mitras.length} usaha terdaftar • $approved aktif',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            for (final m in mitras)
              _MitraCard(mitra: m, onTap: () => _open(context, m)),
          ],
        ),
      ),
      bottomNavigationBar: Container(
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
            child: SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: () => _registerNew(context),
                icon: const Icon(Icons.add_business_rounded),
                label: const Text(
                  'Daftarkan Mitra Baru',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MitraCard extends StatelessWidget {
  final Petshop mitra;
  final VoidCallback onTap;
  const _MitraCard({required this.mitra, required this.onTap});

  ({String label, Color color}) _status() {
    switch (mitra.status) {
      case 'approved':
        return (label: 'Aktif', color: const Color(0xFF12B886));
      case 'rejected':
        return (label: 'Ditolak', color: const Color(0xFFE03131));
      default:
        return (label: 'Menunggu persetujuan', color: const Color(0xFFF59F00));
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = MitraTypeX.fromCode(mitra.mitraType);
    final status = _status();
    final image = mitra.displayImageUrl;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: type.colorSoft,
                    borderRadius: BorderRadius.circular(18),
                    image: image != null
                        ? DecorationImage(
                            image: NetworkImage(image), fit: BoxFit.cover)
                        : null,
                  ),
                  child: image == null
                      ? Icon(type.icon, color: type.color, size: 30)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        mitra.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15.5),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _Chip(
                            icon: type.icon,
                            text: type.label,
                            color: type.color,
                          ),
                          _Chip(text: status.label, color: status.color),
                        ],
                      ),
                      if (mitra.address != null &&
                          mitra.address!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined,
                                size: 14, color: AppColors.textSecondary),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                mitra.address!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(Icons.chevron_right,
                    color: AppColors.textSecondary.withValues(alpha: 0.6)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData? icon;
  final String text;
  final Color color;
  const _Chip({this.icon, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}