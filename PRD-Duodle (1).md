# Duodle | Product Requirements Document

**Versi:** 0.3 · Draft untuk review  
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

Arah visual: Warm Doodle Scrapbook; warm paper #FFF8EE, vanilla #F4E6D3, terracotta #A34E37, dusty peach #EAB49B, honey #EBC47D, soft olive #B5B89A, coffee ink #382D28. Font pilihan pengguna: **Gochi Hand** untuk display/heading 1 dan **Gaegu** untuk heading 2, body, label, navigasi. Fallback font sistem untuk kode, teks kecil atau keamanan bila diperlukan. Rive, ExodusUI dan interaksi 3D ditunda; gunakan Flutter Widgets, SVG, CustomPainter dan animasi 2D ringan.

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
| F08 | Memory Lane | P1 | Foto (0–10) atau catatan tanpa foto tersimpan pada timeline privat; upload gagal bisa diulang dan foto dapat dihapus oleh pengunggah |
| F09 | Kalender & anniversary | P1 | Kedua anggota dapat membuat dan mengubah agenda bersama; pengingat opsional |
| F10 | Bucket list | P1 | Keduanya dapat menambah, menandai selesai, mengubah dan menghapus rencana bersama |
| F11 | Doodle canvas & kirim | P1 | Pengguna bisa menggambar, mengubah warna/ketebalan, undo/redo, erase, menyimpan dan mengirim hasil |
| F12 | Realtime drawing | P1, stretch | Keduanya menyetujui sesi, melihat stroke selama sesi; draft tidak disimpan otomatis dan hasil eksplisit dapat disimpan/dikirim |
| F13 | Android home screen widget | P1, stretch | Widget counter dan doodle terbaru (2×2/4×2), preview privat opt-in; tempat terakhir ditahan sampai fitur tempat disepakati |
| F14 | Offline cache & retry | P0 minimal / P1 diperluas | Data terakhir yang aman ditampilkan ketika offline; surat/mood pending dapat dikirim ulang; perluasan media dan sinkronisasi pada v1.0 |
| F15 | Question of the Day | P2 | Jawaban masing-masing baru terlihat ketika keduanya menjawab |
| F16 | Virtual pet, house, garden | P2 | Konsep interaksi bersama akan diuji terpisah |
| F17 | End-to-end encryption | P2 | Desain kriptografi, recovery, multi-device dan audit harus dirancang sebelum klaim E2EE |
| F18 | Lokasi langsung (real-time, opt-in) | P1 | Berbagi lokasi real-time secara opt-in (mati secara default) memakai Android foreground service dengan notifikasi persisten dan tombol Hentikan, menampilkan jarak dan arah pasangan, buka di Maps, tanpa riwayat perjalanan. |

**Di luar scope v1.0:** iOS/web, chat umum, voice/video call, public profile, monetisasi, pelacakan lokasi tersembunyi/tanpa persetujuan, tracking aktivitas pasangan, AI relationship scoring, marketplace, dan multiplayer lebih dari dua orang.

## 7. User journey & screen inventory

**Kontrak navigasi v0.3:** empat tab persisten Beranda, Kenangan, Surat, Kita dan satu aksi tengah Coretan (langsung kanvas). Urutan visual final: Beranda · Kenangan · Coretan · Surat · Kita. Coretan bukan branch daftar kelima; tombol tengah terracotta selalu primary action. Kanvas membuka route modal/fullscreen; Galeri dapat dibuka dari toolbar kanvas, bukan tab tambahan; canvas dan galeri saling mengganti route dengan return branch yang sama (setelah dirty guard). Tab root memelihara scroll/selection; memilih tab tidak menumpuk route. Kalender adalah subview Kenangan; Bucket List hanya di Kita. Tidak ada navbar sebelum pairing aktif. Navbar tampil di root dan Kalender; detail, editor, profil, settings, bucket list, kamera dan kanvas memakai Back/Close tanpa navbar (perubahan dari sebagian mockup untuk mencegah kehilangan draft). Sheet di atas root mempertahankan navbar di belakang scrim non-interaktif. Pada MVP internal P0, hanya destinasi yang siap (Beranda, Surat, Kita); pada v1.0 kelima posisi wajib aktif. Tidak ada tombol mati.

