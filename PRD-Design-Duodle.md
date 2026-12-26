# Duodle | Design Product Requirements Document

**Versi:** 0.1 · Draft desain  
**Platform:** Android · Flutter  
**Konsep:** Warm Doodle Scrapbook  
**Dokumen induk:** `PRD-Duodle.md`, `SRS-Duodle.md`  
**Status:** Usulan baseline untuk UI/UX designer dan developer. Nama Duodle masih sementara.

> A little world, drawn by two.

## 1. Executive summary

Duodle adalah ruang privat untuk dua orang dalam hubungan. Pengalaman visualnya menyerupai jurnal bersama: kertas hangat, coretan tangan, surat, foto, dan catatan keseharian. Produk harus terasa personal tanpa menjadi kekanak-kanakan, terlalu romantis secara visual, atau menyerupai dashboard bisnis.

Dokumen ini menentukan arah visual, design system, struktur halaman, perilaku komponen, aksesibilitas, dan kriteria penerimaan desain. Tidak mengubah arsitektur backend atau business rules dari PRD/SRS induk.

**Keputusan desain terbaru:** Rive dan ExodusUI tidak menjadi dependency MVP maupun syarat v1.0. Karakter animasi kompleks, lingkungan 3D, virtual pet, dan dunia interaktif ditunda hingga fase berikutnya. Gunakan ilustrasi 2D statis dan micro-interaction Flutter sederhana. Doodle canvas tetap merupakan fitur fungsional P1; kolaborasi realtime tetap stretch goal, bukan fitur 3D.

## 2. Tujuan dan prinsip desain

| ID | Tujuan | Kriteria desain |
|---|---|---|
| DG-01 | Hangat dan personal | Warna kertas krem, tinta cokelat, tekstur lembut, aksen tanah dan pastel hangat konsisten di seluruh halaman. |
| DG-02 | Mudah dipakai sehari-hari | Pengguna dapat menemukan mood, surat, dan kenangan tanpa memahami metafora scrapbook terlebih dahulu. |
| DG-03 | Identitas visual khas | Doodle mempunyai fungsi atau konteks yang jelas; tidak sekadar menempelkan stiker pada semua kartu. |
| DG-04 | Ringan di Android | Mayoritas aset statis; animasi pendek; daftar panjang lazy-loaded; tidak ada runtime 3D. |
| DG-05 | Aman dan tidak menghakimi | Status privasi, pairing, pengiriman, dan kegagalan jelas; tidak ada skor hubungan, penalti streak, atau tekanan untuk membalas. |
| DG-06 | Terbaca dan inklusif | Kontras, label, target sentuh, ukuran teks sistem, dan TalkBack diperhatikan. |

Target pengguna tetap mengikuti PRD produk. Preferensi estetika belum divalidasi; lakukan pilot pada dua pengguna sebelum menjadikan tema sebagai keputusan permanen.

## 3. Art direction

**Kata kunci:** warm, cozy, handmade, intimate, tactile, nostalgic, calm.

Referensi konsep: MiniNote untuk scrapbook dan catatan; SumOne untuk interaksi ringan; Noteit untuk pertukaran coretan; ilustrasi stationery editorial untuk tekstur kertas dan garis tinta. Referensi ini hanya acuan pendekatan, bukan sumber aset untuk disalin.

| Elemen | Gunakan | Hindari |
|---|---|---|
| Permukaan | Kertas matte, kartu berwarna krem, aksen selotip dan garis tipis | Glassmorphism, neon, gradient dominan, blur berat |
| Ilustrasi | Bentuk 2D, outline sedikit organik, objek sehari-hari | 3D render, karakter detail, stiker berlebihan |
| Komposisi | Ruang kosong, satu fokus utama, grid teratur dengan aksen asimetris | Bento grid di setiap halaman, semua konten dimasukkan ke kartu |
| Foto | Foto asli, frame polaroid opsional, caption kecil | Rotasi yang mengganggu keterbacaan, filter warna wajib |
| Emosi | Ekspresi sederhana dan label yang jelas | Stereotip gender, warna sebagai satu-satunya penanda mood |
| Dekorasi | Bunga, bintang kecil, amplop, pensil, daun, matahari, coretan | Hati di setiap elemen, ornamen di balik teks panjang |

