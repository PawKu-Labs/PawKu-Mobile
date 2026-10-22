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
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.dotInactive,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
            child: Row(
              children: [
                Text('Pilih Kucing',
                    style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(width: 8),
                const Text('🐾', style: TextStyle(fontSize: 18)),
              ],
            ),
          ),
          const SizedBox(height: 4),
          ...cats.map(
            (c) => Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              child: Material(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.pop(ctx, c),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: AppColors.primarySoft,
                          backgroundImage: c.photoUrl != null
                              ? NetworkImage(c.photoUrl!)
                              : null,
                          child: c.photoUrl == null
                              ? const Icon(Icons.pets,
                                  color: AppColors.primary)
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      color: AppColors.textPrimary)),
                              const SizedBox(height: 2),
                              Text(
                                '${c.breed ?? 'Ras tidak diketahui'} • ${c.ageLabel}',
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
          const SizedBox(height: 16),
        ],
      ),
    ),
  );
}