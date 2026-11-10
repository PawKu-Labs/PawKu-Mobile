/// Isi Syarat & Ketentuan dan Kebijakan Privasi PawKu.
///
/// PENTING:
/// - Ganti [contactEmail] dengan email kontak resmi tim.
/// - Jika isi diubah secara berarti, naikkan versi di consent_service.dart
///   supaya user diminta menyetujui ulang.
/// - Ini draf untuk keperluan app/PBL, bukan nasihat hukum.
class LegalSection {
  final String heading;
  final String body;
  const LegalSection(this.heading, this.body);
}

class LegalTexts {
  LegalTexts._();

  static const String appName = 'PawKu';
  static const String contactEmail = 'pawkudev@gmail.com';
  static const String lastUpdated = '9 November 2026';

  // ---------------------------------------------------------------------------
  // SYARAT & KETENTUAN
  // ---------------------------------------------------------------------------
  static const List<LegalSection> terms = [
    LegalSection(
      'Penerimaan Ketentuan',
      'Dengan membuat akun dan menggunakan PawKu, Anda menyatakan telah '
          'membaca, memahami, dan menyetujui Syarat & Ketentuan ini serta '
          'Kebijakan Privasi PawKu. Jika Anda tidak setuju, mohon tidak '
          'menggunakan aplikasi ini.',
    ),
    LegalSection(
      'Tentang PawKu',
      'PawKu adalah aplikasi perawatan kucing yang membantu pemilik '
          'mencatat dan memantau kesehatan kucing, serta menghubungkan '
          'pemilik dengan Mitra: Paw Clinic (klinik/kesehatan), Paw Shop '
          '(petshop), Paw Hotel (penitipan), dan Paw Grooming.',
    ),
    LegalSection(
      'Akun dan Keamanan',
      'Anda wajib memberikan data yang benar dan terbaru saat mendaftar. '
          'Anda bertanggung jawab menjaga kerahasiaan kata sandi dan atas '
          'seluruh aktivitas yang terjadi melalui akun Anda. Satu akun '
          'dapat memiliki lebih dari satu Mitra.',
    ),
    LegalSection(
      'Fitur Kesehatan Kucing',
      'Fitur seperti Cek Status Obesitas, perkiraan hari lahir (HPL), '
          'serta pengingat vaksin, makan, dan mandi hanya memberikan '
          'indikasi awal dan informasi umum berdasarkan data yang Anda '
          'masukkan. Fitur ini bukan diagnosis dan bukan pengganti '
          'pemeriksaan atau saran dokter hewan. Untuk kondisi kesehatan '
          'kucing Anda, selalu konsultasikan dengan dokter hewan.',
    ),
    LegalSection(
      'Booking dan Nomor Antrian',
      'Booking di PawKu menghasilkan nomor antrian. Mitra berhak '
          'menerima, menolak, memulai, atau menyelesaikan layanan sesuai '
          'jadwal dan jam operasionalnya. Booking yang melewati waktunya '
          'dapat berstatus kedaluwarsa. Jika memilih lebih dari satu '
          'kucing, setiap kucing tetap memiliki booking dan nomor antrian '
          'masing-masing. Mohon hadir sesuai jadwal yang dipilih.',
    ),
    LegalSection(
      'Pembayaran Layanan Mitra',
      'PawKu tidak memproses pembayaran untuk layanan Mitra. Harga, '
          'negosiasi, dan pembayaran dilakukan langsung antara Anda dan '
          'Mitra di tempat. PawKu bukan pihak dalam transaksi tersebut dan '
          'tidak bertanggung jawab atas perselisihan yang timbul darinya.',
    ),
    LegalSection(
      'Ketentuan untuk Mitra',
      'Mitra wajib memberikan data usaha yang benar, termasuk identitas '
          'usaha, foto, alamat, jam operasional, dan aturan usaha. '
          'Pendaftaran Mitra harus disetujui admin PawKu sebelum aktif. '
          'Mitra bertanggung jawab penuh atas layanan yang ditawarkan, '
          'kesesuaian deskripsi dan foto layanan, serta keselamatan '
          'kucing yang dititipkan atau dilayani. PawKu berhak menolak, '
          'menangguhkan, atau menonaktifkan Mitra yang melanggar ketentuan.',
    ),
    LegalSection(
      'Paket Gratis dan Premium',
      'Akun gratis dapat mengelola maksimal 2 kucing. Fitur premium '
          '(misalnya penambahan kucing bagi pemilik, dan booking online '
          'bagi Mitra) tersedia selama masa langganan yang berlaku. '
          'Harga dan ketentuan langganan ditampilkan sebelum Anda '
          'berlangganan. Setelah masa langganan berakhir, fitur premium '
          'dapat dibatasi kembali.',
    ),
    LegalSection(
      'Konten Pengguna',
      'Foto, deskripsi, aturan usaha, dan konten lain yang Anda unggah '
          'adalah tanggung jawab Anda. Anda menjamin memiliki hak atas '
          'konten tersebut dan memberi PawKu izin untuk menampilkannya di '
          'dalam aplikasi sebatas keperluan operasional layanan.',
    ),
    LegalSection(
      'Larangan',
      'Anda dilarang: memberikan data palsu; mengunggah konten yang '
          'melanggar hukum, menyesatkan, atau menyinggung; mengganggu atau '
          'merusak sistem; mengakses akun atau data pengguna lain tanpa '
          'izin; serta menyalahgunakan aplikasi untuk tujuan yang '
          'merugikan pihak lain.',
    ),
    LegalSection(
      'Penangguhan dan Penghentian',
      'PawKu dapat menangguhkan atau menghentikan akun yang melanggar '
          'ketentuan ini. Anda dapat berhenti menggunakan PawKu kapan saja '
          'dan meminta penghapusan akun melalui kontak yang tertera.',
    ),
    LegalSection(
      'Batasan Tanggung Jawab',
      'PawKu disediakan sebagaimana adanya. Sejauh diizinkan hukum, PawKu '
          'tidak bertanggung jawab atas kerugian yang timbul dari layanan '
          'Mitra, kondisi kesehatan kucing, ketidaktepatan informasi '
          'indikasi awal, maupun gangguan teknis di luar kendali kami.',
    ),
    LegalSection(
      'Perubahan Ketentuan',
      'Syarat & Ketentuan dapat diperbarui sewaktu-waktu. Jika ada '
          'perubahan, Anda akan diminta menyetujui versi terbaru sebelum '
          'melanjutkan penggunaan aplikasi.',
    ),
    LegalSection(
      'Hukum yang Berlaku dan Kontak',
      'Ketentuan ini tunduk pada hukum Republik Indonesia. Pertanyaan '
          'dapat disampaikan melalui $contactEmail.',
    ),
  ];