**Status sumber:** 28 artboard WebP di `design.zip`, `01 Foundations.webp`, screenshot bottom bar terbaru; tidak mengakses prototype interaktif Pencil. ID DS merujuk nama file aktual, SC adalah kontrak implementasi; `—` berarti belum ada artboard terpisah. Usulan perubahan ditandai dalam audit desain.

### Flow utama

```mermaid
flowchart TD
 A[Bootstrap] -->|Guest| B[Onboarding / Masuk / Daftar]
 B -->|Session valid| A
 A -->|Unpaired / pending| P[Pairing]
 P --> I[Buat kode / menunggu]
 P --> J[Masukkan kode]
 J --> C[Konfirmasi pasangan]
 C -->|Commit| A
 I -->|Partner join| A
 A -->|Active| H[Beranda]
 H <-->|Tab| M[Kenangan]
 H <-->|Tab| L[Surat]
 H <-->|Tab| K[Kita]
 H --> D[Coretan: aksi tengah]
 M --> D
 L --> D
 K --> D
 H --> MO[Mood sheet]
 H --> LC[Tulis surat]
 L --> LC
 L --> LD[Detail surat]
 M --> MS[Pilih sumber]
 MS --> CA[Kamera / Photo Picker / Catatan]
 CA --> ME[Editor kenangan]
 M --> MD[Detail kenangan]
 M --> CL[Kalender]
 CL --> EV[Editor agenda]
 EV --> DT[Modal tanggal dan waktu]
 K --> BL[Bucket List]
 BL --> BE[Editor impian]
 K --> PR[Profil sendiri / pasangan]
 K --> ST[Pengaturan]
 ST --> UP[Akhiri ruang]
 UP -->|Commit| P
 ST --> DEL[Hapus akun]
 DEL -->|Accepted| B
 D --> DG[Galeri coretan]
 DG --> DD[Detail coretan]
 D -->|Stretch| SI[Mulai bersama]
 SI -->|Dua member join| SH[Kanvas bersama]
 H -->|Stretch| W[Konfigurasi widget]
```

### Aturan alur lintas fitur

- Beranda berisi ringkasan, bukan duplikat seluruh fitur. Tap avatar membuka Kita; tap mood sendiri membuka editor; mood partner read-only. Tap kartu surat membuka detail, tombol Tulis membuka composer. Setelah send/queue, pindah ke Surat agar status bisa ditemukan.
- Kenangan: + selalu memilih sumber; kamera menerima foto ke draft (tidak otomatis upload), galeri menggunakan Android Photo Picker, catatan boleh tanpa foto. Kalender tetap di Kenangan dengan dua filter Timeline/Kalender; indikator mood/anniversary informatif, foto menuju detail, agenda menuju editor. Tambah agenda wajib terlihat.
- Kita: pemilik Bucket List, tanggal hubungan, profil dan pintu masuk Pengaturan. Profil hanya pengaturan identitas/password/logout; Settings memegang notifikasi, app lock, mood visibility, storage, privasi, unpair/hapus akun. Hapus toggle duplikat dan kode pairing setelah active. Profil partner read-only.
- Coretan: Sendiri = hanya pembuat (server privat), Kirim = shared ke partner setelah commit; galeri Semua = hanya item yang sah dilihat, Pribadi = milik sendiri, Terkirim = kiriman yang dibuat sendiri. Jangan tampilkan private partner. Simpan/kirim membuka galeri; dari galeri pensil membuka canvas tanpa loop. Draft hanya hilang jika dikonfirmasi. Bersama dan widget tetap stretch; tidak ada 3D.
- Lokasi langsung di Beranda (`SC-10`), Kita (`SC-15`), dan Pengaturan (`SC-17`) adalah fitur F18 opt-in: mati secara default, memakai Android Foreground Service (`foregroundServiceType="location"`) dengan notifikasi persisten dan tombol **Hentikan**, hanya menyimpan koordinat terbaru (tanpa riwayat), dan berhenti/menghapus data saat dimatikan, logout, atau unpair. Ekspor data tetap flag off sampai kebijakan selesai. Tidak ada CTA yang mengarah ke fitur belum aktif.
- Deep link FCM/widget membangun parent sesuai domain (Surat → detail, Kenangan → detail, Coretan → galeri → detail); auth/membership/app lock/object authorization sebelum render; tidak ada route privat setelah logout/unpair. Dialog, sheet, native picker dan external Maps kembali ke sumber. Error/retry, empty, offline, dirty, permission denied ditentukan per fitur. Offline tidak membuktikan membership aktif; sembunyikan konten privat yang tidak bisa diverifikasi.