Gunakan rule of thumb visual 70% permukaan netral, 20% aksen lembut, 10% aksen kuat. Proporsi ini panduan komposisi, bukan aturan piksel. Doodle tidak boleh menggeser kontrol utama atau mempersempit area baca.

## 4. Design system

### 4.1 Color tokens

| Token | Hex | Penggunaan |
|---|---|---|
| `background` / Warm Paper | `#FFF8EE` | Latar utama |
| `surface` / Porcelain Paper | `#FFFCF6` | Form, surat, kartu penting |
| `surfaceSecondary` / Vanilla | `#F4E6D3` | Section, chip netral, area scrapbook |
| `primary` / Terracotta | `#A34E37` | CTA, navigasi aktif, link |
| `onPrimary` | `#FFFFFF` | Teks dan ikon di atas primary |
| `peach` / Dusty Peach | `#EAB49B` | Aksen lembut, ilustrasi |
| `honey` | `#EBC47D` | Kalender, label dekoratif |
| `olive` / Soft Olive | `#B5B89A` | Tanaman, kartu aktivitas |
| `rose` / Rose Clay | `#D9A49D` | Surat dan dekorasi |
| `ink` / Coffee Ink | `#382D28` | Judul, body, ikon utama |
| `inkMuted` / Muted Ink | `#6F5B50` | Metadata dan teks sekunder |
| `outline` | `#8B7564` | Batas input dan kontrol yang memerlukan kontras |
| `outlineDecorative` | `#DBC8B4` | Divider dekoratif dan garis kertas |
| `success` | `#426448` | Status sukses dengan label/icon |
| `error` | `#A02F32` | Error, validasi dan tindakan destruktif |
| `warning` | `#78531F` | Peringatan dan status pending |

Gunakan `ink` pada aksen pastel. Jangan memakai teks putih pada peach, honey, olive atau rose tanpa verifikasi kontras. Terracotta adalah CTA utama, bukan warna isi setiap halaman. Warna status tidak menjadi satu-satunya penyampai informasi.

MVP menggunakan warm light theme. Dark mode menjadi backlog; jangan sekadar melakukan inversi warna. Tema sistem gelap tidak boleh membuat elemen light theme menjadi tidak terbaca.

### 4.2 Typography

Font diusulkan dibundel lokal dan diverifikasi lisensinya sebelum distribusi. Maksimal dua font family utama.

| Style | Font usulan    | Ukuran dasar / line height | Penggunaan |
|---|----------------|----------------------------|---|
| Display | Gochi Hand     | 36 / 46 sp                 | Anniversary, judul emosional |
| Heading 1 | Gochi Hand     | 30 / 38 sp                 | Judul halaman |
| Heading 2 | Gaegu Bold     | 22 / 28 sp                 | Judul section |
| Title | Gaegu SemiBold | 18 / 24 sp                 | Judul item dan kartu |
| Body | Gaegu Regular  | 16 / 24 sp                 | Isi surat dan deskripsi |
| Button | Gaegu Bold     | 16 / 22 sp                 | CTA dan form |
| Caption | Gaegu SemiBold | 12–13 / 18 sp              | Tanggal dan metadata |

Tulisan tangan hanya untuk judul pendek atau aksen; jangan gunakan pada semua body, input, error, kode pairing atau informasi keamanan. Kode pairing memakai karakter yang mudah dibedakan; angka counter gunakan digit terbaca. Semua ukuran mengikuti text scaling sistem, bukan dikunci pada tinggi tetap.

### 4.3 Layout dan spacing

