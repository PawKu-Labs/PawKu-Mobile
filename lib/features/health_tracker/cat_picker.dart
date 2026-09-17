import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';
import 'package:pawku/features/cat_profile/models/cat_model.dart';

/// Bottom sheet buat milih kucing mana yang mau dibuka,
/// dipakai kalau user punya lebih dari satu kucing.
Future<Cat?> showCatPicker(BuildContext context, List<Cat> cats) async {
  if (cats.isEmpty) return null;
  if (cats.length == 1) return cats.first;

  return showModalBottomSheet<Cat>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Pilih Kucing',
                style: Theme.of(ctx).textTheme.headlineSmall),
          ),
          ...cats.map(
            (c) => ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primarySoft,
                backgroundImage:
                    c.photoUrl != null ? NetworkImage(c.photoUrl!) : null,
                child: c.photoUrl == null
                    ? const Icon(Icons.pets, color: AppColors.primary)
                    : null,
              ),
              title: Text(c.name,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${c.breed ?? 'Ras tidak diketahui'} • ${c.ageLabel}'),
              onTap: () => Navigator.pop(ctx, c),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}