### Screen registry: asal, fitur, tujuan dan hasil

| ID / artboard | Screen / fase | Asal / trigger | Fitur dan aksi | Kembali / hasil |
| --- | --- | --- | --- | --- |
| SC-00 / — | Bootstrap (P0) | Launch / app link / session change | Resolve session, membership, feature flags | Replace ke SC-01/02/05/06/07/10, retry jika gagal |
| SC-01 / DS-01 | Onboarding (P0) | SC-00 pertama kali | Mulai → SC-03, Masuk → SC-02, Privasi → SC-01P | Back mengikuti Android |
| SC-01P / — | Kebijakan privasi (P0) | SC-01 privasi / SC-17 link privasi | Dokumen kebijakan dan data | Back ke asal |
| SC-02 / DS-02 | Masuk (P0) | SC-01 Masuk / SC-03 Masuk / SC-00 guest kembali | Email, password, visibility, Google opsional, Lupa → SC-04, Daftar → SC-03 | Sukses replace SC-00 |
| SC-03 / DS-02b | Buat akun (P0) | SC-01 Mulai / SC-02 daftar | Nama, email, password, daftar | Sukses SC-03V bila perlu atau SC-00, back ke asal |
| SC-03V / — | Verifikasi email (P0) | SC-03 signup belum verified | Resend, buka email, status | Callback valid → SC-00 atau SC-02 |
| SC-04 / — | Lupa kata sandi (P0) | SC-02 Lupa kata sandi | Email dan kirim recovery | Konfirmasi generik, back SC-02 |
| SC-05 / — | Reset kata sandi (P0) | Recovery callback email valid | Password baru, konfirmasi | Sukses akhiri recovery → SC-02, invalid → SC-04 |
| SC-06 / DS-03 (hub) | Pairing (P0) | SC-00 unpaired / SC-19 selesai | Buat kode → SC-07, Masukkan → SC-08, Akun → SC-35 | Tidak ada shell, keluar akun melalui SC-35 |
| SC-07 / DS-03 | Buat kode / menunggu (P0) | SC-06 Buat kode / SC-00 pending | Kode 6 karakter, TTL 15 menit, salin/bagikan, batalkan, buat ulang | Sukses replace SC-00, cancel/revoke → SC-06, expiry → regenerasi |
| SC-08 / S · Pairing Expired (varian) | Masukkan kode (P0) | SC-06 Masukkan kode | Input, submit, invalid/expired/already paired/offline | Valid → SC-09, back SC-06, kode baru diminta manual |
| SC-09 / — | Konfirmasi pasangan (P0) | SC-08 preview valid | Nama pengundang minimal, konfirmasi atau batal | Commit → SC-00, batal SC-08, konflik refresh |
| SC-10 / DS-04 + S · Home Offline | Beranda (P0) | SC-00 active / tab Beranda | Counter, mood sendiri → SC-11, mood partner read-only, surat terbaru → SC-14, Tulis → SC-13, avatar → SC-15, widget → SC-32 bila aktif, lokasi langsung → SC-38 | Root, Back Android |
| SC-11 / DS-05 | Suasana hari ini (sheet) (P0) | SC-10 tap mood sendiri | Tenang, Senang, Butuh pelukan, Penuh energi, Lelah, Sedih, catatan, simpan, hapus | Tutup ke SC-10, dirty confirm, pending bila offline |
| SC-12 / DS-06 + S · Letters Empty | Surat (P0) | Tab Surat / Beranda lihat semua / FCM fallback | Daftar surat masuk/terkirim (label arah), unread lokal, pending/failed, Tulis → SC-13, item → SC-14, empty satu CTA | Root, Back → Beranda |
| SC-13 / — | Tulis surat (P0) | SC-12 Tulis / SC-10 Tulis | Penerima tetap partner, isi, draft, kirim, retry | Sent/queued → SC-12 agar status terlihat, batal kembali asal |
| SC-14 / DS-06b | Detail surat (P0) | SC-12 item / SC-10 surat terbaru / FCM | Isi, pengirim, waktu, status, hapus milik sendiri | Back asal, external → SC-12, delete → asal/list |
| SC-15 / DS-07 | Kita (P0) | Tab Kita / SC-10 avatar | Dua avatar, tanggal mulai → SC-16, profil sendiri → SC-35, pasangan → SC-36, lokasi langsung → SC-38, Bucket List → SC-26, Pengaturan → SC-17 | Root, Back → Beranda |
| SC-16 / — | Ubah tanggal hubungan (P0) | SC-15 Ubah/tanggal / SC-10 counter belum diatur | Date picker, simpan, konfirmasi perubahan counter | Sukses/batal → asal, 409 refresh |
| SC-17 / DS-08 | Pengaturan & privasi (P0) | SC-15 gear / SC-35 gear (sumber jelas) | Notifikasi/preview/getar, lokasi langsung → SC-38, kunci aplikasi, visibilitas mood, penyimpanan foto, profil → SC-35, privasi → SC-01P, ekspor → SC-42 jika siap, unpair → SC-19, hapus akun → SC-20 | Back asal, unpaired sembunyikan ruang |
| SC-18 / DS-08 (kontrol inline) | Notifikasi (state) (P0) | SC-17 kontrol notifikasi | Toggle umum/kategori, preview opt-in, izin OS, getar | Tidak push route, feedback di SC-17 |
| SC-19 / — | Akhiri ruang (dialog) (P0) | SC-17 Akhiri ruang | Dampak kedua member, konfirmasi, busy/error | Batal SC-17, commit clear stack → SC-06 |
| SC-20 / — | Hapus akun (P0) | SC-17 Hapus akun | Reauth, dampak, konfirmasi, receipt | Batal SC-17, accepted clear → SC-02 |
| SC-21 / DS-09 | Kenangan / Timeline (P1) | Tab Kenangan / SC-10 shortcut bila ada | Timeline foto/catatan, filter Timeline/Kalender → SC-24, + → SC-22A, item → SC-23 | Root, Back → Beranda |
| SC-22A / DS-10a | Pilih sumber (sheet) (P1) | SC-21 + | Kamera → SC-22B, Galeri → Android Photo Picker, Catatan saja → SC-22 | Picker berhasil → SC-22, cancel kembali timeline/sheet |
| SC-22B / DS-10b | Kamera (P1) | SC-22A Kamera / SC-22 tambah foto | Permission tepat waktu, shutter, flash bila ada, retake, konfirmasi foto | Terima → SC-22 dengan draft, batal → asal |
| SC-22 / DS-10 | Tambah kenangan (P1) | SC-22A catatan/picker / SC-22B foto | Judul opsional, tanggal, caption/cerita, 0–10 foto, tambah/hapus preview, progress, retry | Simpan commit → SC-21, batal → SC-21 dengan dirty guard |
| SC-23 / DS-09b | Detail kenangan (P1) | SC-21 item / FCM / SC-24 marker foto | Foto utama, galeri, judul, cerita, tanggal, tag opsional, edit → SC-23E, hapus author | Back asal, external → SC-21, delete → asal |
| SC-23E / DS-10 (varian perlu) | Ubah kenangan (P1) | SC-23 Ubah kenangan (author) | Reuse editor, version, edit cerita/foto/tanggal | Simpan → SC-23 refresh, batal → SC-23 |
| SC-24 / DS-11 | Kalender (P1) | SC-21 filter Kalender | Bulan, tanggal, agenda hari, marker, + → SC-25, item agenda → SC-25, foto → SC-23 | Timeline/Back → SC-21, tab Kenangan aktif |
| SC-25 / DS-11b | Tambah / ubah acara (P1) | SC-24 + / item agenda | Judul, catatan, tanggal/waktu → SC-25A, reminder opsional, hapus jika edit | Simpan/batal/hapus → SC-24 tanggal asal, konflik refresh |
| SC-25A / DS-11c | Tanggal & waktu (modal) (P1) | SC-25 tap tanggal/jam | Hari ini/besok/tanggal bebas dan jam bebas, pilih/batal | Pilih mengisi draft SC-25 tanpa save server |
| SC-26 / DS-12 | Bucket List (P1) | SC-15 Bucket List | Progress selesai/total, checklist, + → SC-27, menu item → edit/hapus | Back SC-15, tab Kita pemilik |
| SC-27 / — | Tambah / ubah impian (sheet) (P1) | SC-26 + / menu edit | Judul, simpan, cancel, hapus dengan confirm | Kembali SC-26 dan refresh, 409 reload |
| SC-28 / DS-14 | Galeri coretan (P1) | SC-29 ikon Galeri / deep link fallback | Filter Semua/Terkirim/Pribadi milik sendiri, item → SC-30, pensil → SC-29 | Back ke tab asal (external → Beranda), pensil replace ke canvas tanpa stack ganda |
| SC-29 / DS-13 | Kanvas coretan (P1) | Tombol tengah dari tab mana pun / SC-28 pensil | Sendiri/Kirim, Bersama → SC-31A bila aktif, brush, undo/redo, eraser, clear, galeri → SC-28 | Simpan pribadi/kirim commit → replace SC-28, batal/back ke tab asal, dirty guard |
| SC-30 / — | Detail coretan (P1) | SC-28 item / FCM / SC-33 widget | Gambar, pengirim, waktu, status, hapus milik sendiri, retry jika failed | Back ke asal, external → SC-28 |
| SC-31A / DS-15a | Mulai bersama (Stretch) | SC-29 Bersama / undangan FCM valid | Ajak partner, waiting, join, cancel, timeout | Keduanya join → SC-31, batal → SC-29 atau asal external |
| SC-31 / DS-15 | Kanvas bersama (Stretch) | SC-31A kedua member join | Stroke 2D, koneksi, save pribadi/send snapshot, leave | Leave → SC-29/asal, konfirmasi unsaved, reconnect terbatas |
| SC-32 / DS-16 (config board) | Konfigurasi widget (Stretch) | SC-10 Pasang / Android widget picker / SC-17 Widget | Jenis counter/coretan, ukuran launcher, opt-in preview, simpan/batal | Dari picker → launcher, dari app → asal, pin native jika didukung |
| SC-33 / DS-16 (launcher) | Widget Android (Stretch) | Launcher setelah add | Counter → SC-10, coretan opt-in → SC-30, private → app lock/SC-00, tempat hanya jika F18 aktif | External Android, resize |
| SC-34 / — | Konten tidak tersedia (P0) | 404/403/disabled link atau resource dihapus | Pesan generik, kembali | Parent sah atau SC-10/06/02 sesuai guard |
| SC-35 / DS-17 | Profil sendiri (P0) | SC-15 avatar sendiri / SC-17 Profil / SC-06 Akun | Avatar, nama, username, email, ubah password, logout, gear SC-17 | Back asal, logout clear → SC-02 |
| SC-36 / — | Profil pasangan (P0) | SC-15 avatar pasangan / baris Pasangan | Nama, avatar minimal, status terhubung, read-only | Back SC-15 |
| SC-37 / — | Kunci aplikasi (state) (P0) | Launch/resume/deep link saat lock enabled | Android device credential/biometric fallback aman | Berhasil lanjut target terotorisasi, gagal tetap lock |
| SC-38 / — | Lokasi langsung (P1, opt-in) | SC-10 kartu Lokasi / SC-15 Lokasi langsung / SC-17 Pengaturan | Toggle berbagi real-time latar belakang (`/us/location`, alias `/us/places`), interval pembaruan, radar jarak/arah, lokasi pasangan, buka Maps, hentikan | Back asal, external Maps kembali ke app |
| SC-39 / — | Bagikan tempat (P2 flag) | SC-38 + | Nama tempat, link Maps atau koordinat manual, catatan, simpan | Commit → SC-38, batal kembali |
| SC-40 / — | Detail tempat (P2 flag) | SC-38 item / SC-10 kartu / widget bila opt-in | Nama, pengirim, tanggal, simpan favorit, buka Maps, hapus author | Back asal, external Maps kembali ke app |
| SC-41 / — | Penyimpanan foto (P1) | SC-17 Penyimpanan foto | Ukuran cache lokal, bersihkan cache, kuota ruang bila tersedia | Back SC-17, clear hanya cache lokal |
| SC-42 / — | Unduh data (P2 flag) | SC-17 Unduh data jika kebijakan siap | Reauth, scope ekspor, request, status, download privat | Back SC-17 |