- Baseline artboard: 360 × 800 dp; evaluasi juga pada lebar 320, 393, dan 430 dp serta landscape bila didukung. Angka merupakan target pengujian, bukan daftar resolusi perangkat.
- Spacing tokens: 4, 8, 12, 16, 24, 32, 48 dp. Margin halaman 20 dp, dapat menjadi 16 dp pada layar sempit.
- Corner radius: 8 dp untuk chip, 12 dp untuk input, 16 dp untuk kartu; bentuk tidak harus selalu pill.
- Border: 1–1,5 dp untuk permukaan; doodle stroke visual 1,5–2,5 dp pada ilustrasi ukuran normal.
- Target sentuh minimal 48 × 48 dp; ikon visual 24 dp untuk navigasi, 16–20 dp untuk metadata. Ikuti safe area dan window insets Android.
- Shadow minimal atau tidak ada; tekstur halus hanya pada permukaan luas dan tidak mengurangi keterbacaan.
- Layout harus reflow saat keyboard terbuka atau text scaling membesar. Hindari absolute positioning untuk konten dinamis.

### 4.4 Iconography dan ilustrasi

Gunakan Doodle Icons bila lisensi dan asetnya cocok. Buat icon set konsisten dengan bentuk, stroke, viewBox, dan alignment yang sama. Gunakan ikon platform atau custom SVG untuk aksi sensitif seperti back, delete, visibility password, dan close agar familiar.

Set ilustrasi minimum: dua karakter 2D netral yang dapat dipersonalisasi secara sederhana, amplop, kamera/polaroid, notebook, pensil, bunga, bintang, kalender, dan enam ekspresi mood. Karakter statis opsional; tidak memerlukan rig, mesh, atau state machine.

Aset dekoratif diberi semantics exclude; ikon fungsional memiliki label. Hindari mengambil aset aplikasi referensi tanpa hak penggunaan.

## 5. Information architecture

| Tab | Fungsi | Fase |
|---|---|---|
| Home | Counter, mood, surat, aktivitas terbaru | P0 |
| Memories | Timeline, kalender, bucket list | P1 |
| Doodle | Kanvas, riwayat, pengiriman | P1 |
| Us | Profil, tanggal hubungan, pairing, privasi, pengaturan | P0 |

MVP awal hanya menampilkan navigasi yang benar-benar berfungsi (Home dan Us); surat dan mood dapat dibuka dari Home. Setelah Memories dan Doodle siap, aktifkan empat tab. Label tab tetap tampil; jangan hanya mengandalkan ikon. Android Back harus kembali ke halaman sebelumnya secara wajar dan mengonfirmasi bila pengguna akan kehilangan draft.

Flow utama: Onboarding → Login/register → Pairing → Home. Dari Home: Mood, Letters, Doodle (ketika tersedia), Memories (ketika tersedia). Us menyediakan pengaturan, notifikasi, unpair, dan penghapusan akun.

## 6. Screen requirements

P0 = MVP minggu 3; P1 = target v1.0; stretch = hanya jika lulus pengujian. ID fitur mengikuti PRD produk.

