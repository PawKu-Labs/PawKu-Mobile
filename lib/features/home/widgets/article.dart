/// ---------------------------------------------------------------
/// MODEL ARTIKEL
/// ---------------------------------------------------------------
class Article {
  final String id;
  final String title;
  final String description; // ringkas, untuk kartu di Beranda
  final String content; // isi lengkap, antar paragraf dipisah baris kosong
  final DateTime date;
  final String imageUrl; // nanti bisa diganti URL dari API

  const Article({
    required this.id,
    required this.title,
    required this.description,
    required this.content,
    required this.date,
    required this.imageUrl,
  });

  static const _bulan = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
  ];

  /// Contoh: 10 Oktober 2026
  String get formattedDate => '${date.day} ${_bulan[date.month - 1]} ${date.year}';

  /// Contoh: 10 Okt 2026 (untuk kartu yang ruangnya sempit)
  String get shortDate =>
      '${date.day} ${_bulan[date.month - 1].substring(0, 3)} ${date.year}';
}

/// ---------------------------------------------------------------
/// DATA DUMMY (ganti dengan data dari API/Firestore nanti)
/// Gambar pakai picsum.photos sebagai placeholder.
/// ---------------------------------------------------------------
final List<Article> dummyArticles = [
  Article(
    id: 'a1',
    title: '5 Tanda Kucing Kamu Sedang Stres dan Cara Mengatasinya',
    description:
        'Kucing sering menyembunyikan rasa tidak nyaman. Kenali perubahan '
        'nafsu makan, kebiasaan grooming, dan perilaku bersembunyi sebelum '
        'masalahnya menjadi lebih serius.',
    content:
        'Kucing dikenal sebagai hewan yang pandai menyembunyikan rasa tidak '
        'nyaman. Karena itu, pemilik perlu jeli membaca perubahan kecil pada '
        'perilaku sehari-hari.\n\n'
        'Tanda pertama adalah perubahan nafsu makan. Kucing yang biasanya '
        'lahap bisa tiba-tiba menolak makanan, atau sebaliknya makan '
        'berlebihan. Tanda kedua adalah perubahan kebiasaan grooming: bulu '
        'tampak kusam karena jarang dijilat, atau justru dijilat terus-menerus '
        'hingga muncul area botak.\n\n'
        'Tanda ketiga adalah sering bersembunyi di tempat gelap dan sempit. '
        'Tanda keempat adalah buang air di luar litter box, dan tanda kelima '
        'adalah suara mengeong yang berubah, lebih sering atau lebih keras '
        'dari biasanya.\n\n'
        'Untuk mengatasinya, pastikan lingkungan tetap tenang dan rutinitas '
        'konsisten. Sediakan tempat bersembunyi yang aman, mainan interaktif, '
        'dan litter box yang selalu bersih. Jika gejala berlangsung lebih '
        'dari beberapa hari, segera konsultasikan ke dokter hewan.',
    date: DateTime(2026, 10, 10),
    imageUrl: 'https://picsum.photos/seed/pawku1/1000/600',
  ),
  Article(
    id: 'a2',
    title: 'Jadwal Vaksin Anjing yang Wajib Diketahui Pemilik Baru',
    description:
        'Vaksinasi sejak dini melindungi anjing dari penyakit berbahaya. '
        'Simak kapan vaksin pertama diberikan dan seberapa sering '
        'pengulangannya dilakukan.',
    content:
        'Vaksinasi adalah langkah paling penting untuk melindungi anjing dari '
        'penyakit menular yang berbahaya. Pemilik baru sebaiknya memahami '
        'jadwalnya sejak awal.\n\n'
        'Anak anjing umumnya mulai divaksin pada usia 6 sampai 8 minggu, '
        'kemudian diulang setiap 3 sampai 4 minggu hingga usia sekitar 16 '
        'minggu. Vaksin dasar biasanya mencakup distemper, parvovirus, dan '
        'hepatitis.\n\n'
        'Vaksin rabies diberikan terpisah, umumnya setelah anjing berusia '
        'sekitar 12 minggu. Setelah itu, vaksin penguat diberikan setahun '
        'sekali sesuai anjuran dokter hewan.\n\n'
        'Catat setiap tanggal vaksinasi di buku kesehatan hewan dan atur '
        'pengingat di aplikasi, supaya jadwal berikutnya tidak terlewat.',
    date: DateTime(2026, 10, 7),
    imageUrl: 'https://picsum.photos/seed/pawku2/1000/600',
  ),
  Article(
    id: 'a3',
    title: 'Memilih Makanan Kering yang Tepat untuk Hewan Kesayangan',
    description:
        'Tidak semua makanan cocok untuk setiap usia dan ukuran. Pelajari '
        'cara membaca label komposisi agar nutrisi harian hewanmu '
        'tercukupi dengan baik.',
    content:
        'Pasar makanan hewan sangat beragam, sehingga memilih yang tepat '
        'sering membingungkan. Mulailah dengan menyesuaikan makanan dengan '
        'usia, ukuran, dan tingkat aktivitas hewanmu.\n\n'
        'Saat membaca label, perhatikan bahan yang tercantum paling awal '
        'karena disusun dari jumlah terbanyak. Pilih makanan dengan sumber '
        'protein hewani yang jelas, misalnya ayam, ikan, atau daging sapi, '
        'bukan sekadar istilah umum seperti "produk sampingan".\n\n'
        'Perhatikan juga kandungan protein, lemak, dan serat, serta '
        'pernyataan bahwa makanan tersebut lengkap dan seimbang. Ganti '
        'makanan secara bertahap selama 7 sampai 10 hari agar pencernaan '
        'hewan tidak terganggu.',
    date: DateTime(2026, 10, 3),
    imageUrl: 'https://picsum.photos/seed/pawku3/1000/600',
  ),
];