  // ---------------------------------------------------------------------------
  // KEBIJAKAN PRIVASI
  // ---------------------------------------------------------------------------
  static const List<LegalSection> privacy = [
    LegalSection(
      'Pendahuluan',
      'PawKu menghargai privasi Anda. Kebijakan ini menjelaskan data apa '
          'yang kami kumpulkan, untuk apa digunakan, dan hak Anda, dengan '
          'mengacu pada Undang-Undang No. 27 Tahun 2022 tentang '
          'Pelindungan Data Pribadi.',
    ),
    LegalSection(
      'Data yang Kami Kumpulkan',
      'Data akun: nama, email, dan data profil lain yang Anda isi.\n'
          'Data kucing: nama, usia, berat badan, karakteristik, foto, '
          'serta jadwal dan pengingat (vaksin, makan, mandi, kehamilan).\n'
          'Data booking: layanan yang dipesan, jadwal, nomor antrian, dan '
          'riwayat booking.\n'
          'Data Mitra: identitas usaha, alamat, lokasi pada peta, jam '
          'operasional, aturan usaha, serta foto usaha dan layanan.\n'
          'Data langganan: tingkat langganan dan masa berlakunya.',
    ),
    LegalSection(
      'Tujuan Penggunaan Data',
      'Data digunakan untuk menjalankan fitur PawKu: mengelola akun, '
          'memantau kesehatan kucing, menampilkan layanan dan toko, '
          'memproses booking dan nomor antrian, memverifikasi Mitra oleh '
          'admin, mengelola langganan premium, serta menjaga keamanan dan '
          'memperbaiki aplikasi.',
    ),
    LegalSection(
      'Izin Perangkat',
      'Akses foto/album hanya diminta saat Anda memilih foto untuk '
          'diunggah. Jika fitur peta atau lokasi digunakan, akses lokasi '
          'hanya dipakai untuk membantu menentukan alamat. Anda dapat '
          'mencabut izin kapan saja melalui pengaturan perangkat.',
    ),
    LegalSection(
      'Berbagi Data',
      'Saat Anda membuat booking, data yang diperlukan (nama pemilik, '
          'data kucing yang dibooking, dan jadwal) dapat dilihat oleh '
          'Mitra terkait. Admin PawKu mengakses data pendaftaran Mitra '
          'untuk proses verifikasi. Data disimpan pada penyedia '
          'infrastruktur cloud yang kami gunakan. Kami tidak menjual data '
          'pribadi Anda. Data dapat diungkapkan jika diwajibkan oleh '
          'hukum.',
    ),
    LegalSection(
      'Penyimpanan dan Keamanan',
      'Data disimpan pada server dengan kontrol akses sehingga pengguna '
          'hanya dapat mengakses data miliknya sesuai peran. Kami berupaya '
          'menjaga keamanan data, namun tidak ada sistem yang sepenuhnya '
          'bebas risiko.',
    ),
    LegalSection(
      'Lama Penyimpanan',
      'Data disimpan selama akun Anda aktif atau selama diperlukan untuk '
          'menyediakan layanan, termasuk riwayat booking. Anda dapat '
          'meminta penghapusan akun dan data pribadi Anda, kecuali data '
          'yang wajib kami simpan menurut hukum.',
    ),
    LegalSection(
      'Hak Anda',
      'Anda berhak mengakses, memperbaiki, dan meminta penghapusan data '
          'pribadi Anda, serta menarik persetujuan. Penarikan persetujuan '
          'dapat membuat sebagian fitur tidak dapat digunakan. Ajukan '
          'permintaan melalui $contactEmail.',
    ),
    LegalSection(
      'Pengguna Anak',
      'PawKu ditujukan bagi pengguna berusia 17 tahun ke atas. Pengguna '
          'di bawah usia tersebut sebaiknya menggunakan aplikasi dengan '
          'pendampingan orang tua atau wali.',
    ),
    LegalSection(
      'Perubahan Kebijakan',
      'Kebijakan ini dapat diperbarui. Jika ada perubahan, Anda akan '
          'diminta menyetujui versi terbaru sebelum melanjutkan '
          'penggunaan aplikasi.',
    ),
    LegalSection(
      'Kontak',
      'Pertanyaan tentang privasi dapat dikirim ke $contactEmail.',
    ),
  ];
}