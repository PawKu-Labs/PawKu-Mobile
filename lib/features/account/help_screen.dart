import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pawku/core/theme.dart';

/// Isi alamat email bantuan di sini kalau sudah ada. Selama null, kartu
/// "Masih butuh bantuan?" disembunyikan (tidak menampilkan kontak palsu).
const String? kSupportEmail = null;

class _Faq {
  final String category;
  final String question;
  final String answer;
  const _Faq(this.category, this.question, this.answer);
}

const _categories = <String, IconData>{
  'Akun': Icons.person_outline_rounded,
  'Kucing & Kesehatan': Icons.pets_rounded,
  'Booking': Icons.receipt_long_outlined,
  'Mitra': Icons.storefront_outlined,
};

const _faqs = <_Faq>[
  // ---------------- Akun ----------------
  _Faq(
    'Akun',
    'Bagaimana cara mengubah username?',
    'Buka tab Profil lalu pilih Edit Profil. Username harus 3–20 karakter '
        '(huruf, angka, titik, atau garis bawah) dan tidak boleh sama dengan '
        'username pengguna lain.',
  ),
  _Faq(
    'Akun',
    'Bagaimana cara mengganti foto profil?',
    'Buka Profil > Edit Profil, lalu ketuk ikon kamera di foto. Kamu bisa '
        'mengambil foto baru, memilih dari galeri, atau menghapus foto.',
  ),
  _Faq(
    'Akun',
    'Bagaimana cara mengubah kata sandi?',
    'Buka tab Pengaturan, pilih Keamanan akun, lalu Ubah kata sandi. Kamu '
        'perlu memasukkan kata sandi lama dulu untuk memastikan itu benar-benar '
        'kamu. Kata sandi baru minimal 8 karakter.',
  ),
  _Faq(
    'Akun',
    'HP saya hilang atau lupa logout di perangkat lain. Apa yang harus dilakukan?',
    'Buka Pengaturan > Keamanan akun > Keluar dari perangkat lain. Semua '
        'perangkat lain akan dikeluarkan dari akunmu. Sebaiknya ganti kata '
        'sandi juga.',
  ),
  _Faq(
    'Akun',
    'Apa arti nama yang tampil di ulasan?',
    'Ulasan yang kamu tulis menampilkan username-mu, bukan email. Nama '
        'kucingmu hanya muncul sebagai keterangan kecil di bawah ulasan.',
  ),

  // ---------------- Kucing & Kesehatan ----------------
  _Faq(
    'Kucing & Kesehatan',
    'Bagaimana cara menambah kucing?',
    'Buka tab Profil lalu pilih Kucing Saya, atau tekan Tambah Kucing di '
        'Beranda kalau belum ada kucing terdaftar. Kamu bisa mendaftarkan '
        'lebih dari satu kucing dan menggesernya di Beranda.',
  ),
  _Faq(
    'Kucing & Kesehatan',
    'Bagaimana cara mencatat berat badan?',
    'Di Beranda, tekan Update Berat pada bagian Hari ini. Catatan terakhir '
        'akan tampil di Beranda dan dipakai untuk menilai status kesehatan '
        'kucingmu.',
  ),
  _Faq(
    'Kucing & Kesehatan',
    'Bagaimana jadwal vaksin bekerja?',
    'Tekan Vaksin di Beranda untuk mencatat vaksin kucingmu. Kalau ada '
        'jadwal berikutnya, Beranda menampilkan berapa hari lagi dan tanggalnya.',
  ),
  _Faq(
    'Kucing & Kesehatan',
    'Apakah status kesehatan itu diagnosis dokter?',
    'Bukan. Status kesehatan adalah perkiraan dari data yang kamu catat, '
        'terutama berat badan. Untuk kondisi yang mengkhawatirkan, tetap '
        'konsultasikan ke dokter hewan.',
  ),

  // ---------------- Booking ----------------
  _Faq(
    'Booking',
    'Bagaimana cara booking layanan?',
    'Buka halaman sebuah toko (dari Beranda atau Cari Petshop), pilih '
        'layanan, lalu pilih jadwal dan kucing yang akan dilayani. Setelah '
        'dikirim, booking menunggu respons dari mitra.',
  ),
  _Faq(
    'Booking',
    'Bagaimana cara booking hotel kucing?',
    'Buka halaman hotel, pilih kamar/layanan, lalu pilih kucing dan tanggal '
        'check-in serta check-out. Check-in pukul 14.00 dan check-out pukul '
        '12.00 WIB, harga dihitung per malam. Sisa kamar tampil setelah kamu '
        'memilih tanggal.',
  ),
  _Faq(
    'Booking',
    'Apa arti status booking?',
    'Menunggu: belum direspons mitra. Dikonfirmasi: diterima mitra. Sedang '
        'Dilayani: kucingmu sedang ditangani. Selesai: layanan tuntas. '
        'Dibatalkan: kamu membatalkannya. Ditolak: mitra tidak bisa '
        'menerimanya. Kedaluwarsa: jadwalnya lewat sebelum mitra merespons.',
  ),
  _Faq(
    'Booking',
    'Apakah booking bisa dibatalkan?',
    'Bisa, selama statusnya masih Menunggu. Setelah dikonfirmasi mitra, '
        'pembatalan tidak bisa dilakukan dari aplikasi, jadi hubungi mitra '
        'langsung lewat tombol Telepon atau WhatsApp di halaman tokonya.',
  ),
  _Faq(
    'Booking',
    'Kenapa booking saya Kedaluwarsa?',
    'Booking menjadi Kedaluwarsa kalau jadwalnya sudah lewat dan mitra belum '
        'menerimanya. Kamu bisa membuat booking baru di jadwal lain.',
  ),
  _Faq(
    'Booking',
    'Bagaimana cara memberi ulasan?',
    'Setelah booking berstatus Selesai, buka Riwayat Booking dan beri '
        'rating serta komentar. Satu booking hanya bisa diulas satu kali.',
  ),

  // ---------------- Mitra ----------------
  _Faq(
    'Mitra',
    'Bagaimana cara menjadi mitra?',
    'Buka tab Mitra lalu daftarkan usahamu: pilih jenis usaha (Pet Shop, '
        'Klinik, Hotel Kucing, atau Pet Grooming), isi data, alamat, dan jam '
        'operasional. Setelah itu pengajuanmu ditinjau Admin.',
  ),
  _Faq(
    'Mitra',
    'Berapa lama pengajuan mitra diproses?',
    'Tergantung antrean tinjauan Admin. Kamu bisa memantau statusnya di '
        'Beranda dan di tab Mitra, dan tombol Cek status terbaru ada di '
        'layar pengajuan.',
  ),
  _Faq(
    'Mitra',
    'Pengajuan saya ditolak. Apa yang harus dilakukan?',
    'Alasan dari Admin tampil di layar pengajuan (ketuk kartunya di tab '
        'Mitra) dan di banner Beranda. Setelah datamu diperbaiki, kamu bisa '
        'mendaftarkan usahamu kembali dari tab Mitra. Kalau alasannya belum '
        'tertulis, hubungi Admin.',
  ),
  _Faq(
    'Mitra',
    'Bolehkah satu akun punya lebih dari satu usaha?',
    'Boleh. Di tab Mitra tekan Daftarkan usaha lain. Setiap usaha punya '
        'persetujuan, layanan, jadwal, dan jam operasional sendiri.',
  ),
  _Faq(
    'Mitra',
    'Kenapa tokoku belum muncul di pencarian?',
    'Toko baru tampil di pencarian pemilik kucing setelah disetujui Admin. '
        'Pastikan juga kamu sudah menambahkan layanan aktif dan jadwalnya.',
  ),
];

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _category; // null = semua

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_Faq> get _filtered {
    final q = _query.trim().toLowerCase();
    return _faqs.where((f) {
      if (_category != null && f.category != _category) return false;
      if (q.isEmpty) return true;
      return f.question.toLowerCase().contains(q) ||
          f.answer.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _emailSupport() async {
    final email = kSupportEmail;
    if (email == null) return;
    final uri = Uri.parse(
        'mailto:$email?subject=${Uri.encodeComponent('Bantuan PawKu')}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gak bisa membuka aplikasi email')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Bantuan')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('Ada yang bisa dibantu?',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari pertanyaan',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _CategoryChip(
                    label: 'Semua',
                    icon: Icons.apps_rounded,
                    selected: _category == null,
                    onTap: () => setState(() => _category = null),
                  ),
                  for (final e in _categories.entries)
                    _CategoryChip(
                      label: e.key,
                      icon: e.value,
                      selected: _category == e.key,
                      onTap: () => setState(() => _category = e.key),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 36),
                child: Column(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: AppColors.primarySoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.search_off_rounded,
                          size: 32, color: AppColors.primary),
                    ),
                    const SizedBox(height: 12),
                    Text('Pertanyaan tidak ditemukan',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('Coba kata kunci lain',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              )
            else
              for (final f in list) _FaqTile(faq: f),
            if (kSupportEmail != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.support_agent_rounded,
                        color: AppColors.primary, size: 28),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Masih butuh bantuan?',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14)),
                          SizedBox(height: 2),
                          Text('Kirim pertanyaanmu lewat email.',
                              style: TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: _emailSupport,
                      child: const Text('Kirim email'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.dotInactive,
              ),
            ),
            child: Row(
              children: [
                Icon(icon,
                    size: 15,
                    color: selected ? Colors.white : AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  final _Faq faq;
  const _FaqTile({required this.faq});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          title: Text(
            faq.question,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          children: [
            Text(
              faq.answer,
              style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}