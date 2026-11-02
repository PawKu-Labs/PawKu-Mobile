import 'package:flutter/material.dart';
import 'package:pawku/features/premium/owner_premium_upgrade_screen.dart';
import 'package:pawku/features/premium/premium_chooser_sheet.dart';
import 'package:pawku/features/premium/premium_upgrade_screen.dart';

/// Pintu masuk menu Premium di tab Profil.
///
/// - Belum langganan apa pun (atau langganan sudah habis): tampilkan popup
///   pilihan Premium Pemilik Kucing / Premium Mitra.
/// - Sudah langganan salah satu: langsung buka halaman langganan yang belum.
/// - Dua-duanya aktif: tampilkan popup pilihan (untuk mengelola salah satu).
///
/// Mengembalikan true kalau status premium berubah.
Future<bool?> openPremiumFromProfile(
  BuildContext context, {
  required bool ownerActive,
  required bool mitraActive,
}) async {
  if (mitraActive && !ownerActive) return showOwnerPremiumOffer(context);
  if (ownerActive && !mitraActive) return showPremiumOffer(context);

  final choice = await showPremiumChooser(
    context,
    ownerActive: ownerActive,
    mitraActive: mitraActive,
  );
  if (choice == null || !context.mounted) return null;

  return choice == PremiumProduct.owner
      ? showOwnerPremiumOffer(context)
      : showPremiumOffer(context);
}