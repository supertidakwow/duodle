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
| 9 | b2_account_deletion | Pemeriksaan upload sebelum menghapus akun dan versi media di B2 |
| 10 | live_locations | Lokasi langsung (opt-in real-time) per anggota aktif tanpa riwayat, RLS ketat, dan purge otomatis saat ruang berakhir |

**Migrasi 5 dan 6 memerlukan media kosong.** Jika sudah ada file atau reservasi, siapkan migrasi data terpisah. Jangan mengosongkan tabel untuk melewati pemeriksaan. Lihat [konfigurasi B2](../docs/media-engines.md#konfigurasi-server) untuk batasan dan deployment.

## Edge Functions media

Setelah migrasi 9 dan konfigurasi secrets B2, deploy dari root Duodle ke proyek Supabase yang dituju.

```sh
supabase functions deploy b2-upload
supabase functions deploy b2-download
supabase functions deploy delete-media
supabase functions deploy delete-account
```

Semua endpoint memakai `Authorization: Bearer <access_token>` dari sesi pengguna. Setiap fungsi memvalidasi token melalui Supabase Auth. Kirim UUID media dari reservasi. Nama objek dan ID versi B2 ditentukan server.

| Permintaan | Input | Hasil |
| --- | --- | --- |
| `POST /functions/v1/b2-upload?media_id=<uuid>` | Byte KPGF dan Content-Length | Bukti upload disimpan. Selesaikan dengan RPC `finalize_media`. |
| `GET /functions/v1/b2-download?media_id=<uuid>` | Tanpa body | Byte KPGF untuk pemilik atau penerima yang masih berhak. Ambil envelope sendiri dari `media_key_envelopes` dan dekripsi di perangkat. |
| `POST /functions/v1/delete-media` | `{"media_id":"<uuid>"}` | Hanya pemilik. Hapus versi di B2 lalu konfirmasi penghapusan metadata. |
| `POST /functions/v1/delete-account` | `{"confirm":"DELETE_MY_ACCOUNT"}` | Sesi berusia maksimal 10 menit. Setiap panggilan memproses hingga 20 media milik akun. Ulangi jika menerima HTTP 202. |

Jika upload belum punya bukti versi, HTTP 409 `UPLOAD_RECONCILIATION_REQUIRED` menghentikan penghapusan sebelum pairing berubah. Coba lagi setelah upload dikonfirmasi. Jika antrean lokal hilang, perlu pemeriksaan manual terhadap objek B2 dan reservasinya.

Setelah penghapusan akun dimulai, pairing berakhir dan akses akun dibatasi. Jika B2 gagal, ulangi permintaan yang sama. Akun Auth dihapus setelah pemeriksaan akhir berhasil. Menghapus media di server tidak menghapus salinan yang sudah ada di HP.

## Uji lokal

Dari root Duodle, dengan Node.js dan repo KripPGC di `packages/krippqc`, jalankan perintah berikut di Bash.

```sh
deno test --allow-env supabase/functions/b2-upload/gateway_test.ts supabase/tests/b2_test.ts
work=$(mktemp -d)
npm install --prefix "$work" @electric-sql/pglite@0.6.4
cp supabase/tests/migrations.mjs "$work/"
node "$work/migrations.mjs"
node "$work/migrations.mjs" --legacy
```

Tes memakai PostgreSQL lokal di memori dengan tabel Auth dan Storage simulasi. Mode kedua menyediakan kedua bucket lama dalam kondisi kosong. Tes memeriksa hak akses, reservasi, retry, finalisasi, pencabutan izin dan konfirmasi penghapusan. Tidak ada koneksi ke layanan produksi.
