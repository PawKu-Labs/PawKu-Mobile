// lib/admin/widgets/banner_image_processor.dart
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'package:pawku/features/promo/models/promo_banner.dart';

/// Ubah foto apa pun (landscape) jadi JPEG 1280x720 (16:9): potong bagian
/// tengah, kecilkan, lalu kompres. Dijalankan lewat compute() supaya UI
/// tidak macet. Hasil: (bytes, null) kalau sukses, (null, pesan) kalau gagal.
(Uint8List?, String?) processBannerImage(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) {
    return (null, 'File ini tidak bisa dibaca sebagai foto. Coba JPG atau PNG.');
  }
  final photo = img.bakeOrientation(decoded);

  if (photo.width / photo.height < 1.3) {
    return (null, 'Foto harus landscape (lebih lebar daripada tinggi).');
  }
  if (photo.width < 800) {
    return (null, 'Foto terlalu kecil. Minimal lebar 800 px.');
  }

  var cropW = photo.width;
  var cropH = photo.height;
  if (photo.width / photo.height > kPromoAspect) {
    cropW = (photo.height * kPromoAspect).round();
  } else {
    cropH = (photo.width / kPromoAspect).round();
  }
  final x = (photo.width - cropW) ~/ 2;
  final y = (photo.height - cropH) ~/ 2;

  final cropped = img.copyCrop(photo, x: x, y: y, width: cropW, height: cropH);
  final resized = img.copyResize(
    cropped,
    width: kPromoWidth,
    height: kPromoHeight,
    interpolation: img.Interpolation.cubic,
  );
  return (Uint8List.fromList(img.encodeJpg(resized, quality: 85)), null);
}