| Screen / ID | Fase | Layout dan interaksi wajib | Acceptance criteria |
|---|---|---|---|
| DS-01 Onboarding / F01 | P0 | 1–2 halaman ilustrasi buku dan amplop, headline, CTA mulai, akses login, tautan privasi. | Tidak ada animasi wajib; pengguna bisa lanjut tanpa tutorial panjang. |
| DS-02 Login & Register / F01 | P0 | Permukaan kertas, field berlabel, password visibility, validasi inline, reset password. | Keyboard tidak menutup CTA; error jelas; data input yang aman tidak hilang akibat error. |
| DS-03 Pairing / F02 | P0 | Dua aksi: buat kode / masukkan kode. Halaman kode dengan copy/share, expiry, state waiting, identitas pengundang dan konfirmasi. | Kode mudah disalin; expired, invalid dan already paired mempunyai pesan berbeda; tidak mengklaim sukses sebelum server mengonfirmasi. |
| DS-04 Home / F03 | P0 | Sapaan, counter hari bersama, mood sendiri/pasangan, shortcut surat, aktivitas ringkas; doodle statis kecil. | Informasi hari bersama menjadi fokus; aksi mood/surat terlihat tanpa ornamen berlebih; fitur belum aktif disembunyikan. |
| DS-05 Mood / F04 | P0 | Bottom sheet atau halaman dengan ekspresi 2D, label mood, catatan opsional, simpan dan hapus. | Mood dapat dipilih tanpa membedakan warna; tampilkan waktu update dan status belum berbagi. |
| DS-06 Letters / F05 | P0 | Daftar surat dengan amplop, nama pengirim, tanggal; detail pada kertas yang mudah dibaca; compose dengan draft dan send. | Unread memiliki label; pending, sent, failed dibedakan; retry tidak membuat duplikasi; teks panjang dapat digulir. |
| DS-07 Us / F03,F07 | P0 | Dua avatar, nama, tanggal mulai hubungan, notifikasi, lokasi langsung (opt-in), privasi dan account settings. | Edit tanggal/profil mengikuti aturan server; berbagi lokasi mati secara default dengan kontrol hentikan jelas dan tanpa pelacakan tersembunyi. |
| DS-08 Settings & Privacy / F06,F07 | P0 | Native-feeling list, preferensi notifikasi, visibilitas preview, unpair, penghapusan akun. | Tindakan destruktif terpisah dan dikonfirmasi dengan penjelasan dampak; tidak menghalangi pengguna keluar. |
| DS-09 Memories / F08 | P1 | Timeline kronologis, frame foto sederhana, tanggal, caption, detail foto, tombol tambah. | Thumbnail lazy-loaded, upload progress dan retry jelas; hanya aksi yang diizinkan server ditampilkan. |
| DS-10 Add Memory / F08 | P1 | Android Photo Picker, preview, caption, upload, batal. | User mengetahui status upload; tidak meminta akses seluruh galeri jika picker sudah cukup. |
| DS-11 Calendar / F09 | P1 | Grid tanggal yang terbaca, indikator event, daftar agenda, editor event/reminder. | Indikator bukan warna saja; tanggal dapat dibaca TalkBack; reminder opt-in. |
| DS-12 Bucket List / F10 | P1 | Checklist rencana, status, tambah/edit dan konfirmasi hapus. | Item selesai tidak hilang tanpa aksi; perubahan kedua anggota tercermin. |
| DS-13 Doodle Canvas / F11 | P1 | Kanvas terang, brush, warna, ukuran, eraser, undo/redo, clear, save dan send. | Toolbar tidak menutupi kanvas; dapat menggambar lokal; konfirmasi clear dan keluar tanpa save; progress pengiriman jelas. |
| DS-14 Doodle Gallery / F11 | P1 | Thumbnail, tanggal, pengirim, detail gambar, aksi sesuai permission. | Coretan asli tidak terpotong karena layar berbeda; load/error/empty tersedia. |
| DS-15 Shared Canvas / F12 | Stretch | Kanvas sama seperti DS-13, indikator partner connected dan reconnecting. | Tidak menampilkan stroke sebagai tersimpan sebelum konfirmasi; tersedia jalur doodle asinkron saat gagal. |
| DS-16 Android Home Widget / F13 | Stretch | Preview doodle atau counter, opsi privasi dan ukuran widget. | Konten privat tidak otomatis ditampilkan; widget kosong atau generik setelah logout/unpair sesuai kemampuan platform. |

### 6.1 Home composition (wireframe tekstual)

