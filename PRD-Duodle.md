# Duodle | Product Requirements Document

**Versi:** 0.1 · Draft untuk review  
**Platform:** Android (Flutter)  
**Target:** MVP minggu ke-3; v1.0 minggu ke-8  
**Nama produk:** Duodle (sementara)  
**Dokumen terkait:** [SRS-Duodle.md](SRS-Duodle.md)

## 1. Ringkasan produk

Duodle adalah ruang digital privat untuk dua orang dalam satu hubungan. Produk menggabungkan scrapbook, surat personal, ekspresi mood, dan doodle dalam antarmuka yang menyerupai buku catatan bersama. Pengguna dapat mengirim perhatian kecil tanpa harus memulai percakapan panjang atau membuka media sosial umum.

**Product vision:** A little world, drawn by two.

**Value proposition:** Membantu dua orang menciptakan, berbagi, dan menyimpan momen personal di ruang yang tidak memiliki feed publik, pengikut, maupun kompetisi sosial.

## 2. Masalah dan hipotesis

| Masalah yang dihipotesiskan | Solusi produk |
|---|---|
| Kenangan tercecer di galeri dan percakapan | Memory Lane, kalender dan scrapbook bersama |
| Sulit mengungkapkan perhatian ketika sibuk atau berjauhan | Little Letters, mood dan doodle |
| Aplikasi komunikasi umum kurang personal | Ruang pasangan, tema doodle dan widget Android |
| Interaksi rutin dapat terasa seperti kewajiban | Pengingat opsional, tanpa skor hubungan atau penalti streak |

Hipotesis ini belum divalidasi melalui riset pengguna. Uji dengan pasangan pilot sebelum memperluas produk.

## 3. Target pengguna

- Pengguna utama: dua orang yang sudah saling mengenal dan sama-sama menyetujui pairing, termasuk pasangan jarak jauh.
- Pengguna pilot: satu pasangan, dua perangkat Android; pengujian isolasi data menggunakan pasangan dummy tambahan.
- Kebutuhan: interaksi cepat, arsip privat, kontrol notifikasi, pengalaman visual personal, dan akses yang tetap nyaman ketika jaringan buruk.
- Bukan target: mencari pasangan baru, jejaring sosial publik, pengawasan pasangan, terapi atau penilaian kualitas hubungan.

## 4. Tujuan dan ukuran keberhasilan

| ID | Tujuan | Target awal pilot (usulan) |
|---|---|---|
| G01 | Pairing mudah | Kedua pengguna dapat menyelesaikan pairing tanpa bantuan dalam ≤ 2 menit setelah login |
| G02 | Interaksi ringan | Mengirim mood atau surat dalam ≤ 30 detik pada skenario uji |
| G03 | Keandalan | 100% dari 20 pengiriman surat/doodle uji tersimpan sekali dan akhirnya terlihat pada perangkat penerima ketika online |
| G04 | Privasi | 0 keberhasilan akses lintas pasangan pada seluruh skenario negatif yang ditetapkan SRS |
| G05 | Kegunaan nyata | Kedua pengguna melakukan interaksi sukarela pada ≥ 4 hari berbeda dalam pilot 7 hari |
| G06 | Performa | Memenuhi target SRS pada perangkat Android uji yang disepakati |

Metrik ini adalah target, bukan hasil riset atau jaminan performa. Pilot dua orang hanya menguji kelayakan dan tidak membuktikan product-market fit. Jangan mengumpulkan isi surat, foto, atau mood untuk analytics. Pengukuran pilot dapat dilakukan secara manual dengan persetujuan.

## 5. Prinsip pengalaman pengguna

- **Private by default:** tidak ada pencarian akun publik, feed publik, atau berbagi data tanpa persetujuan.
- **Doodle as interaction:** coretan, ekspresi dan surat adalah tindakan nyata, bukan dekorasi semata.
- **Gentle engagement:** notifikasi bisa dimatikan; berbagi lokasi langsung (real-time) bersifat opt-in (mati secara default, notifikasi latar belakang persisten, bisa dihentikan kapan saja); tidak ada skor hubungan, read-receipt wajib, pelacakan tersembunyi, atau hukuman streak.
- **Readable first:** judul bergaya tulisan tangan; isi menggunakan font yang mudah dibaca. Tekstur tidak mengurangi kontras.
- **Android-first:** dukung tombol kembali, ukuran teks sistem, aksesibilitas, izin tepat waktu dan widget opsional.

