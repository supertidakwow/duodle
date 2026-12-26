# Duodle | Design Product Requirements Document

**Versi:** 0.3 · Draft desain  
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

Font pilihan pengguna: **Gaegu dan Gochi Hand**. Bundel lokal, cek lisensi dan uji keterbacaan sebelum distribusi. Token berikut mengikuti screenshot `01 Foundations.webp`; fallback sistem dan token nav adalah usulan implementasi.

| Style | Font | Ukuran dasar / line height | Penggunaan |
|---|---|---|---|
| Display | Gochi Hand Regular | 36 / 44 sp | Anniversary, counter dan headline |
| Heading 1 | Gochi Hand Regular | 30 / 40 sp | Judul halaman |
| Heading 2 | Gaegu Bold | 22 / 30 sp | Judul section |
| Title | Gaegu Bold | 18 / 26 sp | Judul item dan kartu |
| Body | Gaegu Regular | 16 / 26 sp | Surat, deskripsi dan form |
| Button | Gaegu Bold | 16 / 24 sp | CTA |
| Navigation | Gaegu Bold | 14–16 / 20 sp | Kelima label bottom bar |
| Caption | Gaegu Bold / fallback sistem | 13 / 20 sp | Tanggal, metadata |
| Code / sensitive text | Font sistem (monospace untuk kode) | 16 / 24 sp | Pairing, error, privasi, kode recovery |

Gaegu bisa tampak kecil pada ukuran nominal yang sama, terutama di widget. Hindari text tracking ekstrem; gunakan text scale sistem, ukur kontras dan uji dua perangkat. Gochi Hand hanya satu weight; gunakan Gaegu Bold untuk penekanan dan petakan semibold ke Bold (Light/Regular/Bold). Font sistem adalah fallback fungsional, bukan font identitas ketiga. Widget Glance dapat menggunakan font sistem untuk isi; heading dekoratif bitmap hanya opsional, dengan label aksesibel.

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

## 5. Information architecture & bottom bar

**Kontrak navigasi v0.3:** empat tab persisten Beranda, Kenangan, Surat, Kita dan satu aksi tengah Coretan (langsung kanvas). Urutan visual final: Beranda · Kenangan · Coretan · Surat · Kita. Coretan bukan branch daftar kelima; tombol tengah terracotta selalu primary action. Kanvas membuka route modal/fullscreen; Galeri dapat dibuka dari toolbar kanvas, bukan tab tambahan; canvas dan galeri saling mengganti route dengan return branch yang sama (setelah dirty guard). Tab root memelihara scroll/selection; memilih tab tidak menumpuk route. Kalender adalah subview Kenangan; Bucket List hanya di Kita. Tidak ada navbar sebelum pairing aktif. Navbar tampil di root dan Kalender; detail, editor, profil, settings, bucket list, kamera dan kanvas memakai Back/Close tanpa navbar (perubahan dari sebagian mockup untuk mencegah kehilangan draft). Sheet di atas root mempertahankan navbar di belakang scrim non-interaktif. Pada MVP internal P0, hanya destinasi yang siap (Beranda, Surat, Kita); pada v1.0 kelima posisi wajib aktif. Tidak ada tombol mati.

**Status sumber:** 28 artboard WebP di `design.zip`, `01 Foundations.webp`, screenshot bottom bar terbaru; tidak mengakses prototype interaktif Pencil. ID DS merujuk nama file aktual, SC adalah kontrak implementasi; `—` berarti belum ada artboard terpisah. Usulan perubahan ditandai dalam audit desain.

**Spesifikasi bottom bar:** bentuk kapsul surface `#FFFCF6`, outline dekoratif, icon 24 dp, label Gaegu, selected primary `#A34E37`, inactive inkMuted `#6F5B50`; Coretan lingkaran primary dengan pensil putih. Usulan margin horizontal 16–20 dp, tinggi 72–80 dp + safe area, radius kapsul 36–40 dp; hit target masing-masing ≥48 dp. No shadow berat, no gradient. Coretan selalu berwarna primary tetapi semantics action, bukan selected tab. Jangan memampatkan label saat font scale besar; gunakan layout adaptif. Pertahankan warna/token Foundations, bukan membuat palet baru.

## 6. Screen requirements dan handoff

