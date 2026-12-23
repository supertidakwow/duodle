# Flutter memanggil dua library Rust

Duodle mengatur urutan kerja melalui [MediaEngines](../lib/core/media/media_engines.dart). Flutter Rust Bridge 2.12.0 menyediakan fungsi Dart asinkron untuk setiap library. FFI memanggil Rust di perangkat tanpa HTTP atau server.

## Alur Kenangan di aplikasi utama

1. Jalankan aplikasi mengikuti [README](../README.md). Supabase menentukan akun dan ruang. Saat ruang dibuka, LocalJournal membaca berkas di direktori privat akun dan ruang itu.
2. Saat menyimpan, Kompak memproses setiap foto secara berurutan. Aplikasi memakai selectedPath, yang bisa merujuk ke foto asli jika konversi tidak menghemat ukuran. Batas input 5 MiB per foto dan 10 foto per kenangan.
3. MemoryVault menulis satu baris JSON berisi metadata dan panjang foto, diikuti byte foto. KripPGC mengenkripsi seluruh isi untuk identitas lokal. Catatan tanpa foto melewati tahap Kompak.
4. Satu file .memory berisi panjang envelope 4 byte big-endian, KPGE dan KPGF. Aplikasi mengganti file lama setelah penulisan selesai. File kerja dan thumbnail sementara dibersihkan di blok finally. Penghentian paksa dapat menyisakan file sementara di cache.
5. Saat membaca, KripPGC memeriksa autentikasi. Aplikasi mencocokkan ID, pemilik dan ruang. File gagal dibuka dilewati dengan peringatan. Foto yang berhasil dibaca berada di RAM selama sesi. Album besar bisa memperlambat masuk dan meningkatkan penggunaan RAM.

Identitas terenkripsi dan sandi acak 32 byte disimpan bersama melalui flutter_secure_storage per akun dan ruang. Perlindungan bergantung pada keamanan perangkat. Logout melepaskan jurnal dari sesi dan mempertahankan berkas lokal. Galeri asli tetap utuh. Menghapus kenangan menghapus berkas lokal Duodle. Jangan mengandalkan penyimpanan ini sebagai satu-satunya salinan.

## Kunci dan pemulihan

- Setelah pairing, kedua pengguna membuka **Kita → Pengaturan → Kunci dan pemulihan** dan memilih **Bagikan kunci publik**. Kunci KPGP berlaku untuk satu akun di satu ruang. Hanya anggota aktif yang bisa membacanya.
- Cocokkan seluruh sidik kunci di HP masing-masing secara langsung atau lewat panggilan tepercaya. Setelah pengguna mengonfirmasi, Duodle menyimpan sidik kunci pasangan di perangkat. Gunakan RoomKeys.verifiedRecipient sebelum berbagi. Jika kunci berubah, verifikasi ulang. Langkah ini belum mengirim foto.
- Pilih **Cadangkan identitas** di HP asal. Simpan kode rahasia di pengelola kata sandi terpisah. Setelah konfirmasi, aplikasi mengunggah KPGR terenkripsi untuk pemilik akun. Tunggu sampai layar mengonfirmasi cadangan tersedia. Kode KPGK tidak dikirim. Versi ini mendukung satu cadangan per akun dan ruang tanpa penggantian atau rotasi.
- Di HP baru, masuk ke akun dan ruang aktif yang sama. Masukkan kode di **Kunci dan pemulihan**. Aplikasi memeriksa kunci publik hasil pemulihan sebelum menyimpan identitas lokal. Kunci lokal yang sudah ada tidak ditimpa. Verifikasi kembali pasangan di perangkat baru.
- Jika ruang berakhir, akses server ke kedua tabel ditutup. Jika kode hilang dan HP lama tidak tersedia, login saja tidak bisa membuka arsip. Cadangan identitas tidak memindahkan berkas .memory. Belum ada fitur transfer foto antar-HP.

## Alur demo dan API berbagi