Arah visual: scrapbook, latar kertas krem (#FAF6ED), ink (#403832), blush (#F2B8BF), matcha (#A8BDA5), butter (#F3D58D). Usulan font: Patrick Hand, Caveat (aksen), Nunito (isi). ExodusUI digunakan jika kompatibel dengan Flutter Android dan lisensinya sesuai; gunakan widget Flutter sendiri sebagai fallback. Tidak ada ketergantungan wajib pada Rive.

## 6. Ruang lingkup fitur

P0 = wajib MVP; P1 = target v1.0; P2 = backlog, bukan komitmen delapan minggu. ID mengacu pada SRS.

| ID | Fitur | Prioritas | Kriteria penerimaan produk |
|---|---|---|---|
| F01 | Registrasi, login, logout, reset password | P0 | Pengguna dapat masuk dan keluar tanpa kehilangan data server; akun lain tidak terbuka dari cache |
| F02 | Pairing privat | P0 | Dua akun berbeda berhasil terhubung melalui undangan sekali pakai; akun ketiga ditolak |
| F03 | Our Days & dashboard | P0 | Kedua anggota melihat tanggal mulai hubungan, penghitung hari yang sama, mood dan aktivitas baru |
| F04 | Mood sharing | P0 | Pengguna dapat memperbarui atau menghapus mood miliknya; pasangan melihat perubahan |
| F05 | Little Letters | P0 | Pengguna menulis surat, mengirim, membaca; status pending/error terlihat dan pengiriman ulang tidak menggandakan surat |
| F06 | Notifikasi & preferensi | P0 | Penerima mendapat notifikasi generik jika izin dan perangkat mendukung; dapat mematikan kategori tertentu |
| F07 | Kontrol privasi, unpair dan penghapusan | P0 | Pengguna bisa menghentikan pairing, mencabut akses pasangan dan meminta penghapusan data melalui alur jelas |
| F08 | Memory Lane | P1 | Foto dan caption tersimpan pada timeline privat; upload gagal bisa diulang dan foto dapat dihapus oleh pengunggah |
| F09 | Kalender & anniversary | P1 | Kedua anggota dapat membuat dan mengubah agenda bersama; pengingat opsional |
| F10 | Bucket list | P1 | Keduanya dapat menambah, menandai selesai, mengubah dan menghapus rencana bersama |
| F11 | Doodle canvas & kirim | P1 | Pengguna bisa menggambar, mengubah warna/ketebalan, undo/redo, erase, menyimpan dan mengirim hasil |
| F12 | Realtime drawing | P1, stretch | Keduanya dapat melihat stroke satu sama lain pada kanvas aktif; setelah reconnect hasil konsisten |
| F13 | Android home screen widget | P1, stretch | Widget dapat menampilkan doodle terbaru dengan persetujuan; tidak menampilkan konten privat secara default |
| F14 | Offline cache & retry | P0 minimal / P1 diperluas | Data terakhir yang aman ditampilkan ketika offline; surat/mood pending dapat dikirim ulang; perluasan media dan sinkronisasi pada v1.0 |
| F15 | Question of the Day | P2 | Jawaban masing-masing baru terlihat ketika keduanya menjawab |
| F16 | Virtual pet, house, garden | P2 | Konsep interaksi bersama akan diuji terpisah |
| F17 | End-to-end encryption | P2 | Desain kriptografi, recovery, multi-device dan audit harus dirancang sebelum klaim E2EE |
| F18 | Lokasi langsung (real-time, opt-in) | P1 | Berbagi lokasi real-time secara opt-in (mati secara default) memakai Android foreground service dengan notifikasi persisten dan tombol Hentikan, menampilkan jarak dan arah pasangan, buka di Maps, tanpa riwayat perjalanan. |

**Di luar scope v1.0:** iOS/web, chat umum, voice/video call, public profile, monetisasi, pelacakan lokasi tersembunyi/tanpa persetujuan, tracking aktivitas pasangan, AI relationship scoring, marketplace, dan multiplayer lebih dari dua orang.

## 7. User journey

**Onboarding dan pairing**

1. Pengguna membuka aplikasi, melihat penjelasan privasi, mendaftar atau login.
2. Membuat ruang pasangan dan kode undangan, atau memasukkan kode dari pasangan.
3. Penerima melihat identitas minimal pengundang dan mengonfirmasi pairing.
4. Server menghubungkan tepat dua akun; dashboard privat terbuka.
5. Keduanya dapat menyepakati tanggal mulai hubungan dan mengaktifkan notifikasi bila ingin.

**Interaksi sehari-hari**

Home → pilih mood, tulis surat atau gambar doodle → kirim → status pending/sent → pasangan menerima notifikasi generik → buka aplikasi untuk membaca.

**Kenangan**

Memories → pilih foto melalui Android Photo Picker → pratinjau dan kompresi → caption → upload → timeline pasangan. Pengguna dapat melihat status gagal, retry, dan menghapus unggahannya.

**Putus pairing**

Us → Privacy & pairing → penjelasan dampak → konfirmasi → akses ruang bersama dicabut untuk kedua anggota. Riwayat shared tidak dapat dibuka kembali melalui aplikasi; akun tetap ada. Ruang dan kontennya masuk jadwal penghapusan (usulan maksimal 30 hari pada penyimpanan aktif; backup memiliki retensi terpisah). Unduhan, screenshot dan salinan di perangkat lain tidak dapat dijamin terhapus. Tidak ada pairing otomatis kembali.

## 8. Information architecture

| Navigasi | Isi |
|---|---|
| Home | Counter, mood, surat terbaru, aktivitas, shortcut doodle |
| Memories | Timeline foto, kalender, bucket list |
| Doodle | Kanvas, galeri gambar sendiri/bersama, kirim |
| Us | Profil, tanggal hubungan, pengaturan, notifikasi, pairing, privasi |

MVP menyembunyikan fitur yang belum tersedia, bukan menampilkan halaman kosong atau tombol tanpa fungsi. Empty state menawarkan satu tindakan yang relevan. Loading, offline, permission denied, error, retry, dan unpaired merupakan state desain wajib.

## 9. Roadmap delapan minggu

Asumsi: solo developer, 2–3 jam per hari, tanpa tanggal kalender tetap.

| Minggu | Fokus | Deliverable |
|---|---|---|
| 1 | Discovery, user flow, design system, spike ExodusUI, definisi privacy | Wireframe, kontrak API dan keputusan teknis |
| 2 | Flutter, Supabase, Workers, RLS, auth, pairing | Dua akun terhubung; test akses lintas pasangan |
| 3 | Dashboard, mood, surat, FCM, retry minimum, unpair | MVP internal P0; pilot dua perangkat |
| 4 | R2, foto, kalender, bucket list | Shared memories privat |
| 5 | CustomPainter, stroke, undo/redo, export, pengiriman doodle | Doodle asinkron |
| 6 | Durable Objects (jika siap), widget, deep link, cache | Fitur Android dan realtime opsional |
| 7 | Security regression, performa, offline/reconnect, privacy | Release candidate |
| 8 | Pilot, bug fixing, signing dan distribusi | v1.0 internal/APK; AAB bila siap |

Jika tertinggal, tunda F12 dan F13 dahulu; jangan memangkas otorisasi, penghapusan data, pengujian keamanan atau error handling. Publikasi Play Store bukan komitmen tanggal tetap karena memerlukan persyaratan dan proses peninjauan yang belum diverifikasi.

## 10. Release gates

**MVP:** seluruh P0 lulus acceptance test, dua perangkat berhasil login/pairing/interaksi, akses lintas pasangan gagal, unpair mencabut akses, tidak ada secret server di APK, serta notifikasi tidak memuat isi privat.

**v1.0:** seluruh P0 dan P1 non-stretch lulus; foto private dan penghapusan diuji, aplikasi menangani offline/reconnect, tidak ada bug blocker atau security issue kritis/tinggi yang belum ditangani. F12/F13 hanya dirilis jika lulus gate masing-masing; jika belum, geser ke v1.1. Keputusan rilis dicatat bersama keterbatasan.

## 11. Risiko dan keputusan terbuka

| Risiko/keputusan | Mitigasi / status |
|---|---|
| Scope terlalu besar | Potong fitur stretch, utamakan pilot minggu 3 |
| Akses media atau pairing bocor | Private R2, validasi membership setiap operasi, RLS dan test negatif |
| Cache privat tertinggal setelah logout/unpair | Cache per akun, hapus saat status berubah, batasi konten yang disimpan |
| ExodusUI tidak kompatibel atau lisensi tidak sesuai | Spike minggu 1; fallback Flutter widgets |
| Vendor lock-in dan kuota | Repository abstraction, ekspor data terkontrol, monitor request/storage, cek harga sebelum rilis |
| Arsitektur E2EE belum ada | Jelaskan bahwa operator server secara teknis bisa mengakses data; jangan klaim E2EE |
| Retensi, penghapusan dan ekspor data | Kebijakan 30 hari aktif merupakan usulan; konfirmasi termasuk backup dan hak kedua pengguna |
| Nama, bahasa dan distribusi | Nama Duodle sementara; bahasa Indonesia awal diusulkan, bahasa Inggris kemudian; APK internal dahulu |
| Pertanyaan harian vs fitur lain | Diposisikan P2 agar roadmap inti tidak melebar; dapat ditukar dengan fitur P1 sesuai hasil pilot |

Referensi visual dari diskusi: SumOne (interaksi), MiniNote (scrapbook), Noteit (doodle/widget), Tsuki's Odyssey (cozy world). Tidak menyalin aset atau merek mereka.

## 12. Status dokumen

Draft baseline, belum disetujui atau diuji. Pilihan prioritas, retensi, target performa, kuota upload dan bahasa merupakan usulan yang perlu dikonfirmasi. Versi SDK, lisensi ExodusUI dan batas layanan terbaru belum diverifikasi karena pencarian web tidak tersedia.
