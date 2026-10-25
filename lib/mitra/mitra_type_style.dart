import 'package:flutter/material.dart';

/// Gaya dan teks yang berbeda per jenis Mitra (kolom mitras.mitra_type).
/// Satu tempat supaya home tab, tab layanan, booking, profil, dan form
/// konsisten, dan menambah jenis baru cukup ubah file ini.
///
/// Warna identitas disamakan dengan kartu di tab Layanan:
/// Paw Shop kuning, Paw Clinic pink, Paw Hotel ungu, Paw Grooming biru.
///
/// Catatan: [code] (PAW_SHOP, PAW_HEALTH, ...) harus tetap sama dengan isi
/// database. Yang boleh diganti hanya nama tampilan seperti [label] dan [brand].
class MitraTypeInfo {
  final String code;

  /// Nama kategori yang tampil ke user:
  /// "Paw Shop", "Paw Clinic", "Paw Hotel", "Paw Grooming"
  final String label;

  /// "PAW SHOP", "PAW CLINIC", ...
  final String brand;
  final IconData icon;

  /// Warna utama (ikon, tombol, aksen) -- sama dengan tab Layanan.
  final Color color;

  /// Latar lembut untuk kotak ikon, chip, dan kartu info.
  final Color soft;

  /// Versi lebih gelap dari [color] supaya teks tetap terbaca di latar putih
  /// (kuning terang sulit dibaca kalau dipakai langsung sebagai teks).
  final Color deep;

  /// Warna teks/ikon di atas tombol berwarna [color].
  final Color onColor;

  /// Preset nama layanan di form tambah layanan.
  final List<String> presets;

  /// Contoh pengisian nama manual.
  final String manualHint;

  /// Kata untuk status 'dilayani' ("Sedang dilayani" / "Sedang menginap").
  final String inServiceLabel;

  /// Kalau true, form layanan menampilkan isian jumlah kamar/kapasitas.
  final bool usesCapacity;
  final String capacityLabel;

  const MitraTypeInfo({
    required this.code,
    required this.label,
    required this.brand,
    required this.icon,
    required this.color,
    required this.soft,
    required this.deep,
    this.onColor = Colors.white,
    required this.presets,
    required this.manualHint,
    this.inServiceLabel = 'Sedang dilayani',
    this.usesCapacity = false,
    this.capacityLabel = 'Kapasitas',
  });

  /// Contoh: "Layanan baru untuk Paw Shop kamu"
  String get newServiceTitle => 'Layanan baru untuk $label kamu';

  String get activeMessage =>
      '$label kamu aktif dan sudah tampil di pencarian pemilik kucing';

  /// Gradasi lembut untuk header kartu.
  LinearGradient get softGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [soft, Colors.white],
      );

  /// Gradasi penuh untuk banner / tombol utama.
  LinearGradient get strongGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color, Color.lerp(color, deep, 0.55)!],
      );
}

// Warna di bawah diambil dari kartu tab Layanan.

const _shop = MitraTypeInfo(
  code: 'PAW_SHOP',
  label: 'Paw Shop',
  brand: 'PAW SHOP',
  icon: Icons.storefront_rounded,
  color: Color(0xFFFCB000),
  soft: Color(0xFFFEF6DF),
  deep: Color(0xFFB87800),
  onColor: Color(0xFF5E2F20),
  presets: [
    'Grooming',
    'Mandi',
    'Potong Kuku',
    'Vitamin / Suplemen',
    'Konsultasi',
  ],
  manualHint: 'Misal: Cukur Bulu Musiman',
);

const _health = MitraTypeInfo(
  code: 'PAW_HEALTH',
  label: 'Paw Clinic',
  brand: 'PAW CLINIC',
  icon: Icons.medical_services_rounded,
  color: Color(0xFFFC6888),
  soft: Color(0xFFFFEDF1),
  deep: Color(0xFFD63D63),
  presets: [
    'Konsultasi',
    'Vaksinasi',
    'Pemeriksaan',
    'Sterilisasi',
    'Rawat Inap',
  ],
  manualHint: 'Misal: Pemeriksaan Darah',
);

const _hotel = MitraTypeInfo(
  code: 'PAW_HOTEL',
  label: 'Paw Hotel',
  brand: 'PAW HOTEL',
  icon: Icons.hotel_rounded,
  color: Color(0xFFB084DC),
  soft: Color(0xFFF6F0FA),
  deep: Color(0xFF8452BF),
  presets: [
    'Hotel Standard',
    'Hotel Premium',
    'Penitipan Harian',
  ],
  manualHint: 'Misal: Kamar Suite',
  inServiceLabel: 'Sedang menginap',
  usesCapacity: true,
  capacityLabel: 'Jumlah kamar',
);

const _grooming = MitraTypeInfo(
  code: 'PAW_GROOMING',
  label: 'Paw Grooming',
  brand: 'PAW GROOMING',
  icon: Icons.bathtub_rounded,
  color: Color(0xFF4CC4F0),
  soft: Color(0xFFEAF7FD),
  deep: Color(0xFF1D96C4),
  presets: [
    'Grooming Basic',
    'Grooming Premium',
    'Mandi',
    'Potong Kuku',
    'Cukur Bulu',
  ],
  manualHint: 'Misal: Perawatan Bulu Kusut',
);

/// Jenis tak dikenal jatuh ke Paw Shop (sama dengan default di database).
MitraTypeInfo mitraTypeInfo(String? code) {
  switch (code) {
    case 'PAW_HEALTH':
      return _health;
    case 'PAW_HOTEL':
      return _hotel;
    case 'PAW_GROOMING':
      return _grooming;
    case 'PAW_SHOP':
    default:
      return _shop;
  }
}

/// "Rp 1.250.000"
String formatRupiah(double value) {
  final s = value.round().toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return 'Rp $buf';
}

/// Pilihan kelas kamar hotel (opsional) di form layanan.
const kRoomClassPresets = ['Standard', 'Deluxe', 'VIP'];

/// Fasilitas kamar hotel yang bisa dicentang Mitra.
const kHotelFacilityPresets = [
  'AC',
  'Kasur / bed',
  'Kandang / kennel',
  'Tempat bermain',
  'Pohon cakar',
  'CCTV',
  'Makanan termasuk',
  'Litter box',
  'Jendela',
];