| Screen / frame | Status / fase | Konten dan kontrol | Asal / hasil |
| --- | --- | --- | --- |
| SC-00 Bootstrap / — | Perlu desain / P0 | Resolve session, membership, feature flags | Launch / app link / session change → Replace ke SC-01/02/05/06/07/10, retry jika gagal |
| SC-01 Onboarding / DS-01 | Ada; revisi sesuai audit / P0 | Mulai → SC-03, Masuk → SC-02, Privasi → SC-01P | SC-00 pertama kali → Back mengikuti Android |
| SC-01P Kebijakan privasi / — | Perlu desain / P0 | Dokumen kebijakan dan data | SC-01 privasi / SC-17 link privasi → Back ke asal |
| SC-02 Masuk / DS-02 | Ada; revisi sesuai audit / P0 | Email, password, visibility, Google opsional, Lupa → SC-04, Daftar → SC-03 | SC-01 Masuk / SC-03 Masuk / SC-00 guest kembali → Sukses replace SC-00 |
| SC-03 Buat akun / DS-02b | Ada; revisi sesuai audit / P0 | Nama, email, password, daftar | SC-01 Mulai / SC-02 daftar → Sukses SC-03V bila perlu atau SC-00, back ke asal |
| SC-03V Verifikasi email / — | Perlu desain / P0 | Resend, buka email, status | SC-03 signup belum verified → Callback valid → SC-00 atau SC-02 |
| SC-04 Lupa kata sandi / — | Perlu desain / P0 | Email dan kirim recovery | SC-02 Lupa kata sandi → Konfirmasi generik, back SC-02 |
| SC-05 Reset kata sandi / — | Perlu desain / P0 | Password baru, konfirmasi | Recovery callback email valid → Sukses akhiri recovery → SC-02, invalid → SC-04 |
| SC-06 Pairing / DS-03 (hub) | Ada; revisi sesuai audit / P0 | Buat kode → SC-07, Masukkan → SC-08, Akun → SC-35 | SC-00 unpaired / SC-19 selesai → Tidak ada shell, keluar akun melalui SC-35 |
| SC-07 Buat kode / menunggu / DS-03 | Ada; revisi sesuai audit / P0 | Kode 6 karakter, TTL 15 menit, salin/bagikan, batalkan, buat ulang | SC-06 Buat kode / SC-00 pending → Sukses replace SC-00, cancel/revoke → SC-06, expiry → regenerasi |
| SC-08 Masukkan kode / S · Pairing Expired (varian) | Ada; revisi sesuai audit / P0 | Input, submit, invalid/expired/already paired/offline | SC-06 Masukkan kode → Valid → SC-09, back SC-06, kode baru diminta manual |
| SC-09 Konfirmasi pasangan / — | Perlu desain / P0 | Nama pengundang minimal, konfirmasi atau batal | SC-08 preview valid → Commit → SC-00, batal SC-08, konflik refresh |
| SC-10 Beranda / DS-04 + S · Home Offline | Ada; revisi sesuai audit / P0 | Counter, mood sendiri → SC-11, mood partner read-only, surat terbaru → SC-14, Tulis → SC-13, avatar → SC-15, widget → SC-32 bila aktif, tempat → SC-38 bila aktif | SC-00 active / tab Beranda → Root, Back Android |
| SC-11 Suasana hari ini (sheet) / DS-05 | Ada; revisi sesuai audit / P0 | Tenang, Senang, Butuh pelukan, Penuh energi, Lelah, Sedih, catatan, simpan, hapus | SC-10 tap mood sendiri → Tutup ke SC-10, dirty confirm, pending bila offline |
| SC-12 Surat / DS-06 + S · Letters Empty | Ada; revisi sesuai audit / P0 | Daftar surat masuk/terkirim (label arah), unread lokal, pending/failed, Tulis → SC-13, item → SC-14, empty satu CTA | Tab Surat / Beranda lihat semua / FCM fallback → Root, Back → Beranda |
| SC-13 Tulis surat / — | Perlu desain / P0 | Penerima tetap partner, isi, draft, kirim, retry | SC-12 Tulis / SC-10 Tulis → Sent/queued → SC-12 agar status terlihat, batal kembali asal |
| SC-14 Detail surat / DS-06b | Ada; revisi sesuai audit / P0 | Isi, pengirim, waktu, status, hapus milik sendiri | SC-12 item / SC-10 surat terbaru / FCM → Back asal, external → SC-12, delete → asal/list |
| SC-15 Kita / DS-07 | Ada; revisi sesuai audit / P0 | Dua avatar, tanggal mulai → SC-16, profil sendiri → SC-35, pasangan → SC-36, Bucket List → SC-26, Pengaturan → SC-17, tempat → SC-38 bila aktif | Tab Kita / SC-10 avatar → Root, Back → Beranda |
| SC-16 Ubah tanggal hubungan / — | Perlu desain / P0 | Date picker, simpan, konfirmasi perubahan counter | SC-15 Ubah/tanggal / SC-10 counter belum diatur → Sukses/batal → asal, 409 refresh |
| SC-17 Pengaturan & privasi / DS-08 | Ada; revisi sesuai audit / P0 | Notifikasi/preview/getar, kunci aplikasi, visibilitas mood, penyimpanan foto, profil → SC-35, privasi → SC-01P, ekspor → SC-42 jika siap, unpair → SC-19, hapus akun → SC-20 | SC-15 gear / SC-35 gear (sumber jelas) → Back asal, unpaired sembunyikan ruang |
| SC-18 Notifikasi (state) / DS-08 (kontrol inline) | Ada; revisi sesuai audit / P0 | Toggle umum/kategori, preview opt-in, izin OS, getar | SC-17 kontrol notifikasi → Tidak push route, feedback di SC-17 |
| SC-19 Akhiri ruang (dialog) / — | Perlu desain / P0 | Dampak kedua member, konfirmasi, busy/error | SC-17 Akhiri ruang → Batal SC-17, commit clear stack → SC-06 |
| SC-20 Hapus akun / — | Perlu desain / P0 | Reauth, dampak, konfirmasi, receipt | SC-17 Hapus akun → Batal SC-17, accepted clear → SC-02 |
| SC-21 Kenangan / Timeline / DS-09 | Ada; revisi sesuai audit / P1 | Timeline foto/catatan, filter Timeline/Kalender → SC-24, + → SC-22A, item → SC-23 | Tab Kenangan / SC-10 shortcut bila ada → Root, Back → Beranda |
| SC-22A Pilih sumber (sheet) / DS-10a | Ada; revisi sesuai audit / P1 | Kamera → SC-22B, Galeri → Android Photo Picker, Catatan saja → SC-22 | SC-21 + → Picker berhasil → SC-22, cancel kembali timeline/sheet |
| SC-22B Kamera / DS-10b | Ada; revisi sesuai audit / P1 | Permission tepat waktu, shutter, flash bila ada, retake, konfirmasi foto | SC-22A Kamera / SC-22 tambah foto → Terima → SC-22 dengan draft, batal → asal |
| SC-22 Tambah kenangan / DS-10 | Ada; revisi sesuai audit / P1 | Judul opsional, tanggal, caption/cerita, 0–10 foto, tambah/hapus preview, progress, retry | SC-22A catatan/picker / SC-22B foto → Simpan commit → SC-21, batal → SC-21 dengan dirty guard |
| SC-23 Detail kenangan / DS-09b | Ada; revisi sesuai audit / P1 | Foto utama, galeri, judul, cerita, tanggal, tag opsional, edit → SC-23E, hapus author | SC-21 item / FCM / SC-24 marker foto → Back asal, external → SC-21, delete → asal |
| SC-23E Ubah kenangan / DS-10 (varian perlu) | Ada; revisi sesuai audit / P1 | Reuse editor, version, edit cerita/foto/tanggal | SC-23 Ubah kenangan (author) → Simpan → SC-23 refresh, batal → SC-23 |
| SC-24 Kalender / DS-11 | Ada; revisi sesuai audit / P1 | Bulan, tanggal, agenda hari, marker, + → SC-25, item agenda → SC-25, foto → SC-23 | SC-21 filter Kalender → Timeline/Back → SC-21, tab Kenangan aktif |
| SC-25 Tambah / ubah acara / DS-11b | Ada; revisi sesuai audit / P1 | Judul, catatan, tanggal/waktu → SC-25A, reminder opsional, hapus jika edit | SC-24 + / item agenda → Simpan/batal/hapus → SC-24 tanggal asal, konflik refresh |
| SC-25A Tanggal & waktu (modal) / DS-11c | Ada; revisi sesuai audit / P1 | Hari ini/besok/tanggal bebas dan jam bebas, pilih/batal | SC-25 tap tanggal/jam → Pilih mengisi draft SC-25 tanpa save server |
| SC-26 Bucket List / DS-12 | Ada; revisi sesuai audit / P1 | Progress selesai/total, checklist, + → SC-27, menu item → edit/hapus | SC-15 Bucket List → Back SC-15, tab Kita pemilik |
| SC-27 Tambah / ubah impian (sheet) / — | Perlu desain / P1 | Judul, simpan, cancel, hapus dengan confirm | SC-26 + / menu edit → Kembali SC-26 dan refresh, 409 reload |
| SC-28 Galeri coretan / DS-14 | Ada; revisi sesuai audit / P1 | Filter Semua/Terkirim/Pribadi milik sendiri, item → SC-30, pensil → SC-29 | SC-29 ikon Galeri / deep link fallback → Back ke tab asal (external → Beranda), pensil replace ke canvas tanpa stack ganda |
| SC-29 Kanvas coretan / DS-13 | Ada; revisi sesuai audit / P1 | Sendiri/Kirim, Bersama → SC-31A bila aktif, brush, undo/redo, eraser, clear, galeri → SC-28 | Tombol tengah dari tab mana pun / SC-28 pensil → Simpan pribadi/kirim commit → replace SC-28, batal/back ke tab asal, dirty guard |
| SC-30 Detail coretan / — | Perlu desain / P1 | Gambar, pengirim, waktu, status, hapus milik sendiri, retry jika failed | SC-28 item / FCM / SC-33 widget → Back ke asal, external → SC-28 |
| SC-31A Mulai bersama / DS-15a | Ada; revisi sesuai audit / Stretch | Ajak partner, waiting, join, cancel, timeout | SC-29 Bersama / undangan FCM valid → Keduanya join → SC-31, batal → SC-29 atau asal external |
| SC-31 Kanvas bersama / DS-15 | Ada; revisi sesuai audit / Stretch | Stroke 2D, koneksi, save pribadi/send snapshot, leave | SC-31A kedua member join → Leave → SC-29/asal, konfirmasi unsaved, reconnect terbatas |
| SC-32 Konfigurasi widget / DS-16 (config board) | Ada; revisi sesuai audit / Stretch | Jenis counter/coretan, ukuran launcher, opt-in preview, simpan/batal | SC-10 Pasang / Android widget picker / SC-17 Widget → Dari picker → launcher, dari app → asal, pin native jika didukung |
| SC-33 Widget Android / DS-16 (launcher) | Ada; revisi sesuai audit / Stretch | Counter → SC-10, coretan opt-in → SC-30, private → app lock/SC-00, tempat hanya jika F18 aktif | Launcher setelah add → External Android, resize |
| SC-34 Konten tidak tersedia / — | Perlu desain / P0 | Pesan generik, kembali | 404/403/disabled link atau resource dihapus → Parent sah atau SC-10/06/02 sesuai guard |
| SC-35 Profil sendiri / DS-17 | Ada; revisi sesuai audit / P0 | Avatar, nama, username, email, ubah password, logout, gear SC-17 | SC-15 avatar sendiri / SC-17 Profil / SC-06 Akun → Back asal, logout clear → SC-02 |
| SC-36 Profil pasangan / — | Perlu desain / P0 | Nama, avatar minimal, status terhubung, read-only | SC-15 avatar pasangan / baris Pasangan → Back SC-15 |
| SC-37 Kunci aplikasi (state) / — | Perlu desain / P0 | Android device credential/biometric fallback aman | Launch/resume/deep link saat lock enabled → Berhasil lanjut target terotorisasi, gagal tetap lock |
| SC-38 Lokasi langsung / — | Perlu desain / P1 | Radar jarak relatif, toggle berbagi opt-in latar belakang, interval pembaruan, lokasi pasangan, buka Maps, hentikan berbagi | SC-10 kartu Lokasi / SC-15 Lokasi langsung / SC-17 Pengaturan → Back asal |
| SC-39 Bagikan tempat / — | Perlu desain / P2 flag | Nama tempat, link Maps atau koordinat manual, catatan, simpan | SC-38 + → Commit → SC-38, batal kembali |
| SC-40 Detail tempat / — | Perlu desain / P2 flag | Nama, pengirim, tanggal, simpan favorit, buka Maps, hapus author | SC-38 item / SC-10 kartu / widget bila opt-in → Back asal, external Maps kembali ke app |
| SC-41 Penyimpanan foto / — | Perlu desain / P1 | Ukuran cache lokal, bersihkan cache, kuota ruang bila tersedia | SC-17 Penyimpanan foto → Back SC-17, clear hanya cache lokal |
| SC-42 Unduh data / — | Perlu desain / P2 flag | Reauth, scope ekspor, request, status, download privat | SC-17 Unduh data jika kebijakan siap → Back SC-17 |

