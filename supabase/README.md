# Migrasi Duodle

Jalankan seluruh file di `migrations/` berdasarkan timestamp. Hentikan penulisan media selama transisi. Untuk proyek yang sudah berjalan, periksa `supabase migration list` dan `supabase db push --dry-run` sebelum menerapkan perubahan. Jangan menjalankan ulang migrasi yang sudah tercatat. Jika `room_keys` sudah diterapkan lebih dulu, periksa migrasi sebelumnya yang belum tercatat secara terpisah.

| Urutan | Migrasi | Peran |
| --- | --- | --- |
| 1 | initial_schema | Akun, ruang, anggota dan tabel aplikasi |
| 2 | pairing_functions | Undangan dan pairing |
| 3 | media_functions | RPC media awal dan validasi bucket lama jika ada |
| 4 | delete_functions | Status penghapusan dan pembatasan akses |
| 5 | e2ee_revision | Envelope, izin penerima dan nama objek |
| 6 | b2_gateway | Bukti upload, akses versi B2 dan blokir Storage lama |
| 7 | room_keys | Kunci publik per ruang dan cadangan identitas |
| 8 | upload_queue | Reservasi dan finalisasi setelah tabel kunci tersedia, retry dan perlindungan penghapusan |

**Migrasi 5 dan 6 memerlukan media kosong.** Jika sudah ada file atau reservasi, siapkan migrasi data terpisah. Jangan mengosongkan tabel untuk melewati pemeriksaan. Lihat [konfigurasi B2](../docs/media-engines.md#konfigurasi-server) untuk batasan dan deployment.

## Uji lokal

Dari root Duodle, dengan Node.js dan repo KripPGC di `packages/krippqc`, jalankan perintah berikut di Bash.

```sh
work=$(mktemp -d)
npm install --prefix "$work" @electric-sql/pglite@0.6.4
cp supabase/tests/migrations.mjs "$work/"
node "$work/migrations.mjs"
node "$work/migrations.mjs" --legacy
```

Tes memakai PostgreSQL lokal di memori dengan tabel Auth dan Storage simulasi. Mode kedua menyediakan kedua bucket lama dalam kondisi kosong. Tes memeriksa hak akses, reservasi, retry, finalisasi, pencabutan izin dan konfirmasi penghapusan. Tidak ada koneksi ke layanan produksi.