## 8. Information architecture

| Menu | Isi utama |
|---|---|
| Beranda | Counter, mood, surat kecil, shortcut widget bila aktif, kartu lokasi langsung (opt-in) |
| Kenangan | Timeline foto/catatan dan kalender |
| Coretan (aksi) | Canvas langsung, galeri dari toolbar, Sendiri/Kirim, Bersama stretch |
| Surat | Inbox/outbox dalam satu daftar, tulis, detail, pending/error |
| Kita | Profil dua orang, tanggal hubungan, Lokasi langsung (opt-in), Bucket List, Pengaturan |

Acceptance: semua CTA punya target SC, semua non-root punya entry dan back; tidak ada duplikasi ownership.

## 9. Roadmap delapan minggu

Asumsi: solo developer, 2–3 jam per hari, tanpa tanggal kalender tetap.

| Minggu | Fokus | Deliverable |
|---|---|---|
| 1 | Discovery, user flow, design system, screen inventory, prototype navigation, definisi privacy | Wireframe, kontrak API dan keputusan teknis |
| 2 | Flutter, Supabase, Workers, RLS, auth, pairing | Dua akun terhubung; test akses lintas pasangan |
| 3 | Dashboard, mood, surat, FCM, retry minimum, unpair | MVP internal P0 (Beranda, Surat, Kita); pilot dua perangkat |
| 4 | R2, foto, kalender, bucket list | Shared memories privat |
| 5 | CustomPainter, stroke, undo/redo, export, pengiriman doodle | Doodle asinkron |
| 6 | Durable Objects (jika siap), widget, deep link, cache | Fitur Android dan realtime opsional |
| 7 | Security regression, performa, offline/reconnect, privacy | Release candidate |
| 8 | Pilot, bug fixing, signing dan distribusi | v1.0 dengan lima posisi bottom bar; AAB bila siap |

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
| Integrasi Rive/ExodusUI/3D menambah scope | Ditunda; Flutter Widgets dan animasi 2D |
| Vendor lock-in dan kuota | Repository abstraction, ekspor data terkontrol, monitor request/storage, cek harga sebelum rilis |
| Arsitektur E2EE belum ada | Jelaskan bahwa operator server secara teknis bisa mengakses data; jangan klaim E2EE |
| Retensi, penghapusan dan ekspor data | Kebijakan 30 hari aktif merupakan usulan; konfirmasi termasuk backup dan hak kedua pengguna |
| Nama, bahasa dan distribusi | Nama Duodle sementara; bahasa Indonesia awal diusulkan, bahasa Inggris kemudian; APK internal dahulu |
| Pertanyaan harian vs fitur lain | Diposisikan P2 agar roadmap inti tidak melebar; dapat ditukar dengan fitur P1 sesuai hasil pilot |

Referensi visual dari diskusi: SumOne (interaksi), MiniNote (scrapbook), Noteit (doodle/widget), Tsuki's Odyssey (cozy world). Tidak menyalin aset atau merek mereka.

## 12. Status dokumen

Draft v0.3 untuk sinkronisasi flow, belum disetujui atau diuji. Seluruh 28 export visual sudah diperiksa; prototype interaktif dan revisi frame belum diuji. Pilihan prioritas, retensi, target performa, kuota upload dan bahasa merupakan usulan yang perlu dikonfirmasi. Versi SDK, lisensi font/aset dan batas layanan terbaru belum diverifikasi karena pencarian web tidak tersedia.