```text
┌─────────────────────────────────┐
│ Sabtu, 5 Desember        [Us]  │
│ Halo, kalian!                   │
│                                 │
│   [ilustrasi doodle kecil]       │
│       248 hari bersama          │
│       Sejak 1 April             │
│                                 │
│ Suasana hari ini                │
│ [Mood kamu]   [Mood pasangan]    │
│                                 │
│ Surat kecil                     │
│ [Amplop] Ada surat untukmu      │
│               [Tulis surat]     │
│                                 │
│ Kenangan terbaru (P1)           │
│ [foto] caption dan tanggal      │
│                                 │
│ Home   Memories   Doodle   Us   │
└─────────────────────────────────┘
```

Contoh teks dan angka hanya placeholder visual, bukan data pengguna. Bagian kenangan, tab Memories dan Doodle disembunyikan pada P0. Jangan menampilkan status seperti "pasangan belum peduli" atau menghukum pengguna yang tidak mengisi mood.

### 6.2 Content style

Bahasa Indonesia sebagai default usulan; penamaan fitur boleh menggunakan English sebagai aksen jika masih jelas. Gunakan sentence case, kata sederhana dan pesan spesifik. Jangan mencampur bahasa dalam kontrol yang sama tanpa alasan. Hindari bahasa yang menekan.

| State | Contoh copy |
|---|---|
| Empty letters | Belum ada surat. Tulis sesuatu untuk pasanganmu. |
| Offline | Kamu sedang offline. Menampilkan data terakhir yang tersedia. |
| Pending | Surat tersimpan di perangkat, menunggu koneksi. |
| Upload error | Foto belum berhasil diunggah. Coba lagi. |
| Pairing expired | Kode ini sudah kedaluwarsa. Minta kode baru. |
| Mood empty | Belum berbagi suasana hati hari ini. |
| Generic notification | Ada sesuatu yang baru di ruang kalian. |
| Unpair | Mengakhiri ruang bersama akan mencabut akses kedua akun ke konten bersama. |

Copy penghapusan data harus mengikuti kebijakan final di PRD/SRS, termasuk batas penghapusan pada backup dan salinan eksternal.

## 7. Component library

| Komponen | Varian dan state |
|---|---|
| `DoodleButton` | Primary terracotta, secondary outline, text, destructive; enabled/pressed/focused/disabled/loading |
| `PaperCard` | Plain, note, photo; decoration opsional; selectable hanya jika berfungsi |
| `DoodleIcon` | Navigation, action, decorative; semantic label bila fungsional |
| `DoodleTextField` | Default, focused, filled, error, disabled, multiline, password |
| `MoodChip` | Default, selected, disabled; icon + text + selection indicator |
| `LetterTile` | Unread, read, pending, failed; tanpa read receipt wajib untuk pengirim |
| `PolaroidTile` | Loading, available, failed, private/unavailable; rasio tetap dan caption fleksibel |
| `SyncStatus` | Offline, pending, syncing, sent, failed; teks dan ikon |
| `DoodleBottomNav` | Selected, unselected, optional badge; label tetap |
| `PaperSheet` | Bottom sheet dengan drag handle, title, close dan scroll sesuai ukuran |
| `EmptyState` | Satu ilustrasi opsional, judul singkat, penjelasan, maksimal satu CTA utama |
| `ConfirmationDialog` | Batal, konfirmasi; varian destruktif dengan konsekuensi eksplisit |

State umum setiap layar: initial/loading, content, empty, error/retry, offline/cached, unauthenticated/unpaired (bila relevan). Konten cached yang tidak lagi berhak diakses tidak boleh dianggap valid; sinkronkan invalidasi akses sesuai SRS dan hapus cache ketika logout/unpair diketahui. Jangan tampilkan spinner tanpa akhir atau tombol dummy.

## 8. Motion, 2D assets dan batasan 3D