### 6.1 Audit 28 artboard: perubahan yang perlu dibuat di Pencil

| File / frame | Revisi yang diperlukan |
|---|---|
| DS-01 Onboarding | Mulai → Daftar, Masuk → Login, privasi → dokumen; indikator dua slide harus punya slide kedua atau hilangkan indikator. |
| DS-02 Login | Google opsional; hilangkan Apple pada MVP Android bila belum diimplementasikan; link lupa kata sandi punya flow. |
| DS-02b Daftar | Sama OAuth; validasi, email verify state, back Login. |
| DS-03 Pairing | Buat/masukkan kode, expiry 15 menit, cancel, confirm partner; jangan wajib tetap di halaman: resume pending melalui bootstrap. |
| S · Pairing Expired | Hapus navbar; bedakan invalid/expired/already paired/offline, kode baru diminta ke pengundang. |
| DS-04 Home | Ringkasan counter, mood, surat, kartu lokasi langsung (opt-in → SC-38), avatar → Kita. Tambah affordance tap kartu surat; widget hidden by flag. Jangan tampil mood sendiri sebagai shared jika belum commit. |
| S · Home Offline | Pertahankan offline banner dan pending generik; konten privat disembunyikan jika tidak terotorisasi. Retry/reconnect, jangan spinner permanen. |
| DS-05 Mood Sheet | Close, pilih 6 mood, note, save/delete, dismiss dirty; sheet bukan page baru. |
| DS-06 Letters | Root tanpa arrow Back di app bar; label Dari/Untuk, pending/sent/failed, satu Tulis CTA; tidak mengirim read receipt. |
| S · Letters Empty | Hapus CTA tulis ganda dan back arrow root; gunakan satu CTA “Tulis surat pertama”. |
| DS-06b Letter Detail | Back, body panjang Gaegu, status; arrow kanan hanya jika fungsi nyata (jika tidak hapus); author delete via overflow. Jangan klaim otomatis disimpan di Kenangan: ubah copy menjadi “Tersimpan di ruang kalian”. |
| DS-09 Memories | Hapus filter Bucket List, sisa Timeline/Kalender; + pilih sumber; card foto/note punya detail. |
| DS-10a Pilih Sumber | Kamera/Galeri/Catatan saja; close, picker cancel, batas 10. |
| DS-10b Kamera | Shutter, retake, konfirmasi “Gunakan foto” → editor; permission denied → galeri/catatan; tidak menyimpan ke server otomatis. |
| DS-10 Add Memory | Tambah judul/tanggal (opsional tags), mode catatan tanpa foto, hapus foto, progress/retry; sembunyikan navbar saat editor. |
| DS-09b Detail Kenangan | Hapus navbar pada detail; menu overflow jangan duplikasi edit/hapus; hanya author dapat edit/delete; foto lain bisa dibuka di viewer. |
| DS-11 Calendar | Hapus Bucket List dari filter; tambah CTA + acara; reminder toggle own, marker jelas; tab Kenangan tetap aktif. |
| DS-11b Add Event | Label “Pribadi” → “Pengulangan” (Sekali saja, opsi lain backlog); judul, note, reminder, tanggal/jam; hide nav. |
| DS-11c Date Time Modal | Tambah jam bebas, highlight tanggal dan waktu terpilih; Pilih hanya isi form, Batal tidak mutate. |
| DS-12 Bucket List | Pindah entry ke Kita; tidak ada filter di Kenangan. Tambah arrow back ke Kita dan editor sheet, toggle/progress, menu edit/hapus. Sembunyikan navbar pada subpage. |
| DS-07 Us | Tambah entry Lokasi langsung (opt-in → SC-38), Bucket List dan gear Pengaturan; avatar sendiri → Profil, partner → detail read-only. Hapus kode pairing setelah active dan toggle notifikasi/preview duplikat. |
| DS-08 Settings | Pemilik preference, lock, hide mood, storage, unpair/delete; tombol export hanya jika flag siap; preview isi ditahan sesuai SRS. Profil sebagai shortcut; hide navbar; tambah dialog konfirmasi. |
| DS-17 Profil | Hanya avatar/nama/username/email/password/logout; gear menuju Settings; hapus toggle lock duplikat, navbar disembunyikan. |
| DS-13 Doodle Canvas | Aksi tengah langsung buka; tambah ikon Galeri, label jelas Simpan pribadi/Kirim, draft guard, hide navbar; Bersama hanya stretch. |
| DS-14 Doodle Gallery | Filter Pribadi hanya own; contoh kartu Raka “Pribadi” harus dihapus/diganti shared; tambah Back dan item detail, retry failed, hide navbar. |
| DS-15a Mulai Bersama | Waiting, undangan, join/decline, cancel, expiry; sesi baru active setelah dua member join. |
| DS-15 Shared Canvas | Reconnect/leave, Simpan untuk sendiri/Kirim eksplisit; jangan auto-save, jelaskan unsaved hilang; hide navbar. |
| DS-16 Home Widget | 2×2/4×2 counter/doodle/private generic; widget tempat flag off; native configuration/pin dan deep link; per-instance consent. |

