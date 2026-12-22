# Duodle

Flutter memakai Supabase untuk akun dan pairing, Firebase untuk notifikasi, serta Kompak dan KripPGC untuk Kenangan lokal.

## Menjalankan Android

Letakkan repo `duodle`, `kompak-engine`, dan `krippgc` berdampingan. Siapkan Flutter, Android SDK dan NDK, Rust stable, serta cargo-ndk sesuai [panduan engine](docs/media-engines.md).

Salin `.env.example.json` menjadi `.env.json` dan isi `SUPABASE_URL` serta `SUPABASE_PUBLISHABLE_KEY` dari proyek Supabase. Gunakan **publishable key** atau anon key. Jangan masukkan service role, kata sandi database atau private key ke aplikasi. Nilai Dart define bisa dibaca dari hasil build. File lokal diabaikan Git.

`android/app/google-services.json` mengonfigurasi Firebase untuk `com.subbar.duodle`. Supabase tetap memerlukan konfigurasinya sendiri. Tanpa konfigurasi, aplikasi menampilkan petunjuk penyiapan.

```sh
flutter pub get
dart run tool/build_engines.dart android
flutter run --dart-define-from-file=.env.json
```

Setelah masuk dan pairing, buka **Kenangan → Tambah kenangan**. Pilih foto atau tulis catatan, simpan, lalu buka kembali dari timeline. Kenangan hanya dapat dibuka di perangkat ini dengan akun dan ruang yang sama. Data aplikasi atau kunci yang hilang belum bisa dipulihkan dari server. Mood, surat, agenda, daftar rencana dan coretan masih lokal selama sesi, tanpa pengiriman lintas perangkat.

## Tes komputer

```sh
flutter pub get
dart run tool/build_engines.dart
flutter analyze
flutter test
flutter test integration
```

Tes memakai fixture di folder test dan tidak memerlukan kredensial Supabase. Tes integrasi menjalankan Rust asli dengan penyimpanan kunci simulasi.
