# Duodle

Flutter memakai Supabase untuk akun dan pairing, Firebase untuk notifikasi, Kompak dan KripPGC untuk Kenangan, serta Backblaze B2 untuk unggahan terenkripsi.

## Menjalankan Android

Folder `packages/` berisi Git submodule [Kompak](https://github.com/supertidakwow/kompak-engine) dan [KripPGC](https://github.com/supertidakwow/krippgc). Flutter memakai `bindings/flutter` langsung dari masing-masing repo engine. Jika kedua file `.so` sudah tersedia di `android/app/src/main/jniLibs/<ABI>/`, lewati langkah `dart run tool/build_engines.dart android`.

Untuk mengompilasi ulang Rust, siapkan Flutter, Android SDK dan NDK, Rust stable, serta cargo-ndk sesuai [panduan engine](docs/media-engines.md).

Salin `.env.example.json` menjadi `.env.json` dan isi `SUPABASE_URL` serta `SUPABASE_PUBLISHABLE_KEY` dari proyek Supabase. Gunakan **publishable key** atau anon key. Jangan masukkan service role, kata sandi database atau private key ke aplikasi. Nilai Dart define bisa dibaca dari hasil build. File lokal diabaikan Git.

`android/app/google-services.json` mengonfigurasi Firebase untuk `com.subbar.duodle`. Supabase tetap memerlukan konfigurasinya sendiri. Tanpa konfigurasi, aplikasi menampilkan petunjuk penyiapan.

```sh
git submodule update --init --recursive
flutter pub get
dart run tool/build_engines.dart android
flutter run --dart-define-from-file=.env.json
```

Terapkan [seluruh migrasi Supabase](supabase/README.md) sesuai urutan sampai `live_locations` sebelum mengaktifkan aplikasi. Pembuatan identitas pertama memerlukan koneksi untuk memeriksa apakah akun sudah memiliki kunci di ruang itu. Identitas lokal yang sudah ada tetap dapat dipakai tanpa mengambil kunci dari server.

Setelah masuk dan pairing, buka **Kenangan → Tambah kenangan**. Pilih foto atau tulis catatan, simpan, lalu buka kembali dari timeline. Buka **Kita → Pengaturan → Kunci dan pemulihan** untuk memverifikasi pasangan dan mencadangkan identitas. Kode pemulihan hanya mengembalikan kunci. Centang **Unggah untuk pasangan** untuk mengantrekan versi ini. Unduhan ke HP pasangan belum tersedia. Lihat [konfigurasi B2 dan antrean](docs/media-engines.md#antrean-backblaze-b2). **Lokasi langsung (real-time, opt-in)** tersedia di **Beranda**, **Kita → Lokasi langsung**, dan **Pengaturan & privasi**: mati secara default, memakai Android Foreground Service (`foregroundServiceType="location"`) dengan notifikasi persisten dan tombol **Hentikan** saat berjalan di latar belakang, hanya menyimpan koordinat terbaru di `live_locations` (tanpa riwayat), serta otomatis berhenti dan menghapus lokasi saat dimatikan, logout, atau unpair. Mood, surat, agenda, daftar rencana dan coretan masih lokal selama sesi, tanpa pengiriman lintas perangkat.

## Tes komputer

```sh
flutter pub get
dart run tool/build_engines.dart
flutter analyze
flutter test
flutter test integration
```

Tes memakai fixture di folder test dan tidak memerlukan kredensial Supabase. Tes integrasi menjalankan Rust asli dengan penyimpanan kunci simulasi.
