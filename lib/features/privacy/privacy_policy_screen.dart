import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/stationery.dart';

/// SC-01P (P0): the privacy policy document. Reached from onboarding and
/// from Settings; identical content regardless of entry point.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key, this.fallback = '/onboarding'});

  final String fallback;

  static const _sections = <(String, String)>[
    (
      'Ruang untuk dua orang',
      'Duodle adalah ruang privat milik dua akun yang saling menyetujui '
          'pairing. Tidak ada feed publik, pencarian akun, pengikut, atau '
          'kompetisi sosial.',
    ),
    (
      'Apa yang kami simpan',
      'Profil dasar (nama, email), tanggal mulai hubungan, mood harian, '
          'surat, kenangan, agenda, daftar impian, dan coretan yang kamu '
          'simpan atau kirim. Isi surat dan foto tidak pernah dipakai untuk '
          'analytics atau iklan.',
    ),
    (
      'Siapa yang bisa membacanya',
      'Hanya kamu dan pasanganmu, selama pairing aktif. Coretan berlabel '
          'Pribadi hanya bisa dibuka oleh pembuatnya. Setelah pairing '
          'diakhiri, kedua akun kehilangan akses ke ruang bersama.',
    ),
    (
      'Notifikasi',
      'Notifikasi berisi pemberitahuan umum saja — tanpa isi surat, foto, '
          'atau kode undangan. Kamu bisa mematikan kategori tertentu kapan '
          'saja, dan semua konten tetap bisa dibuka dari dalam aplikasi.',
    ),
    (
      'Enkripsi dan akses operator',
      'Kenangan dienkripsi di HP. Jika kamu memilih unggah untuk pasangan, '
          'Backblaze B2 menyimpan file terenkripsi. Supabase menyimpan kunci '
          'file yang sudah dibungkus untuk masing-masing penerima serta '
          'metadata seperti ukuran dan identitas pemilik. Menghapus kenangan '
          'di HP tidak menghapus salinan di B2.',
    ),
    (
      'Lokasi langsung (opsional)',
      'Berbagi lokasi real-time mati secara default dan hanya aktif jika kamu '
          'menyalakannya. Saat berjalan di latar belakang, Android menampilkan '
          'notifikasi persisten dengan tombol Hentikan. Server hanya menyimpan '
          'koordinat terbaru (tanpa riwayat perjalanan), dan data segera '
          'dihapus saat kamu menghentikan berbagi, logout, atau mengakhiri '
          'pairing.',
    ),
    (
      'Menghapus data',
      'Kamu bisa mengakhiri ruang atau meminta penghapusan akun kapan saja. '
          'Akses dicabut segera; penumpasan data berjalan sebagai pekerjaan '
          'terjadwal. Salinan yang sudah diunduh atau diambil layar di '
          'perangkat lain tidak dapat dijamin terhapus.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        title: const Text('Privasi & data kalian'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            Text(
              'A little world, drawn by two — dan dunia itu tetap milik '
              'kalian berdua.',
              style: DuodleTheme.body.copyWith(color: DuodleTheme.inkMuted),
            ),
            const SizedBox(height: DuodleTheme.xl),
            for (final (title, body) in _sections) ...[
              PaperCard(
                variant: PaperCardVariant.plain,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StationeryLabel(title),
                    const SizedBox(height: DuodleTheme.s),
                    Text(body, style: DuodleTheme.body),
                  ],
                ),
              ),
              const SizedBox(height: DuodleTheme.l),
            ],
            Text(
              'Dokumen ini masih draf untuk pilot. Kebijakan retensi final '
              'dan proses ekspor data belum disepakati.',
              style: DuodleTheme.caption,
            ),
            const SizedBox(height: DuodleTheme.xl),
            FilledButton(
              onPressed: () => popOrGo(context, fallback),
              style: FilledButton.styleFrom(
                backgroundColor: DuodleTheme.primary,
                foregroundColor: DuodleTheme.onPrimary,
                minimumSize: const Size(double.infinity, 48),
              ),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      ),
    );
  }
}