| Interaksi | Teknik Flutter | Durasi usulan |
|---|---|---|
| Button press | AnimatedScale / overlay | 80–120 ms |
| Mood selected | AnimatedContainer / AnimatedScale | 120–180 ms |
| Empty/content transition | AnimatedSwitcher | 150–220 ms |
| Buka surat | Fade dan slide ringan, tanpa 3D | 180–250 ms |
| Navigation | Transisi standar Material/platform | Default framework |
| Canvas | CustomPainter, repaint lokal | Mengikuti input pengguna |

Hormati preferensi pengurangan animasi; jika aktif, gunakan transisi minimal atau langsung. Tidak ada looping dekoratif terus menerus atau animasi background pada layar idle. Efek haptic ringan opsional, tidak menjadi satu-satunya feedback.

**Ditunda:** Rive, ExodusUI, 3D model, rigged characters, scene rendering, virtual pet/house/garden, animasi karakter berbasis state machine, parallax kompleks, dan physics dekoratif. Fitur ini dapat dievaluasi ulang setelah pilot. Jangan menambahkan package atau membuat placeholder UI untuk fitur tersebut saat MVP.

## 9. Implementasi Flutter dan aset

Gunakan Material 3 sebagai fondasi komponen dan semantics; kustomisasi ThemeData/ColorScheme/ThemeExtension agar tampilan tidak generik. Widget reusable mengendalikan token, bukan hardcode warna di setiap page. Riverpod untuk state; GoRouter untuk routing sesuai SRS. Gunakan `flutter_svg` untuk ikon vektor, `CustomPainter` untuk kanvas, dan WebP untuk tekstur/foto bila sesuai kualitas.

```text
apps/mobile/
├── assets/
│   ├── icons/doodle/
│   ├── illustrations/
│   ├── textures/
│   └── fonts/
└── lib/
    ├── app/theme/
    │   ├── app_colors.dart
    │   ├── app_typography.dart
    │   ├── app_spacing.dart
    │   ├── app_motion.dart
    │   └── app_theme.dart
    ├── shared/widgets/
    └── features/
```

Asset budget usulan: ikon sederhana ≤ 10 KB, ilustrasi sederhana ≤ 60 KB, tekstur WebP ≤ 150 KB, gambar thumbnail umumnya 30–80 KB. Ukur aset nyata; file SVG kompleks dapat lebih mahal untuk dirender daripada raster. Hindari memasukkan semua varian ilustrasi sekaligus. Lazy load foto, decode sesuai ukuran tampil, cache terbatas dan terisolasi per akun. Data foto privat tidak disimpan pada direktori publik aplikasi tanpa tindakan eksplisit pengguna.

## 10. Accessibility, usability dan privacy acceptance

- Target kontras WCAG AA: 4,5:1 untuk teks biasa, 3:1 untuk teks besar dan batas kontrol fungsional yang relevan. Verifikasi seluruh kombinasi, state, dan overlay, bukan hanya token dasar.
- Ukuran target sentuh minimal 48 dp, focus order logis, TalkBack label pada aksi dan status, tidak menggunakan warna sebagai satu-satunya indikator.
- Uji text scale 1.0, 1.3, dan 2.0 serta font sistem besar; tidak ada teks penting yang terpotong atau kontrol yang tidak dapat diakses.
- Uji keyboard, gesture navigation, back, rotasi sesuai konfigurasi yang didukung, dan permission denial. Pengguna tidak dipaksa memberikan izin notifikasi untuk menggunakan fitur dasar.
- Notifikasi generik secara default; preview surat/foto dan widget bersifat opt-in dan dapat dimatikan.
- Jangan mengklaim E2EE; proteksi UI bukan pengganti RLS, authorization server, dan kebijakan storage pada SRS.
- Profiling pada perangkat fisik: target 60 fps pada layar 60 Hz untuk interaksi normal, frame budget ~16,7 ms; target startup mengikuti SRS. Ini target uji, bukan hasil benchmark.

## 11. Deliverables dan timeline desain

