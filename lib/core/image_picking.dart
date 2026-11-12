import 'package:image_picker/image_picker.dart';

/// Ukuran sisi terpanjang (piksel) dan kualitas JPEG untuk foto yang diunggah.
/// Foto kamera HP biasanya 3-5 MB; dengan pengaturan ini jadi sekitar
/// 150-300 KB, jadi unggah dan muat ulang jauh lebih cepat.
const double kPhotoMaxSide = 1280; // foto kucing, layanan, galeri Mitra
const double kAvatarMaxSide = 512; // foto profil
const int kPhotoQuality = 80;

/// Pilih SATU foto dari galeri/kamera, otomatis diperkecil dan dikompres.
/// Gunakan sebagai pengganti `ImagePicker().pickImage(...)`.
/// Panggil PhotoAccess (konfirmasi izin foto) seperti sebelumnya sebelum ini.
Future<XFile?> pickOptimizedImage({
  ImageSource source = ImageSource.gallery,
  double maxSide = kPhotoMaxSide,
  int quality = kPhotoQuality,
}) {
  return ImagePicker().pickImage(
    source: source,
    maxWidth: maxSide,
    maxHeight: maxSide,
    imageQuality: quality,
  );
}

/// Pilih BANYAK foto sekaligus, masing-masing diperkecil dan dikompres.
/// Pengganti `ImagePicker().pickMultiImage(...)`.
Future<List<XFile>> pickOptimizedImages({
  double maxSide = kPhotoMaxSide,
  int quality = kPhotoQuality,
}) {
  return ImagePicker().pickMultiImage(
    maxWidth: maxSide,
    maxHeight: maxSide,
    imageQuality: quality,
  );
}