### 6.2 Screen/state yang perlu desain baru sebelum fitur terkait dirilis

Gunakan registry SC, bukan penomoran ulang DS. P0: bootstrap/lock, privacy policy, verify/forgot/reset, input kode normal dan konfirmasi pairing, letter composer, edit tanggal, profil pasangan, unpair/delete reauth, unavailable. P1: editor bucket, edit memory, viewer foto (modal detail), doodle detail, penyimpanan foto, permission/error/empty/retry. Stretch: widget config nyata dan join/reconnect/timeout; P2: places/editor/detail, ekspor hanya bila disetujui. Semua editor punya dirty/cancel/commit; tiap state harus punya jalur keluar. Tidak perlu menggambar ulang semua artboard.

### 6.3 Content / UI states

Gunakan Bahasa Indonesia sesuai mockup. Satu CTA utama per empty state; error spesifik dengan retry; status pending tidak disebut terkirim; konten privat tidak tampil dalam offline/locked tanpa verifikasi. Contoh data 248 hari, Raka, tanggal, foto, kode pairing pada screenshot hanyalah placeholder. Copy notifikasi generik; unpair jelaskan bahwa akses kedua akun dicabut. Informasi izin kamera, widget, app lock dan penghapusan harus jelas dan tidak menghakimi.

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
- Notifikasi generik secara default; preview widget bersifat opt-in; isi surat/foto tidak dikirim via FCM pada baseline.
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

