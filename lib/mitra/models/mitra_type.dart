import 'package:flutter/material.dart';
import 'package:pawku/core/theme.dart';

/// Empat jenis Mitra PawKu. [code] sama persis dengan isi kolom
/// mitras.mitra_type di database (nilainya tidak boleh diubah, hanya nama
/// tampilan di bawah yang boleh).
enum MitraType { shop, health, hotel, grooming }

extension MitraTypeX on MitraType {
  /// Dari kode database ke enum. Kode tak dikenal dianggap Paw Shop.
  static MitraType fromCode(String? code) {
    switch (code) {
      case 'PAW_HEALTH':
        return MitraType.health;
      case 'PAW_HOTEL':
        return MitraType.hotel;
      case 'PAW_GROOMING':
        return MitraType.grooming;
      case 'PAW_SHOP':
      default:
        return MitraType.shop;
    }
  }

  String get code => switch (this) {
        MitraType.shop => 'PAW_SHOP',
        MitraType.health => 'PAW_HEALTH',
        MitraType.hotel => 'PAW_HOTEL',
        MitraType.grooming => 'PAW_GROOMING',
      };

  String get label => switch (this) {
        MitraType.shop => 'Paw Shop',
        MitraType.health => 'Paw Clinic',
        MitraType.hotel => 'Paw Hotel',
        MitraType.grooming => 'Paw Grooming',
      };

  String get shortLabel => switch (this) {
        MitraType.shop => 'Shop',
        MitraType.health => 'Clinic',
        MitraType.hotel => 'Hotel',
        MitraType.grooming => 'Grooming',
      };

  String get tagline => switch (this) {
        MitraType.shop => 'Jual makanan, pasir & perlengkapan kucing',
        MitraType.health => 'Klinik & dokter hewan',
        MitraType.hotel => 'Penitipan kucing menginap',
        MitraType.grooming => 'Mandi, potong bulu & perawatan',
      };

  IconData get icon => switch (this) {
        MitraType.shop => Icons.storefront_rounded,
        MitraType.health => Icons.medical_services_rounded,
        MitraType.hotel => Icons.hotel_rounded,
        MitraType.grooming => Icons.content_cut_rounded,
      };

  Color get color => switch (this) {
        MitraType.shop => AppColors.petshop,
        MitraType.health => AppColors.vaccine,
        MitraType.hotel => AppColors.booking,
        MitraType.grooming => AppColors.bathing,
      };

  Color get colorSoft => switch (this) {
        MitraType.shop => AppColors.petshopSoft,
        MitraType.health => AppColors.vaccineSoft,
        MitraType.hotel => AppColors.bookingSoft,
        MitraType.grooming => AppColors.bathingSoft,
      };

  /// Kata benda usaha, dipakai di kalimat ("Ceritakan tokomu ...").
  String get businessWord => switch (this) {
        MitraType.shop => 'toko',
        MitraType.health => 'klinik',
        MitraType.hotel => 'hotel',
        MitraType.grooming => 'salon',
      };

  String get nameLabel => switch (this) {
        MitraType.shop => 'Nama Petshop',
        MitraType.health => 'Nama Klinik',
        MitraType.hotel => 'Nama Cat Hotel',
        MitraType.grooming => 'Nama Salon Grooming',
      };

  String get nameHint => switch (this) {
        MitraType.shop => 'Contoh: Meong Mart',
        MitraType.health => 'Contoh: Klinik Hewan Sehat',
        MitraType.hotel => 'Contoh: Meow Inn',
        MitraType.grooming => 'Contoh: Fluffy Grooming',
      };

  String get descHint => switch (this) {
        MitraType.shop => 'Ceritakan barang apa saja yang dijual',
        MitraType.health => 'Ceritakan layanan medis & dokter yang praktik',
        MitraType.hotel => 'Ceritakan suasana & fasilitas penginapan',
        MitraType.grooming => 'Ceritakan layanan perawatan yang tersedia',
      };

  String get photoLabel => switch (this) {
        MitraType.shop => 'FOTO TOKO & BARANG',
        MitraType.health => 'FOTO KLINIK & FASILITAS',
        MitraType.hotel => 'FOTO KAMAR & FASILITAS',
        MitraType.grooming => 'FOTO SALON & HASIL GROOMING',
      };

  String get photoHint => switch (this) {
        MitraType.shop =>
          'Foto tampak depan, rak, dan barang yang kamu jual.',
        MitraType.health => 'Foto ruang periksa, ruang tunggu, dan tim dokter.',
        MitraType.hotel =>
          'Foto kamar, area bermain, dan fasilitas lain supaya pemilik kucing tenang.',
        MitraType.grooming =>
          'Foto ruang grooming dan contoh hasil perawatan.',
      };

  String get rulesHint => switch (this) {
        MitraType.shop =>
          'Contoh:\n- Buka Senin-Sabtu\n- Pembayaran langsung di toko\n- Tunjukkan nomor antrian ke kasir',
        MitraType.health =>
          'Contoh:\n- Wajib membawa buku vaksin\n- Datang 10 menit sebelum jadwal\n- Tarif disampaikan setelah pemeriksaan',
        MitraType.hotel =>
          'Contoh:\n- Check-in 14:00, check-out 12:00\n- Wajib vaksin lengkap\n- Tarif per malam, bayar saat check-in\n- Telat check-out dikenakan biaya tambahan',
        MitraType.grooming =>
          'Contoh:\n- Kucing wajib sudah vaksin\n- Estimasi 1-2 jam\n- Tarif menyesuaikan ras & kondisi bulu',
      };
}