# Flutter memanggil dua library Rust

Duodle mengatur urutan kerja melalui [MediaEngines](../lib/core/media/media_engines.dart). Flutter Rust Bridge 2.12.0 menyediakan fungsi Dart asinkron untuk setiap library. FFI memanggil Rust di perangkat tanpa HTTP atau server.

## Alur Kenangan di aplikasi utama

1. Jalankan aplikasi mengikuti [README](../README.md). Supabase menentukan akun dan ruang. Saat ruang dibuka, LocalJournal membaca berkas di direktori privat akun dan ruang itu.
2. Saat menyimpan, Kompak memproses setiap foto secara berurutan. Aplikasi memakai selectedPath, yang bisa merujuk ke foto asli jika konversi tidak menghemat ukuran. Batas input 5 MiB per foto dan 10 foto per kenangan.
3. MemoryVault menulis satu baris JSON berisi metadata dan panjang foto, diikuti byte foto. KripPGC mengenkripsi seluruh isi untuk identitas lokal. Catatan tanpa foto melewati tahap Kompak.
4. Satu file .memory berisi panjang envelope 4 byte big-endian, KPGE dan KPGF. Aplikasi mengganti file lama setelah penulisan selesai. File kerja dan thumbnail sementara dibersihkan di blok finally. Penghentian paksa dapat menyisakan file sementara di cache.
5. Saat membaca, KripPGC memeriksa autentikasi. Aplikasi mencocokkan ID, pemilik dan ruang. File gagal dibuka dilewati dengan peringatan. Foto yang berhasil dibaca berada di RAM selama sesi. Album besar bisa memperlambat masuk dan meningkatkan penggunaan RAM.

Identitas terenkripsi dan sandi acak 32 byte disimpan bersama melalui flutter_secure_storage per akun dan ruang. Perlindungan bergantung pada keamanan perangkat. Logout melepaskan jurnal dari sesi dan mempertahankan berkas lokal. Belum ada unggahan, pemulihan kunci, atau pertukaran kunci pasangan. Jangan mengandalkan penyimpanan ini sebagai satu-satunya salinan.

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

## Siapkan tiga repo

```text
workspace/
  duodle/
  kompak-engine/bindings/flutter/
  krippgc/bindings/flutter/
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