Demo terpisah memakai sealPhoto untuk mengenkripsi foto dan thumbnail secara mandiri. Aplikasi utama memakai format .memory di atas.

```mermaid
sequenceDiagram
    participant UI as Flutter
    participant M as MediaEngines
    participant K as Kompak
    participant R as KripPGC
    UI->>M: sealPhoto(file, penerima)
    M->>K: compressPhoto(path)
    K-->>M: selectedPath dan thumbnail
    M->>R: encrypt(selectedPath, kunci publik)
    R-->>M: KPGF foto dan daftar KPGE
    M->>R: encrypt(thumbnail, kunci publik)
    R-->>M: KPGF thumbnail dan daftar KPGE
    M-->>UI: SealedPhoto
    UI->>M: open(payload, envelope, identitas, kata sandi)
    M->>R: decrypt
    R-->>UI: File lokal setelah autentikasi
```

## Hubungkan binding Dart

Flutter membaca `packages/kompak/bindings/flutter` dan `packages/krippqc/bindings/flutter` langsung lewat dependensi `path`. Kedua folder harus memuat `pubspec.yaml`, termasuk saat file native sudah tersedia. Nama paket Dart tetap `kompak_flutter` dan `krippgc_flutter`.

Untuk instalasi baru, jalankan `git clone --recurse-submodules https://github.com/supertidakwow/duodle.git`. Akun Git perlu akses ke ketiga repo.

Jika Duodle sudah ada, jalankan dari folder Duodle setelah setiap pull yang mengubah versi engine.

```sh
git submodule update --init --recursive
git submodule status
```

GitHub menampilkan setiap submodule sebagai tautan ke commit engine yang dipakai Duodle. Saat memperbarui engine, push commit ke repo engine terlebih dahulu, lalu commit perubahan referensi submodule di Duodle.

Dari folder Duodle, jalankan `flutter pub get` lalu `flutter run -t lib/engine_demo.dart` jika `android/app/src/main/jniLibs/<ABI>/` sudah berisi `libkompak_flutter.so` dan `libkrippgc_flutter.so`. Jika API Rust berubah, regenerasi binding di repo engine dan bangun ulang library native dari revisi yang sama.

## Siapkan tiga repo untuk build Rust dan tes desktop

```text
duodle/
  packages/kompak/bindings/flutter/
  packages/krippqc/bindings/flutter/
```

Jalankan perintah dari folder duodle. Gunakan Rust stable, Dart 3.14 atau lebih baru melalui Flutter, dan compiler C untuk libwebp. Windows memerlukan Visual Studio Build Tools C++. Folder krippgc di dalam duodle jika ada tidak dipakai.

## Uji di komputer

```sh
flutter pub get
dart run tool/build_engines.dart
flutter test integration
```

Perintah kedua membangun dua library native untuk komputer. Tes memuat library tersebut dan membaca JPEG uji bawaan Kompak. Alice dan Bob memakai identitas sementara. Tes juga memastikan envelope yang salah, file rusak dan penerima ganda ditolak. Tidak ada HP atau akun yang diperlukan.

## Coba dari galeri Android

Siapkan Android SDK, NDK dan variabel ANDROID_NDK_HOME yang menunjuk folder versi NDK. Jalankan sekali untuk memasang alat.

```sh
cargo install cargo-ndk --locked
rustup target add aarch64-linux-android x86_64-linux-android
```

Setelah kedua repo Rust tersedia, jalankan dari duodle.

```sh
flutter pub get
dart run tool/build_engines.dart android
flutter run -t lib/engine_demo.dart
```

Skrip memakai `cargo ndk --platform 24` untuk API Android 24. Jika muncul `unknown package: 24`, ganti `-p` di skrip lokal dengan `--platform`. Opsi `-p` memilih paket Cargo.

Build Android menaruh libkompak_flutter.so dan libkrippgc_flutter.so di android/app/src/main/jniLibs untuk arm64-v8a dan x86_64. Jalankan ulang build jika kode Rust berubah, lalu hentikan dan jalankan kembali aplikasi. Hot reload tidak memuat ulang library native.