Organisasikan file Pencil yang ada dengan halaman `01 Foundations`, `02 Components`, `03 MVP Screens`, `04 V1 Screens`, `05 States`, `06 Prototype`, dan `07 Handoff`. Handoff mencakup token, ukuran, aset SVG/WebP, copy, aturan responsive, dan acceptance criteria. 28 mockup high-fidelity tersedia sebagai export; perubahan di atas belum diterapkan pada file Pencil dan belum diuji.

## 12. Design release checklist

- [ ] Semua frame Pencil dipetakan ke SC ID, CTA, source, target, back dan success; tidak ada screen orphan.
- [ ] Gaegu/Gochi Hand dibundel lokal; widget, kode, error dan teks kecil diuji dengan fallback bila perlu.
- [ ] Widget tidak aktif sebelum disetujui; F18 lokasi langsung mati secara default, menampilkan notifikasi latar belakang persisten, dan menyediakan tombol Hentikan.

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
| Palet warm, Gaegu + Gochi Hand | Mengikuti Foundations yang dikirim; uji kontras dan keterbacaan nyata |
| Rive/ExodusUI dan 3D | Ditunda; telah diselaraskan pada draft PRD/SRS v0.3 |
| Tema gelap | Backlog, bukan syarat MVP |
| Bahasa | Indonesia usulan awal; English opsional kemudian |
| Ilustrasi berlebihan | Batasi ornamen, prioritaskan fungsi dan ruang kosong |
| Asset licensing | Belum diverifikasi; gunakan aset berlisensi sesuai kebutuhan atau buat sendiri |
| Platform dan performa | Android-only; perlu uji device nyata dan versi dependency |
| Privasi setelah unpair | Ikuti business rules SRS; kebijakan retensi final masih terbuka |

Dokumen ini merupakan spesifikasi desain draft, bukan bukti bahwa UI, aksesibilitas, performa atau keamanan telah lulus uji. PRD/SRS v0.3 telah menyelaraskan penundaan ExodusUI/Rive dan 3D. Seluruh 28 export visual telah dipetakan; prototype link interaktif belum dapat diperiksa. Tidak ada verifikasi live atas versi package atau lisensi karena web search tidak tersedia.