| Waktu | Fokus | Deliverable |
|---|---|---|
| Minggu 1, hari 1–2 | Visual discovery dan user flow | Moodboard, token warna/typography, scope P0/P1 |
| Minggu 1, hari 3–4 | Wireframe | Flow auth, pairing, home, mood, letters, us, privacy |
| Minggu 1, hari 5–7 | High fidelity | P0 screens, reusable component variants, state screens, prototype |
| Minggu 2–3 | Design QA sambil implementasi | Review auth/pairing, copy dan error state, pilot P0 |
| Minggu 4–5 | P1 screens | Memories, calendar, bucket list, doodle canvas dan gallery |
| Minggu 6 | Android/stretch | Widget dan shared canvas hanya jika feasible |
| Minggu 7–8 | QA, revisi, handoff | Accessibility, usability, performance review; design freeze sebelum release |

Buat file desain di Penpot atau Figma (pilihan tool belum ditetapkan) dengan halaman `01 Foundations`, `02 Components`, `03 MVP Screens`, `04 V1 Screens`, `05 States`, `06 Prototype`, dan `07 Handoff`. Handoff mencakup token, ukuran, aset SVG/WebP, copy, aturan responsive, dan acceptance criteria. Dokumen ini belum mencakup mockup high-fidelity yang benar-benar digambar atau diuji.

## 12. Design release checklist

- [ ] Art direction disetujui oleh pengguna pilot; palet warm dan ilustrasi doodle konsisten.
- [ ] Semua halaman P0 memiliki state loading/empty/error/offline yang relevan.
- [ ] Flow auth, pairing, mood, letters, privacy dan unpair dapat ditelusuri pada prototype.
- [ ] Komponen memiliki varian disabled/focused/pressed/error dan semantics yang tepat.
- [ ] CTA, teks, ikon dan input lulus pengujian kontras serta ukuran sentuh.
- [ ] Layout diuji pada layar sempit dan text scale besar; tidak ada overflow.
- [ ] Aset memiliki lisensi penggunaan yang sesuai, ukuran masuk budget yang disepakati.
- [ ] Tidak ada Rive, ExodusUI atau runtime 3D sebagai dependency wajib.
- [ ] Notifikasi dan widget tidak mengekspos konten privat secara default.
- [ ] Fitur belum tersedia disembunyikan; tidak ada CTA mati.
- [ ] Pilot dua perangkat berhasil; masalah desain utama dicatat dan diperbaiki.
- [ ] P1/stretch hanya diaktifkan ketika implementasi dan acceptance test terkait lulus.

## 13. Keputusan terbuka dan risiko

| Keputusan/risiko | Status |
|---|---|
| Nama Duodle dan tagline | Sementara, perlu persetujuan |
| Palet warm, Patrick Hand + Nunito | Usulan baseline; uji kontras dan keterbacaan nyata |
| Rive/ExodusUI dan 3D | Ditunda; revisi PRD/SRS induk saat baseline ini disetujui |
| Tema gelap | Backlog, bukan syarat MVP |
| Bahasa | Indonesia usulan awal; English opsional kemudian |
| Ilustrasi berlebihan | Batasi ornamen, prioritaskan fungsi dan ruang kosong |
| Asset licensing | Belum diverifikasi; gunakan aset berlisensi sesuai kebutuhan atau buat sendiri |
| Platform dan performa | Android-only; perlu uji device nyata dan versi dependency |
| Privasi setelah unpair | Ikuti business rules SRS; kebijakan retensi final masih terbuka |

Dokumen ini merupakan spesifikasi desain draft, bukan bukti bahwa UI, aksesibilitas, performa atau keamanan telah lulus uji. PRD/SRS sebelumnya masih memuat eksplorasi ExodusUI; keputusan penundaan dalam dokumen ini dimaksudkan sebagai revisi arah desain dan perlu diselaraskan pada dokumen induk. Tidak ada verifikasi live atas versi package atau lisensi karena web search tidak tersedia.
