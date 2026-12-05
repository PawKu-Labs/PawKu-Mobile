import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Foto dokter (persegi membulat). Tanpa foto -> inisial di latar oranye.
class VetAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double width;
  final double height;
  final double radius;

  const VetAvatar({
    super.key,
    required this.url,
    required this.name,
    this.width = 84,
    this.height = 100,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fallback = Container(
      width: width,
      height: height,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFD9A8), AppColors.primary],
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: height * 0.38,
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: (url == null || url!.isEmpty)
            ? fallback
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              ),
      ),
    );
  }
}

/// Titik hijau "Jadwal tersedia" / abu "Jadwal belum diatur".
class VetAvailability extends StatelessWidget {
  final bool available;
  const VetAvailability({super.key, required this.available});

  @override
  Widget build(BuildContext context) {
    final color = available ? AppColors.success : AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          available ? 'Jadwal tersedia' : 'Jadwal belum diatur',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: available ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}