Tekan **Pilih foto dari galeri**. Demo membuat identitas sementara Bob, memproses foto dan thumbnail, membuka keduanya, lalu menampilkan thumbnail hasil dekripsi. File hasil demo dihapus saat pemrosesan selesai. Sumber milik pengguna tetap ada. Demo tidak mengunggah data.

## Contoh API untuk dua penerima terverifikasi

```dart
final engines = await MediaEngines.load();
final result = await engines.sealPhoto(
  source: sourceFile,
  privateRoot: privateDirectory,
  verifiedRecipients: [alice.publicKey, bob.publicKey],
);
await engines.open(
  payload: result.photo.payload,
  envelope: result.photo.envelopes[1],
  encryptedIdentity: bob.encryptedIdentity,
  password: bobPassword,
  destination: newLocalFile,
);
```

- Gunakan folder privat dan file sumber yang stabil. Panggil createIdentity hanya saat membuat identitas. Simpan identitas terenkripsi agar bisa membuka file lagi. Verifikasi fingerprint sebelum memberi akses.
- Urutan envelope mengikuti urutan penerima. Pada contoh, indeks 1 milik Bob. Pakai envelope thumbnail untuk membuka thumbnail. Simpan kedua daftar envelope sebelum menghapus direktori hasil. Tanpa envelope, payload tidak bisa dibuka.
- Ukuran, format dan waktu foto dalam hasil Dart masih berupa metadata lokal. Lindungi metadata sebelum sinkronisasi. Jangan mengirim password, identitas pribadi atau file sumber ke backend.

## Saat koneksi terputus

Duodle memakai connectivity_plus untuk memantau jaringan perangkat. Saat jaringan tersedia, aplikasi memeriksa endpoint /auth/v1/health proyek Supabase dengan batas waktu lima detik. Pemeriksaan tidak membawa foto, identitas kriptografi, atau token sesi. Status ini menunjukkan koneksi perangkat ke layanan Duodle. Aplikasi tidak memublikasikan kehadiran pengguna kepada pasangan.

Pemeriksaan berjalan saat jaringan berubah, saat aplikasi kembali aktif, dan setiap 60 detik saat online atau 15 detik saat koneksi bermasalah. Perubahan koneksi tampil selama tiga detik di bagian atas layar tanpa menggeser konten.

Dalam sesi aktif dengan identitas lokal, membuka dan menyimpan kenangan tidak memerlukan koneksi. Masuk kembali, memuat keanggotaan ruang saat aplikasi dimulai, pemeriksaan kunci pertama, pairing, pencadangan dan pemulihan identitas memerlukan akses server. Saat koneksi pulih, Duodle memeriksa antrean akun dan ruang aktif.

## Antrean Backblaze B2

### Cara mencoba

1. Saat online, lakukan pairing dan bagikan kunci publik di kedua HP. Cocokkan sidik kunci pasangan lewat kanal tepercaya. Identitas di HP pengirim harus sudah tersedia sebelum pengujian offline.
2. Putuskan internet di tengah sesi, buka **Tambah Kenangan**, pilih foto, centang **Unggah untuk pasangan**, lalu simpan. Foto dan catatan masuk dalam satu payload terenkripsi. Jika tidak dicentang, versi ini hanya disimpan di HP.
3. Sambungkan internet. Jika aplikasi sempat ditutup, buka kembali dengan akun dan ruang yang sama. Pekerja antrean berjalan di proses aplikasi. Tidak ada layanan Android yang terus bekerja setelah proses dihentikan.
4. Setelah server mengonfirmasi status `ready`, strip atas menampilkan **Unggahan selesai** dan penanda antrean dihapus. File lokal tetap ada. Cek baris `media_objects`, dua envelope dan satu versi objek di B2. Pembacaan otomatis di HP pasangan belum tersedia.

Penanda kosong `<id>.<hash-envelope>.upload` berada di folder privat akun dan ruang. Penanda dibuat sebelum penggantian atomik file .memory. Hanya versi dengan hash sesuai yang diproses. Menghapus atau menyimpan ulang kenangan membatalkan versi lama yang masih menunggu. Centang ulang saat menyimpan perubahan untuk mengirim versi baru. Versi yang sudah dikirim atau sedang diproses server dapat tetap ada di B2. Tombol hapus di Flutter masih bekerja lokal. Endpoint penghapusan B2 tersedia di server setelah deployment. Reservasi yang terputus sebelum finalisasi dapat tetap memakai kuota.

Antrean memproses satu file sekali jalan dan memeriksa kembali sesi, versi dan kunci pasangan. Saat jaringan pulih, antrean mencoba lagi. Jika layanan masih gagal, jeda bertahap 5, 15, 30, 60, 120 lalu 300 detik. KripPGC memverifikasi KPGF dan membuat KPGE untuk pasangan. Supabase menyimpan dua envelope, ukuran dan hash. Hanya KPGF yang dikirim ke bucket privat. ID reservasi tetap untuk versi yang sama. Jika konfirmasi B2 hilang, gateway menunggu masa klaim lima menit lalu mencari objek berdasarkan nama dan memeriksa ukuran, SHA-1 B2 dan metadata SHA-256 sebelum mengulang unggahan.

### Konfigurasi server

- Terapkan migrasi dalam urutan waktu. Proyek B2 baru tidak perlu membuat bucket Supabase Storage. Jika salah satu bucket lama masih ada, migrasi media memeriksa kedua bucket privat `duodle-personal` dan `duodle-shared` dengan batas 2 MiB dan MIME `application/octet-stream`. Migrasi B2 memblokir akses langsung ke Supabase Storage untuk bucket Duodle.
- Migrasi `20261215090000_e2ee_revision.sql` dan `20261217220000_b2_gateway.sql` hanya berlaku pada basis media kosong. Jika sudah ada media, hentikan migrasi dan siapkan pemindahan objek terenkripsi beserta ID versi. Jangan menghapus data untuk melewati pemeriksaan ini. Jika `room_keys` sudah diterapkan, tinjau urutan migrasi yang tertinggal sebelum deployment. Finalisasi B2 di repo ini memakai identitas per ruang dari `20261222000000_room_keys.sql`. Terapkan juga `20261223000000_upload_queue.sql` dan `20261224000000_b2_account_deletion.sql` sebelum mengaktifkan klien.
- Buat bucket B2 privat. Simpan **B2_BUCKET_ID**, **B2_KEY_ID**, dan **B2_APPLICATION_KEY** di Edge Function Secrets Supabase. Gunakan application key khusus bucket dengan izin `writeFiles`, `listFiles`, `readFiles` dan `deleteFiles`. Jangan meletakkan rahasia di Flutter. Fungsi memakai SUPABASE_URL, SUPABASE_ANON_KEY dan SUPABASE_SERVICE_ROLE_KEY dari lingkungan server.
- Deploy [empat Edge Functions media](../supabase/README.md#edge-functions-media) ke proyek yang dituju. Gateway memvalidasi sesi lewat Auth, meminta klaim layanan, meneruskan ciphertext ke B2, dan menyimpan bukti unggahan. Batas SQL 50.000.000 byte per kenangan. Periksa juga batas body dan waktu eksekusi gateway di deployment.
- Penghapusan akun memerlukan sesi baru. Jika upload sudah dimulai dan ID versi B2 belum tercatat, selesaikan retry upload sebelum menghapus akun.

### Pengujian lokal

```sh
flutter test test/upload_queue_test.dart integration/upload_test.dart
deno test --allow-env supabase/functions/b2-upload/gateway_test.ts supabase/tests/b2_test.ts
```

Pengujian gateway memakai respons simulasi tanpa menghubungi B2.
