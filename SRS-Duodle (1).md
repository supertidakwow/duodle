# Duodle | Software Requirements Specification

**Versi:** 0.3 · Draft baseline  
**Platform:** Flutter Android  
**Dokumen terkait:** [PRD-Duodle.md](PRD-Duodle.md)  
**Konvensi:** “Harus” adalah requirement normatif; “usulan” adalah baseline yang perlu dikonfirmasi. F01–F18 merujuk PRD. Semua spesifikasi merupakan rancangan, bukan sistem yang sudah diimplementasikan.

## 1. Tujuan, aktor dan batas sistem

Sistem menyediakan ruang privat beranggotakan tepat dua akun aktif dengan interaksi asinkron, penyimpanan media, dan opsi kolaborasi realtime. Satu akun hanya dapat berada pada satu pasangan pending/aktif pada suatu waktu. Pengguna tidak boleh mengakses ruang lain. Data yang dikelola server tidak E2EE pada v1.0.

| Aktor | Hak dan batas |
|---|---|
| Guest | Registrasi, login, reset password; tidak mengakses data privat |
| User unpaired | Profil sendiri, membuat/menerima undangan, pengaturan akun |
| Member | Akses ruang aktif miliknya, operasi sesuai ownership dan kebijakan fitur |
| Worker | Validasi token dan membership, operasi bisnis/R2, dispatch push |
| Service job | Retry notifikasi, pembersihan upload dan penghapusan sesuai scope terbatas |
| Operator | Operasi administratif dan pemulihan terbatas; bukan role dalam Flutter |

## 2. Arsitektur

```mermaid
flowchart TD
  A[Flutter Android] -->|HTTPS / JWT| W[Cloudflare Worker / Hono]
  A -->|Login / refresh| S[Supabase Auth]
  A -->|RLS-protected change feed| RT[Supabase Realtime]
  A --- L[Drift / SQLite cache]
  W -->|User JWT + publishable key| P[Supabase PostgreSQL / RLS]
  W -->|R2 binding| R[Private Cloudflare R2]
  P --> RT
  W --> Q[Outbox dispatcher / optional Queue]
  Q --> F[FCM HTTP v1]
  F --> A
  W -. Optional WebSocket .-> D[Durable Object per active couple]
  D -. Persist completed strokes .-> P
  D -. Snapshot via worker .-> R
```

### 2.1 Keputusan arsitektur

| Layer | Teknologi dan tanggung jawab |
|---|---|
| Mobile | Flutter, Dart, Material 3/custom widgets, Doodle Icons, Gaegu + Gochi Hand, Riverpod, GoRouter |
| Native | Kotlin, Android Photo Picker, home_widget/Glance atau AppWidgetProvider |
| Local | Drift/SQLite untuk cache metadata dan outbox lokal; secure storage untuk session |
| API | Cloudflare Workers + Hono/TypeScript; HTTP JSON dan streaming media |
| Auth | Supabase Auth; email/password baseline, Google OAuth opsional setelah diuji; Apple disembunyikan pada MVP Android |
| Database | Supabase PostgreSQL, SQL migrations, RLS, RPC transaksi |
| Realtime | Supabase Realtime untuk perubahan data yang terotorisasi; Durable Objects opsional untuk kanvas |
| Storage | Private R2 melalui Worker binding, tidak menggunakan RustFS di baseline tanpa VPS |
| Push | FCM HTTP v1; outbox DB dan dispatcher idempoten, Queue opsional |
| Scheduler | Cloudflare Cron Triggers untuk retry/cleanup/pengingat |
| Delivery | GitHub Actions, environment dev/staging/prod, Wrangler |

Worker menjadi jalur mutation dan media utama. Flutter mengakses Supabase Auth serta subscription Realtime secara langsung. Query database melalui Worker diteruskan memakai JWT pengguna supaya RLS tetap berlaku. Karena public Supabase API bisa diakses di luar Worker, invariant bisnis harus dipaksakan juga oleh RLS/SQL constraints/RPC; Worker bukan satu-satunya security boundary. Operasi privileged tidak boleh menggunakan secret role secara menyeluruh; gunakan hanya server-side dengan cek otorisasi eksplisit.

## 3. Functional requirements

### 3.1 Akun dan pairing (F01, F02, F07)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-01 | Sistem harus mendukung registrasi email, verifikasi jika diaktifkan, login, refresh session, reset password dan logout. | Login valid berhasil; kredensial salah tidak membocorkan keberadaan akun; logout membersihkan session dan cache akun |
| FR-02 | User harus dapat membuat undangan berumur pendek, sekali pakai, menyimpan digest kode alih-alih plaintext bila menggunakan lookup yang sesuai, dan dapat membatalkannya. | Usulan kode acak 6 karakter alfabet nonambigu (A–Z/2–9, tanpa karakter mirip), TTL 15 menit; expired/revoked/reused ditolak, rate limit berlaku |
| FR-03 | Penerima harus melihat identitas minimal pengundang dan menyetujui pairing. | Self-pairing dan pengguna yang sudah terhubung ditolak |
| FR-04 | Pairing harus atomik dan menghasilkan tepat dua member; satu user hanya boleh memiliki satu membership aktif/pending. | Request bersamaan tidak menghasilkan member ketiga atau dua ruang aktif untuk akun yang sama |
| FR-05 | User harus dapat unpair secara sepihak setelah konfirmasi dan server mencabut akses kedua member. | Query, download media, mutation dan realtime baru ditolak; koneksi lama ditutup/dibatasi sesuai NFR-04 |
| FR-06 | User harus dapat meminta penghapusan akun/data dengan reautentikasi dan konfirmasi dampak. | Request idempoten, akses dicabut, job penghapusan terjadwal dan status dapat dipantau; token perangkat dicabut |

### 3.2 Dashboard dan interaksi harian (F03–F06)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-07 | Dashboard harus menampilkan profil pasangan, tanggal mulai, counter, mood dan aktivitas yang berhak dibaca. | Counter dihitung berdasarkan tanggal kalender di timezone hubungan yang sama; hari mulai = hari 0 |
| FR-08 | User harus dapat memilih, memperbarui, dan menghapus mood harian miliknya dengan catatan opsional. | Satu mood per user per tanggal lokal hubungan; hanya author dapat mutate |
| FR-09 | User harus dapat membuat surat teks, membaca surat pasangan dan menghapus surat yang ia kirim. | Sender berasal dari JWT; limit awal 5.000 karakter; user lain tidak dapat mengirim atas nama author |
| FR-10 | Sistem harus menampilkan status pending, sent (persisted), failed; tidak mengklaim read/delivered berdasarkan FCM. | Retry memakai client operation UUID; timeout yang sebenarnya berhasil tidak menggandakan data |
| FR-11 | Sistem harus mendukung push generik untuk surat, mood, foto dan doodle yang sudah tersimpan. | Permission Android ditangani; tidak ada isi sensitif pada payload; data tetap dapat dibuka tanpa push |
| FR-12 | User harus dapat memilih preferensi notifikasi per kategori dan unlink token perangkat saat logout. | Kategori nonaktif tidak dijadwalkan; token perangkat lama tidak dipakai setelah revocation |

### 3.3 Memories, kalender dan bucket list (F08–F10)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-13 | User harus dapat memilih foto, mengompresi, menghapus metadata lokasi, menambah caption dan upload ke bucket privat. | Usulan JPEG/WebP/PNG, batas 5 MiB per foto setelah kompresi; file tidak valid ditolak; status pending/ready/failed |
| FR-14 | Sistem harus menampilkan foto dan thumbnail hanya kepada anggota ruang aktif yang berhak (private doodle hanya author), menggunakan pagination. | User pasangan lain dan guest tidak bisa membaca objek meskipun mengetahui object key |
| FR-15 | Pengunggah harus dapat menghapus foto dan turunannya; record tersembunyi segera setelah delete diterima. | Penghapusan R2 diretry; metadata tidak lagi menyajikan objek yang ditandai deleted |
| FR-16 | Member harus dapat CRUD agenda bersama dengan timezone, tanggal/jam, judul, dan reminder opsional. | Agenda all-day menggunakan tanggal; agenda waktu menggunakan instant dan timezone; update konflik terdeteksi |
| FR-17 | Member harus dapat CRUD dan menandai status bucket list bersama. | Kedua perangkat melihat status terbaru; stale write menghasilkan conflict dan refresh |

### 3.4 Doodle dan Android (F11–F13)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-18 | Kanvas harus mendukung stroke, warna, brush size, eraser, undo/redo lokal dan preview. | CustomPainter menghasilkan garis proporsional pada viewport berbeda; eraser dan undo tidak merusak stroke lain |
| FR-19 | User harus dapat menyimpan dan mengirim doodle; sistem menyimpan snapshot dan stroke yang diperlukan. | Doodle dapat dibuka kembali; operasi ulang tidak membuat duplikasi; gambar ekspor dibatasi seperti media |
| FR-20 | Fitur stretch harus mendukung room realtime per couple dan canvas aktif, dengan WebSocket yang diotorisasi. | Dua anggota dapat berbagi stroke; koneksi akun ketiga ditolak; reconnect terbatas mengambil snapshot sesi sementara dan replay event; hanya simpan eksplisit menjadi arsip |
| FR-21 | Fitur stretch harus mendukung widget Android opt-in, refresh saat data berubah/ketika OS mengizinkan, dan deep link aman. | Widget default tidak memuat konten privat; saat logout/unpair lokal, widget kembali kosong; update saat aplikasi mati bersifat best effort |

### 3.5 Offline dan sinkronisasi (F14)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-22 | Aplikasi harus menampilkan cache akun yang benar dan indikator offline. | Cache tidak tercampur antar akun; data privat tidak tersedia dari cache bila otorisasi lokal sudah tidak valid |
| FR-23 | MVP harus memiliki outbox lokal untuk surat/mood dengan UUID operasi, retry terbatas dan exponential backoff. | Network putus setelah request terkirim tidak menghasilkan duplikasi; setelah online, outbox diproses kembali |
| FR-24 | Aplikasi harus melakukan refresh ketika reconnect, token diperbarui atau pairing berubah. | Missed realtime event dipulihkan dengan fetch ulang; 401 memicu refresh satu kali; 403 tidak diulang otomatis |
| FR-25 | Pada v1.0, edit shared menggunakan optimistic concurrency dan UI konflik; upload foto dapat diulang dari sumber lokal yang masih sah. | Stale revision menghasilkan 409; pengguna dapat reload dan mengulangi perubahan |

## 4. Business rules

- BR-01: ruang berstatus `pending`, `active`, `revoked`, `purge_pending`, atau `purged`. Ruang pending belum mengizinkan aktivitas bersama.
- BR-02: pairing memakai transaksi dengan locking/unique constraint. Invite memiliki expiry, status dan pembatasan percobaan. Invite dianggap consumed hanya setelah transaksi commit.
- BR-03: mood dan surat hanya dapat diubah/dihapus oleh author (surat yang sudah dikirim tidak diedit; dapat dihapus). Foto dan doodle asinkron dihapus oleh pengunggah/pembuat. Kalender, bucket list dan tanggal hubungan dapat diubah kedua member. Untuk doodle kolaboratif, hanya operasi stroke milik sendiri yang dapat dibatalkan; penghapusan seluruh kanvas perlu aturan konfirmasi yang disepakati sebelum fitur dirilis.
- BR-04: data harian menggunakan timezone IANA ruang (usulan Asia/Jakarta saat dibuat); counter tidak menghitung durasi jam. Waktu server disimpan sebagai `timestamptz` UTC. Tanggal lokal sebagai `date`.
- BR-05: setelah unpair, ruang lama tidak boleh dipakai kembali. Kedua akun dapat membuat pairing baru setelah revocation selesai; ruang baru mendapat UUID baru.
- BR-06: setelah unpair, akses shared data dicabut segera pada operasi server baru; job menghapus data aktif maksimal 30 hari (usulan). Retensi backup dan kewajiban penghapusan terpisah harus ditetapkan sebelum rilis. Tidak ada jaminan menghapus screenshot atau salinan eksternal.
- BR-07: jangan tampilkan skor hubungan, read receipt wajib, pelacakan lokasi tersembunyi, atau notifikasi yang memaksa interaksi. Berbagi lokasi langsung (real-time) hanya boleh aktif secara opt-in (mati secara default), wajib menampilkan notifikasi persisten layanan latar belakang Android dengan tombol hentikan saat aktif, hanya menyimpan koordinat terbaru (tanpa riwayat perjalanan), dan wajib berhenti serta menghapus koordinat server segera saat dimatikan, logout, atau unpair.
- BR-08: operasi yang memerlukan dua member atau side effect multi-layanan harus dilakukan dengan RPC transaksi + outbox/kompensasi; transaksi PostgreSQL tidak atomik dengan R2/FCM.

## 5. Logical data model

Nama tabel dan tipe adalah rancangan implementasi; migration SQL final belum dibuat. Semua ID domain UUID kecuali dinyatakan lain. Setiap tabel shared wajib memiliki `couple_id` dan FK yang sesuai, `created_at`, serta `updated_at` bila mutable. RLS deny-by-default.

| Table | Kolom inti dan constraint |
|---|---|
| `profiles` | `id` PK FK auth.users, display_name, username unique nullable, avatar_key (opsional), timezone |
| `couples` | id, state, relationship_start_date, timezone, revoked_at, purge_at, version |
| `couple_members` | couple_id, user_id, slot (1/2), membership_state, joined_at; PK(couple_id,user_id), unique active slot per couple dan partial unique user untuk pending/active |
| `pairing_invites` | id, couple_id, creator_id, token_digest unique, expires_at, consumed_at, revoked_at; tidak readable umum |
| `moods` | id, couple_id, author_id, local_date, mood_code, note, version; unique(couple_id,author_id,local_date) |
| `letters` | id, couple_id, sender_id, body, deleted_at; immutable setelah dikirim kecuali delete |
| `media_objects` | id, couple_id, owner_id, object_key unique, thumbnail_key, mime_type, size_bytes, status, upload_expires_at, deleted_at |
| `memories` | id, couple_id, author_id, title nullable, caption/story, memory_date, tags (opsional), version, deleted_at |
| `memory_media` | memory_id, couple_id, media_id, position; PK(memory_id,media_id), unique(memory_id,position); composite FKs; 0–10 ready media per memory, max via transaction |
| `calendar_events` | id, couple_id, author_id, title, note, all_day, local_date atau starts_at/ends_at, timezone, reminder_at, version |
| `bucket_items` | id, couple_id, author_id, title, completed_at, completed_by, version |
| `doodles` | id, couple_id, author_id, media_id, mode (private/shared), revision, status, deleted_at |
| `doodle_strokes` | id, couple_id, doodle_id, author_id, seq, tool, color, width, points_json, deleted_at; unique(doodle_id,seq) jika kolaboratif |
| `device_tokens` | id, user_id, token unique, platform, enabled, last_seen_at; akses server dan pemilik terbatas |
| `notification_preferences` | user_id, category, enabled; PK(user_id,category) |
| `user_preferences` | user_id PK, mood_visible, notification_preview (default false), vibration; app lock lokal bukan field server |
| `live_locations` | couple_id, user_id, latitude, longitude, accuracy_meters, heading, speed_mps, is_sharing, updated_at; PK(couple_id,user_id), koordinat terbaru saja tanpa riwayat, dihapus otomatis saat ruang berakhir |
| `idempotency_records` | user_id, operation_uuid, route, request_hash, result_ref, expires_at; unique(user_id,operation_uuid) |
| `outbox_events` | id, event_type, entity_id, couple_id, dedupe_key unique, state, attempt_count, next_attempt_at |
| `deletion_jobs` | id, user_id nullable, couple_id nullable, state, requested_at, next_attempt_at, completed_at |

### 5.1 Integrity dan indexing

- Constraint slot membatasi anggota aktif sampai dua; status aktif pasangan harus diubah hanya oleh RPC yang memeriksa dua slot dalam transaksi.
- FK komposit `(couple_id, media_id)` dan `(couple_id, doodle_id)` (dengan unique target yang sesuai) mencegah referensi lintas pasangan. FK ke membership atau trigger validasi author mengikat user ke ruang; membership historis tidak otomatis memberi akses aktif.
- Index feed: `(couple_id, created_at DESC, id DESC)`. Index membership berdasarkan user_id dan state; outbox berdasarkan state/next_attempt_at; invite berdasarkan digest/expiry. Index bukan pengganti otorisasi.
- `version` bertambah saat mutation; compare-and-set terhadap version lama untuk edit bersama. Request UUID dipakai untuk deduplikasi, bukan autentikasi.
- Penghapusan akun tidak boleh gagal karena FK author: desain cleanup atau anonymization referensi sebelum menghapus auth user. Kebijakan ini perlu diuji terhadap data bersama.

## 6. API contract (draft)

Base path `/v1`. Auth: `Authorization: Bearer <access_token>` pada semua endpoint privat. Mutasi retryable membawa `Idempotency-Key: <uuid>`. Worker memvalidasi payload dan menetapkan actor dari JWT; tidak menerima `sender_id` sebagai identitas tepercaya. ID dan couple_id dari client selalu diperiksa terhadap membership aktif. Respons 201/200/204 untuk sukses sesuai operasi; cursor opaque untuk daftar.

| Method/path | Tujuan | Req → response utama |
|---|---|---|
| GET `/health` | Liveness publik | status; tanpa konfigurasi rahasia |
| GET `/me` | Profil, pairing state | → user, couple_id, state |
| PATCH `/me` | Edit profil sendiri (tambahan v0.3, usulan) | display_name, username, avatar_id → profile; tidak dapat mengubah membership |
| POST `/pairing/invites` | Buat ruang/undangan | → invite_id, code, expires_at |
| DELETE `/pairing/invites/:id` | Batalkan undangan sendiri | → 204 |
| POST `/pairing/preview` | Preview undangan terbatas | code → display_name, expiry |
| POST `/pairing/accept` | Pairing atomik | code → couple_id, state |
| POST `/pairing/unpair` | Cabut ruang aktif | confirmation → state |
| PATCH `/couple` | Tanggal hubungan/timezone | date, timezone, version → updated |
| GET `/dashboard` | Ringkasan ruang | → relationship, moods, recent |
| PUT `/moods/today` | Upsert mood sendiri | mood_code, note → mood |
| DELETE `/moods/today` | Hapus mood sendiri | → 204 |
| GET/POST `/letters` | Daftar/kirim | cursor atau body → page/letter |
| GET `/letters/:id` | Detail/deep link (tambahan v0.3) | → letter bila membership aktif; 404 generik |
| DELETE `/letters/:id` | Hapus surat sendiri | → 204 |
| POST `/media/uploads` | Reservasi upload | purpose, mime, size → media_id, upload_path |
| PUT `/media/:id/content` | Upload streaming | raw image → status |
| POST `/media/:id/complete` | Verifikasi dan finalize | → ready/processing/failed |
| GET `/media/:id/content` | Baca file privat | → bytes (private/no-store) |
| GET `/media/:id/thumbnail` | Baca thumbnail privat | → bytes (private/no-store) |
| DELETE `/media/:id` | Hapus media milik sendiri | → 204 |
| GET/POST `/memories` | Timeline/buat | media_ids[0..10], title, caption, memory_date, tags → memory |
| GET `/memories/:id` | Detail/deep link (tambahan v0.3) | → memory dan referensi media privat; 404 generik |
| PATCH/DELETE `/memories/:id` | Ubah metadata/foto/hapus | version, media_ids → updated/204 |
| GET/POST `/calendar/events` | Daftar/buat | title, note, date/time, timezone, reminder → event |
| PATCH/DELETE `/calendar/events/:id` | Edit/hapus agenda | version → updated/204 |
| GET/POST `/bucket-items` | Daftar/buat item | title → item |
| PATCH/DELETE `/bucket-items/:id` | Ubah/hapus item | title/status/version → updated/204 |
| GET/POST `/doodles` | Galeri/buat doodle | mode private/shared, media_id → doodle |
| GET `/doodles/:id` | Ambil snapshot/stroke | → revision, strokes, media |
| POST `/doodles/:id/strokes` | Persist batch stroke | strokes, revision → new revision |
| DELETE `/doodles/:id` | Hapus doodle yang diizinkan | → 204 |
| POST `/doodles/:id/socket-ticket` | Tiket realtime stretch | → short-lived one-time ticket |
| GET `/doodles/:id/ws` | Upgrade WebSocket stretch | ticket → authenticated socket |
| PUT/DELETE `/devices/:id` | Register/unregister FCM token | token/platform → 200/204 |
| GET `/notification-preferences` | Baca preferensi sendiri (tambahan v0.3) | → category flags |
| PATCH `/notification-preferences` | Ubah preferensi | category flags → preferences |
| GET/PATCH `/me/preferences` | Preferensi akun sendiri | mood_visible, notification_preview, vibration; app lock lokal |
| GET `/storage/usage` | Kuota/ukuran objek ruang aktif | bytes, quota (jika didukung); cache diukur lokal |
| POST `/shared-sessions` | Stretch: undang partner | canvas/session id, expires_at |
| POST `/shared-sessions/:id/join` | Stretch: join eksplisit | state waiting/active |
| POST `/shared-sessions/:id/save` | Stretch: snapshot eksplisit | mode private/shared, revision → doodle |
| POST `/shared-sessions/:id/leave` | Stretch: tutup sesi | state ended |
| POST `/account/deletion` | Minta penghapusan | recent auth proof, confirmation → job status |
| GET `/account/deletion/:id` | Status selama akses sah atau via receipt terbatas | → state |

Endpoint pairing, account deletion dan internal mutation yang multi-step memakai RPC atau service job dengan scope terbatas. Tidak menyediakan CRUD generik untuk `couple_members` dari aplikasi. Semua endpoint harus memeriksa method, content type, ukuran, format UUID, dan ownership. Detail OpenAPI dan migration merupakan deliverable minggu 1–2.

### 6.1 Contoh request / response

```http
POST /v1/letters
Authorization: Bearer <user-jwt>
Idempotency-Key: 3ba6c657-79c1-4ab4-9a4d-5c44a524f69d
Content-Type: application/json

{"body":"Semangat hari ini!"}
```

```json
{"id":"<server-generated-uuid>","status":"sent","created_at":"<UTC timestamp>"}
```

`sent` berarti sudah persisted, bukan bukti notifikasi atau pembacaan.

### 6.2 Error model

```json
{"error":{"code":"PAIRING_EXPIRED","message":"Undangan sudah tidak berlaku.","request_id":"<opaque-id>"}}
```

| HTTP | Makna |
|---|---|
| 400 / 422 | Input invalid / business validation |
| 401 | Token tidak valid atau kedaluwarsa |
| 403 | Operasi dilarang (jika tidak membocorkan keberadaan objek) |
| 404 | Resource tidak ditemukan atau tidak berhak melihat keberadaannya |
| 409 | Pairing conflict, stale version, idempotency payload conflict |
| 413 / 415 | File terlalu besar / tipe tidak didukung |
| 429 | Rate limited; Retry-After bila tersedia |
| 500 / 503 | Error internal / layanan sementara tidak tersedia; tanpa stack trace |

## 7. Alur kritis

### 7.1 Pairing

```mermaid
sequenceDiagram
  participant A as Flutter A
  participant B as Flutter B
  participant W as Worker
  participant DB as PostgreSQL RPC
  A->>W: Create invite (JWT)
  W->>DB: Create pending couple + invite transaction
  DB-->>W: Invite code / expiry
  W-->>A: Invite
  A-->>B: Share code outside app
  B->>W: Preview + explicit accept
  W->>DB: Lock invite and memberships; validate
  DB->>DB: Create member, consume invite, activate room
  DB-->>W: Commit
  W-->>B: Active couple
  Note over A,B: Refresh or authorized realtime event
```

### 7.2 Media privat (R2)

1. Flutter memilih 0–10 foto melalui Android Photo Picker atau kamera; catatan tanpa foto dapat langsung disimpan. Untuk foto, Flutter memilih aset, mengompresi, dan menghapus EXIF lokasi; UI menampilkan preview.
2. Worker mengotorisasi membership dan membuat `media_objects` pending dengan UUID serta object key server-generated. Contoh `couples/{couple_id}/media/{media_id}/original.webp`.
3. Client PUT bytes ke Worker; Worker mengecek token, ownership, masa upload, batas byte dan tipe; stream ke R2 menggunakan binding privat. Jangan membuat bucket publik atau menyimpan access key di APK.
4. Worker memeriksa ukuran aktual, signature file dan decode/dimensi melalui komponen validasi yang sesuai sebelum menjadikan status ready. Metadata EXIF harus dibuang melalui proses decode/re-encode yang diverifikasi; apabila validasi server tidak tersedia, jangan klaim penghapusan EXIF terjamin. Thumbnail diperlakukan seperti objek privat dan harus tervalidasi.
5. Finalize metadata dan event outbox; hanya objek ready milik author dan ruang yang sama yang bisa dipasang pada memory; validasi 0–10 referensi dan metadata dalam transaksi, tidak otomatis menyimpan memory saat memilih foto. Bila gagal, client retry atau job cleanup menghapus objek orphan/pending setelah 24 jam (usulan). Tidak ada transaksi tunggal antara R2 dan DB.
6. GET media selalu memeriksa membership dan status ready sebelum membaca R2; kirim `Cache-Control: private, no-store`. CDN public cache dimatikan untuk rute media. Local app cache harus mengikuti NFR-04. Presigned URL adalah opsi masa depan, bukan jalur default.

### 7.3 Notifikasi

Setiap mutation yang relevan menulis event outbox dalam transaksi DB. Dispatcher memproses event, memeriksa membership terkini dan preferensi, lalu menggunakan FCM HTTP v1 dengan kredensial server. Retry dengan backoff dan dead-letter/failure state. FCM bersifat best effort dan dapat mengirim duplikat; client dedupe berdasarkan event_id. Jangan mengirim body surat, mood, foto atau kode undangan. Payload memuat event_id, tipe generik, dan opaque reference untuk deep link yang diotorisasi ulang. FCM token invalid dihapus.

### 7.4 Doodle realtime (stretch)

- Stroke memiliki `stroke_id`, `author_id` dari server, tool, color, width ternormalisasi, array koordinat `[x,y]` dalam rentang 0..1, dan aspect ratio kanvas yang konsisten.
- Client menggambar lokal tanpa menunggu jaringan, melakukan batching 50–100 ms (usulan), dan menyimpan completed stroke. Maksimal awal 1.024 titik per stroke/batch yang divalidasi; pecah stroke panjang. Server membatasi ukuran dan frekuensi pesan.
- Worker mengeluarkan tiket sekali pakai, TTL usulan 60 detik, terikat user/couple/canvas. Jangan taruh access token jangka panjang di URL; redaksi tiket dari log. Durable Object memvalidasi tiket dan membership; satu room per couple aktif dapat mengelola canvas id.
- Durable Object memberi sequence monotonik per canvas, melakukan deduplikasi stroke_id, dan menyiarkan event. Snapshot/replay digunakan saat reconnect. Stroke sesi boleh disimpan sementara untuk reconnect dengan TTL; jangan menyebutnya saved. Hanya aksi Simpan untuk sendiri/Kirim membuat doodle durable. Sesi selesai saat salah satu keluar; snapshot eksplisit menjadi record terpisah, draft sementara dihapus setelah TTL. Retry DB memakai outbox/kompensasi. Undo direpresentasikan sebagai tombstone pada stroke milik sendiri. Eraser menggunakan stroke/mask dengan urutan server deterministik.
- Cek ulang membership ketika reconnect dan berkala (target ≤ 30 detik) serta sebelum commit. Event unpair menutup socket. Jika validasi gagal, fail closed; tidak ada akses room lama setelah revocation window.

### 7.5 Offline dan konflik

Drift menyimpan cache per user, room ID, revisi, dan pending operation. UI optimistic dengan status pending. Retry transient network/429/503, hormati Retry-After, batasi attempt lalu tampilkan retry manual. Surat menggunakan append/idempotency; mood upsert versi terbaru secara server-authoritative (bukan jam perangkat); agenda/bucket memakai version compare-and-set; canvas memakai seq dan stroke UUID. Saat reconnect, cek session dan status pairing sebelum replay, buang outbox room revoked, lalu refresh daftar. Untuk MVP, cache konten privat hanya metadata minimal; penyimpanan surat/foto offline penuh bukan syarat.

### 7.6 Navigation contract (NAV-01–NAV-12)

**Kontrak navigasi v0.3:** empat tab persisten Beranda, Kenangan, Surat, Kita dan satu aksi tengah Coretan (langsung kanvas). Urutan visual final: Beranda · Kenangan · Coretan · Surat · Kita. Coretan bukan branch daftar kelima; tombol tengah terracotta selalu primary action. Kanvas membuka route modal/fullscreen; Galeri dapat dibuka dari toolbar kanvas, bukan tab tambahan; canvas dan galeri saling mengganti route dengan return branch yang sama (setelah dirty guard). Tab root memelihara scroll/selection; memilih tab tidak menumpuk route. Kalender adalah subview Kenangan; Bucket List hanya di Kita. Tidak ada navbar sebelum pairing aktif. Navbar tampil di root dan Kalender; detail, editor, profil, settings, bucket list, kamera dan kanvas memakai Back/Close tanpa navbar (perubahan dari sebagian mockup untuk mencegah kehilangan draft). Sheet di atas root mempertahankan navbar di belakang scrim non-interaktif. Pada MVP internal P0, hanya destinasi yang siap (Beranda, Surat, Kita); pada v1.0 kelima posisi wajib aktif. Tidak ada tombol mati.

**Status sumber:** 28 artboard WebP di `design.zip`, `01 Foundations.webp`, screenshot bottom bar terbaru; tidak mengakses prototype interaktif Pencil. ID DS merujuk nama file aktual, SC adalah kontrak implementasi; `—` berarti belum ada artboard terpisah. Usulan perubahan ditandai dalam audit desain.
Guard: G=guest, U=unpaired, P=pending, A=active couple, S=signed-in; Recovery=token recovery terbatas. `modal:`/`local:`/`native:` adalah state/surface, bukan URL publik. Route /settings#notifications adalah anchor UI, bukan stack baru.

| ID / screen | Route / guard | Entry | Back / completion | API / service | Fase |
| --- | --- | --- | --- | --- | --- |
| SC-00 Bootstrap | `/` / Any | Launch / app link / session change | Replace ke SC-01/02/05/06/07/10, retry jika gagal | GET /me | P0 |
| SC-01 Onboarding | `/onboarding` / G | SC-00 pertama kali | Back mengikuti Android | Local flag | P0 |
| SC-01P Kebijakan privasi | `/privacy-policy` / Any | SC-01 privasi / SC-17 link privasi | Back ke asal | Public document | P0 |
| SC-02 Masuk | `/auth/login` / G | SC-01 Masuk / SC-03 Masuk / SC-00 guest kembali | Sukses replace SC-00 | Supabase Auth | P0 |
| SC-03 Buat akun | `/auth/register` / G | SC-01 Mulai / SC-02 daftar | Sukses SC-03V bila perlu atau SC-00, back ke asal | Supabase Auth | P0 |
| SC-03V Verifikasi email | `/auth/verify` / G | SC-03 signup belum verified | Callback valid → SC-00 atau SC-02 | Supabase Auth | P0 |
| SC-04 Lupa kata sandi | `/auth/forgot` / G | SC-02 Lupa kata sandi | Konfirmasi generik, back SC-02 | Supabase Auth | P0 |
| SC-05 Reset kata sandi | `/auth/reset` / Recovery | Recovery callback email valid | Sukses akhiri recovery → SC-02, invalid → SC-04 | Supabase Auth | P0 |
| SC-06 Pairing | `/pairing` / U | SC-00 unpaired / SC-19 selesai | Tidak ada shell, keluar akun melalui SC-35 | GET /me | P0 |
| SC-07 Buat kode / menunggu | `/pairing/invite` / U/P | SC-06 Buat kode / SC-00 pending | Sukses replace SC-00, cancel/revoke → SC-06, expiry → regenerasi | POST/DELETE /pairing/invites, GET /me | P0 |
| SC-08 Masukkan kode | `/pairing/join` / U | SC-06 Masukkan kode | Valid → SC-09, back SC-06, kode baru diminta manual | POST /pairing/preview | P0 |
| SC-09 Konfirmasi pasangan | `/pairing/confirm` / U | SC-08 preview valid | Commit → SC-00, batal SC-08, konflik refresh | POST /pairing/accept | P0 |
| SC-10 Beranda | `/home` / A | SC-00 active / tab Beranda | Root, Back Android | GET /dashboard | P0 |
| SC-11 Suasana hari ini (sheet) | `/home/mood` / A | SC-10 tap mood sendiri | Tutup ke SC-10, dirty confirm, pending bila offline | PUT/DELETE /moods/today | P0 |
| SC-12 Surat | `/letters` / A | Tab Surat / Beranda lihat semua / FCM fallback | Root, Back → Beranda | GET /letters | P0 |
| SC-13 Tulis surat | `/letters/new` / A | SC-12 Tulis / SC-10 Tulis | Sent/queued → SC-12 agar status terlihat, batal kembali asal | POST /letters | P0 |
| SC-14 Detail surat | `/letters/:id` / A | SC-12 item / SC-10 surat terbaru / FCM | Back asal, external → SC-12, delete → asal/list | GET/DELETE /letters/:id | P0 |
| SC-15 Kita | `/us` / A | Tab Kita / SC-10 avatar | Root, Back → Beranda | GET /me, GET /dashboard | P0 |
| SC-16 Ubah tanggal hubungan | `/us/relationship-date` / A | SC-15 Ubah/tanggal / SC-10 counter belum diatur | Sukses/batal → asal, 409 refresh | PATCH /couple | P0 |
| SC-17 Pengaturan & privasi | `/settings` / S | SC-15 gear / SC-35 gear (sumber jelas) | Back asal, unpaired sembunyikan ruang | GET/PATCH /notification-preferences, GET/PATCH /me/preferences | P0 |
| SC-18 Notifikasi (state) | `/settings#notifications` / S | SC-17 kontrol notifikasi | Tidak push route, feedback di SC-17 | PATCH /notification-preferences, PUT/DELETE /devices/:id | P0 |
| SC-19 Akhiri ruang (dialog) | `/settings/unpair` / A | SC-17 Akhiri ruang | Batal SC-17, commit clear stack → SC-06 | POST /pairing/unpair | P0 |
| SC-20 Hapus akun | `/settings/delete-account` / S | SC-17 Hapus akun | Batal SC-17, accepted clear → SC-02 | POST /account/deletion, GET /account/deletion/:id | P0 |
| SC-21 Kenangan / Timeline | `/memories` / A | Tab Kenangan / SC-10 shortcut bila ada | Root, Back → Beranda | GET /memories | P1 |
| SC-22A Pilih sumber (sheet) | `/memories/source` / A | SC-21 + | Picker berhasil → SC-22, cancel kembali timeline/sheet | Native picker | P1 |
| SC-22B Kamera | `/memories/camera` / A | SC-22A Kamera / SC-22 tambah foto | Terima → SC-22 dengan draft, batal → asal | Native camera, local draft | P1 |
| SC-22 Tambah kenangan | `/memories/new` / A | SC-22A catatan/picker / SC-22B foto | Simpan commit → SC-21, batal → SC-21 dengan dirty guard | Media upload, POST /memories | P1 |
| SC-23 Detail kenangan | `/memories/:id` / A | SC-21 item / FCM / SC-24 marker foto | Back asal, external → SC-21, delete → asal | GET/DELETE /memories/:id, GET /media/:id/content | P1 |
| SC-23E Ubah kenangan | `/memories/:id/edit` / A | SC-23 Ubah kenangan (author) | Simpan → SC-23 refresh, batal → SC-23 | PATCH /memories/:id, media uploads | P1 |
| SC-24 Kalender | `/memories/calendar` / A | SC-21 filter Kalender | Timeline/Back → SC-21, tab Kenangan aktif | GET /calendar/events, GET /memories | P1 |
| SC-25 Tambah / ubah acara | `/memories/calendar/event` / A | SC-24 + / item agenda | Simpan/batal/hapus → SC-24 tanggal asal, konflik refresh | POST/PATCH/DELETE /calendar/events | P1 |
| SC-25A Tanggal & waktu (modal) | `modal:date-time` / A | SC-25 tap tanggal/jam | Pilih mengisi draft SC-25 tanpa save server | Local | P1 |
| SC-26 Bucket List | `/us/bucket-list` / A | SC-15 Bucket List | Back SC-15, tab Kita pemilik | GET /bucket-items, PATCH /bucket-items/:id | P1 |
| SC-27 Tambah / ubah impian (sheet) | `/us/bucket-list/edit` / A | SC-26 + / menu edit | Kembali SC-26 dan refresh, 409 reload | POST/PATCH/DELETE /bucket-items | P1 |
| SC-28 Galeri coretan | `/doodles` / A | SC-29 ikon Galeri / deep link fallback | Back ke tab asal (external → Beranda), pensil replace ke canvas tanpa stack ganda | GET /doodles | P1 |
| SC-29 Kanvas coretan | `/doodles/new` / A | Tombol tengah dari tab mana pun / SC-28 pensil | Simpan pribadi/kirim commit → replace SC-28, batal/back ke tab asal, dirty guard | Local draft, media upload, POST /doodles | P1 |
| SC-30 Detail coretan | `/doodles/:id` / A | SC-28 item / FCM / SC-33 widget | Back ke asal, external → SC-28 | GET/DELETE /doodles/:id | P1 |
| SC-31A Mulai bersama | `/doodles/shared/start` / A | SC-29 Bersama / undangan FCM valid | Keduanya join → SC-31, batal → SC-29 atau asal external | POST /shared-sessions, POST /shared-sessions/:id/join | Stretch |
| SC-31 Kanvas bersama | `/doodles/shared/:id` / A | SC-31A kedua member join | Leave → SC-29/asal, konfirmasi unsaved, reconnect terbatas | Socket ticket, WS, POST /shared-sessions/:id/save, POST /shared-sessions/:id/leave | Stretch |
| SC-32 Konfigurasi widget | `/settings/widgets` / S | SC-10 Pasang / Android widget picker / SC-17 Widget | Dari picker → launcher, dari app → asal, pin native jika didukung | Native appWidgetId, local config | Stretch |
| SC-33 Widget Android | `native:widget` / Opt-in | Launcher setelah add | External Android, resize | Native Glance/AppWidgetProvider | Stretch |
| SC-34 Konten tidak tersedia | `/unavailable` / Any | 404/403/disabled link atau resource dihapus | Parent sah atau SC-10/06/02 sesuai guard | No new API | P0 |
| SC-35 Profil sendiri | `/profile` / S | SC-15 avatar sendiri / SC-17 Profil / SC-06 Akun | Back asal, logout clear → SC-02 | GET/PATCH /me, Supabase Auth, avatar upload | P0 |
| SC-36 Profil pasangan | `/us/partner` / A | SC-15 avatar pasangan / baris Pasangan | Back SC-15 | GET /dashboard | P0 |
| SC-37 Kunci aplikasi (state) | `local:app-lock` / S | Launch/resume/deep link saat lock enabled | Berhasil lanjut target terotorisasi, gagal tetap lock | Native authentication | P0 |
| SC-38 Lokasi langsung | `/us/location` (alias `/us/places`) / A | SC-10 kartu Lokasi / SC-15 Lokasi langsung / SC-17 Pengaturan | Back asal, external Maps kembali ke app | `live_locations` + Realtime | P1 |
| SC-39 Bagikan tempat | `/us/places/new` / A | SC-38 + | Commit → SC-38, batal kembali | POST /places (future) | P2 flag |
| SC-40 Detail tempat | `/us/places/:id` / A | SC-38 item / SC-10 kartu / widget bila opt-in | Back asal, external Maps kembali ke app | GET/PATCH/DELETE /places/:id (future) | P2 flag |
| SC-41 Penyimpanan foto | `/settings/storage` / S | SC-17 Penyimpanan foto | Back SC-17, clear hanya cache lokal | Local + GET /storage/usage | P1 |
| SC-42 Unduh data | `/settings/export` / S | SC-17 Unduh data jika kebijakan siap | Back SC-17 | Future export job | P2 flag |

| ID | Requirement |
|---|---|
| NAV-01 | Bootstrap refresh session sekali bila perlu, GET /me, resolve guard; guest → onboarding/login; recovery → reset; unpaired → pairing; pending → invite; active → Beranda. Network error bukan logout. |
| NAV-02 | GoRouter StatefulShellRoute dengan empat branch Beranda/Kenangan/Surat/Kita; tombol tengah menggunakan rootNavigator push SC-29 dengan return branch. Jangan membuat branch untuk tombol action. Back dari root lain → Beranda, dari Beranda default Android. |
| NAV-03 | Return target typed route enum + UUID, bukan URL bebas. Coretan → galeri mengganti canvas yang sudah clean/committed; jika membuka galeri saat draft dirty, simpan draft lokal atau discard setelah konfirmasi. Galeri + selalu replace ke canvas dengan return branch yang sama; back eksternal canonical parent. |
| NAV-04 | FCM/widget allowlist type + opaque UUID, tanpa body/URL foto; cold start bangun parent domain, revalidate auth, membership, app lock dan resource. Guest simpan intent terbatas sampai login; unpaired discard. |
| NAV-05 | Dirty editor: stay/discard atau save draft bila supported. Sheet/picker cancel tidak menghapus input. Sent hanya setelah commit, pending jelas; retry UUID sama. |
| NAV-06 | Logout/unpair/revoke/delete clear room routes, cache/token/intent/widget sesuai scope; back tidak menghidupkan room lama. Revoke offline tidak selalu diketahui, kunci privat sesuai NFR-04. |
| NAV-07 | Guard feature flag pada UI, route dan server endpoint. 401 refresh sekali, 403/404 unavailable generik, 409 conflict reload, 429 retry-after, 5xx retry. |
| NAV-08 | Widget per appWidgetId, preview opt-in, native pin/config, generic bila tidak authorized; no private file URI publik. Tempat hanya bila F18 aktif. |
| NAV-09 | Gochi Hand display/H1; Gaegu H2/title/body/button/nav sesuai Foundations; fallback sistem bila perlu; TalkBack, scaling, reduced motion. |
| NAV-10 | Kalender berada di branch Kenangan, Bucket List di Kita. Settings memegang preference; Profil identitas/password/logout. Hapus navbar pada seluruh guest/pairing termasuk expired. |
| NAV-11 | Media sumber 0–10 foto; kamera/picker menghasilkan draft lokal, bukan upload otomatis. Editor tanggal/waktu modal menulis draft, bukan server. |
| NAV-12 | App lock memblokir render private dan deep link sampai OS authentication sukses; private doodle tidak boleh muncul pada galeri partner, FCM, widget atau media download. |

### 7.7 Delta bisnis berdasarkan artboard (FR-26–FR-33)

| ID | Requirement tambahan |
|---|---|
| FR-26 | Memory memiliki 0–10 foto (note-only wajib isi teks/judul), title opsional, caption/story, date, tags opsional; author-only edit/delete, FK komposit dan transaksi membatasi jumlah serta urutan foto. Hapus relasi/objek orphan secara aman; tidak hapus objek yang masih direferensikan. |
| FR-27 | Coretan `private` terbaca hanya author, `shared` oleh member aktif. RLS media/stroke harus mengikuti mode parent termasuk thumbnail dan endpoint streaming; pending media hanya owner. Private tidak mengirim FCM. Galeri Pribadi hanya own, Terkirim hanya shared authored by self. Tidak ada auto-share lewat tombol Simpan. |
| FR-28 | Profil sendiri: display_name, username, avatar, email/password via reauth Supabase Auth; partner hanya field minimal; tidak menampilkan email/password partner. Apple OAuth dan Google tidak diaktifkan sebelum integrasi valid. |
| FR-29 | Preferensi hide mood diperiksa di query/RLS dan push dispatcher, bukan sekadar UI; data own tetap terbaca. Preview notifikasi default off; jika diaktifkan hanya indikator generik pada baseline, isi surat tidak dikirim via FCM; toggle preview isi disembunyikan sampai kebijakan dan implementasi opt-in siap. Getar lokal saat diizinkan. |
| FR-30 | App lock memakai Android device credential/BiometricPrompt melalui native/local_auth sesuai kemampuan device; tidak membuat PIN plaintext. Gate setelah resume sesuai timeout kebijakan lokal; clear widget preview sensitif saat lock jika dapat dikendalikan, default generik. |
| FR-31 | Kalender menampilkan anniversary/mood yang terlihat/foto/agendas; marker informatif tanpa route palsu, date/time picker boleh memilih jam bebas; agenda bersama, reminder per-user, tidak ada pengulangan selain sekali dalam v1.0. Ubah label “Pribadi” menjadi “Pengulangan” pada DS-11b. |
| FR-32 | Shared canvas stretch memiliki sesi waiting/active/ended, undangan opt-in, join, expiry, reconnect grace dan leave. Simpan snapshot private atau kirim shared secara eksplisit; keluar tidak otomatis mengarsip. Tidak expose private snapshot partner. |
| FR-33 | F18 Lokasi langsung (opt-in real-time, aktif): memakai Android `FOREGROUND_SERVICE_LOCATION`, izin dua tahap (`ACCESS_FINE_LOCATION`/`ACCESS_COARSE_LOCATION` lalu `ACCESS_BACKGROUND_LOCATION`), dan `POST_NOTIFICATIONS` dengan notifikasi persisten serta tombol **Hentikan**. Tabel `public.live_locations` (PK `(couple_id, user_id)`) menyimpan koordinat terbaru saja tanpa riwayat, dilindungi RLS anggota aktif (`user_id = auth.uid() or is_sharing`), disiarkan lewat Supabase Realtime `postgres_changes`, dan otomatis dihapus oleh trigger saat ruang berakhir (`status = 'ended'`) serta saat toggle-off/logout/unpair. Tombol buka peta memakai intent `geo:` dengan fallback HTTPS Google Maps. Token akses hanya disimpan di memori layanan native, tidak pernah di `SharedPreferences` atau file. Ekspor data tetap flag off. |

Perubahan DB tambahan: `event_reminders(event_id,user_id,remind_at,enabled)` dengan scope own + active membership; `shared_sessions(id,couple_id,creator_id,state,expires_at,ended_at)` hanya stretch; `media_objects` harus memiliki purpose dan visibility/parent linkage terotorisasi (unattached hanya owner). Untuk shared snapshot, pilih author sebagai actor penyimpan, tidak memberi akses ke private snapshot milik partner. `notification_preferences` memegang kategori; opt-in widget per instance bersifat lokal. Avatar disimpan pada scope akun terpisah dari couple media, akses own atau partner aktif, tidak public. Endpoint `/media/uploads` perlu scope `avatar` dengan validasi own, atau endpoint avatar terpisah; detail migration dan OpenAPI belum final. Username unik case-insensitive bila diaktifkan, tidak searchable publik. Kode pairing 6 karakter sesuai DS-03, perlu rate limit per akun/IP, digest keyed HMAC server, entropy CSPRNG dan uniqueness collision retry; contoh kode pada gambar bukan kode nyata. Pending invite dapat dibatalkan sebelum bergabung; jangan tampil kode lama di Kita. Counter tanggal awal kosong sampai diisi, timezone ruang Asia/Jakarta usulan, hari mulai=0.

## 8. Security requirements

| ID | Requirement / kontrol | Verifikasi |
|---|---|---|
| SEC-01 | Flutter hanya memiliki Supabase publishable/legacy anon key, URL dan config publik. Secret/service role, kredensial FCM dan admin server tidak masuk APK atau repo. | Scan source, build output, history dan CI secret hygiene |
| SEC-02 | Worker memverifikasi JWT signature, issuer, audience, expiry dan subject via JWKS untuk asymmetric keys atau verifikasi Auth server jika skema token legacy. Tolak algoritma tak diizinkan. | Expired, forged, wrong issuer/audience ditolak |
| SEC-03 | Setiap tabel/operasi privat harus memakai RLS dan privilege minimal; author dari auth.uid(), membership aktif dan room state diperiksa untuk SELECT/INSERT/UPDATE/DELETE. | Test REST langsung dengan public key dan JWT pasangan lain |
| SEC-04 | Pairing hanya lewat fungsi transaksi terkontrol. Cabut direct write membership dan state. SECURITY DEFINER jika diperlukan harus menggunakan search_path aman, fully qualified names, auth.uid() check, dan EXECUTE terbatas. | Test self-join, race, fake sender, direct mutation |
| SEC-05 | Private R2 tanpa public bucket/domain; setiap akses via Worker terotorisasi; larang object-key arbitrary; file size/type/dimensi dibatasi. | IDOR, file palsu, path spoofing, oversize, akses revoked ditolak |
| SEC-06 | Semua koneksi memakai HTTPS/WSS, certificate validation bawaan aktif; tidak ada cleartext exception production. | Network config dan test invalid cert |
| SEC-07 | Session disimpan melalui adapter secure storage yang benar-benar terintegrasi Supabase; cache privat terisolasi, tidak dicadangkan ke cloud Android secara default. | Logout/login akun lain, backup config, token tidak di log |
| SEC-08 | Rate limit pairing, auth abuse, upload, push dan API; limit berdasarkan user/IP sesuai konteks, tanpa mengandalkan IP saja. | Usulan 5 percobaan pairing/menit/user, dengan limit tambahan per IP dan 429 |
| SEC-09 | Log hanya request_id, endpoint, status, latency, error code dan metadata minimum; redaksi JWT, FCM token, tiket, konten dan URL privat. | Audit sample log, crash report dan pipeline |
| SEC-10 | Notifikasi generik, widget opt-in, deep link selalu reauthorize; tidak mengandalkan lock screen privacy OS saja. | Preview lockscreen tidak mengandung isi privat |
| SEC-11 | User dapat unpair dan meminta penghapusan; akses server baru segera dicabut, live channel dan cache sesuai NFR-04. | Revocation, stale token, socket dan replay test |
| SEC-12 | Backup, staging isolation, dependency scan, secret rotation, audit operasi privileged dan pemulihan diuji. | Restore drill, secret scan dan review release |

### 8.1 Policy matrix

| Resource | Read | Create | Update/delete |
|---|---|---|---|
| Profiles | Sendiri atau partner aktif (field minimal) | Auth trigger/own | Own |
| Couples/members | Own active/pending yang relevan | RPC | RPC untuk membership/state; member edit field hubungan yang diizinkan |
| Invite | Creator; penerima hanya preview terbatas | RPC | Creator revoke/RPC consume |
| Letters | Member aktif | Member sebagai sender sendiri | Author delete; no edit |
| Mood | Own atau partner aktif jika author mengizinkan | Own | Own |
| Media/memories | Member aktif dan ready; media private doodle hanya owner; avatar profil sesuai scope | Own di ruang aktif | Owner/author |
| Calendar/bucket | Member aktif | Member aktif | Member aktif + version |
| Doodle/stroke | Private: author aktif saja; shared: member aktif | Member sebagai author sendiri | Own atau aturan kolaborasi yang disepakati |
| Device/preferences | Own; token raw hanya bila diperlukan | Own | Own; service cleanup |
| Outbox/deletion internal | Service saja; status user via endpoint terbatas | Service/RPC | Service |

RLS pada membership tidak boleh membuka data ruang lain, dan subquery policy harus menghindari recursion (gunakan helper terkontrol jika diperlukan). Privileged paths perlu validasi ulang. Realtime channel tidak otomatis aman hanya karena nama room acak; gunakan otorisasi subscription/RLS dan hindari payload privat pada broadcast yang otorisasinya tidak dapat dicabut tepat waktu. Khusus delete/revocation, gunakan event minimal dan refetch data terotorisasi.

## 9. Non-functional requirements

Target awal belum diukur. Baseline perangkat uji usulan: Android API 26 sebagai minimum awal (atau lebih tinggi bila dependency menuntut), 4 GB RAM mid-range, perangkat fisik 60 Hz, Wi-Fi/LTE stabil, versi release/profile. Target SDK mengikuti persyaratan distribusi yang berlaku setelah diverifikasi.

| ID | Requirement | Kriteria ukur awal |
|---|---|---|
| NFR-01 | UI responsif | ≥ 95% frame dalam budget 16,67 ms pada 60 Hz untuk skenario scroll dashboard dan canvas lokal standar (profil UI/raster terpisah) |
| NFR-02 | Startup dan ukuran | Median cold start ≤ 2 detik untuk UI awal dari 10 run; arm64 split APK target ≤ 25 MB sebelum user cache; catat bila belum tercapai |
| NFR-03 | API dan realtime | p95 API non-media ≤ 800 ms pada 100 request uji dengan jaringan stabil; update data ≤ 2 detik pada ≥ 95% event pilot; realtime canvas stretch p95 ≤ 250 ms di jaringan yang sama |
| NFR-04 | Revocation | Request baru ditolak segera setelah commit unpair; realtime private access dicabut ≤ 30 detik saat online. Cache konten privat dikunci saat tidak bisa memverifikasi membership (offline grace awal 0 untuk konten, metadata non-sensitif dapat tersedia); hapus cache/widget saat logout/unpair diketahui. Salinan perangkat offline tidak bisa dipaksa terhapus dari server. |
| NFR-05 | Reliability | Idempotensi untuk operasi retryable, no duplicate surat dalam test timeout/retry, reconnect refetch state, graceful handling saat layanan gagal |
| NFR-06 | Recovery | Usulan backup DB harian dan backup/export objek independen, RPO ≤ 24 jam, RTO ≤ 8 jam setelah restore drill. Kemampuan tier layanan harus diverifikasi. |
| NFR-07 | Accessibility | Touch target ≥ 48 dp, kontras teks normal target 4.5:1, TalkBack labels, text scaling, reduced motion dan navigasi back |
| NFR-08 | Storage/resource | Foto ≤ 5 MiB, thumbnail target 400 px; pagination default 20 maksimum 100; cache disk usulan 100 MiB per akun untuk aset non-sensitif; kuota media pasangan pilot usulan 1 GiB |
| NFR-09 | Baterai | Tidak ada polling permanen atau foreground service untuk pesan; gunakan FCM, pekerjaan OS terjadwal dan socket hanya saat diperlukan |
| NFR-10 | Maintainability | Feature-first, repository abstraction, migration versioned, unit/integration test untuk aturan domain, CI lint/test/build |
| NFR-11 | Privacy | Tidak ada telemetry isi personal, private lock-screen payload; E2EE tidak diklaim, retensi dan penghapusan terdokumentasi |
| NFR-12 | Pilot capacity | Uji minimal dua pasangan dummy (4 akun), dua HP fisik, 100 objek media uji dan 100 surat; bukan klaim kapasitas publik |

## 10. Struktur repository dan deployment

```text
duodle/
  apps/mobile/
    lib/app/              # router, theme, app shell
    lib/core/             # auth, network, cache, sync, security
    lib/features/         # pairing, home, letters, moods, memories, doodle, settings
    android/              # native widget and Android config
  services/api/
    src/routes/
    src/middleware/
    src/domain/
    src/repositories/
    src/jobs/
    src/durable-objects/  # stretch
    wrangler.jsonc
  supabase/migrations/
  supabase/tests/         # policy/constraint tests
  docs/                   # PRD, SRS, API contract
  .github/workflows/
```

- Environment dev/staging/prod memakai proyek Supabase dan bucket R2 terpisah; data pribadi tidak disalin ke staging.
- Config publik Flutter melalui `--dart-define-from-file`, bukan mekanisme penyembunyian. Worker secrets melalui Wrangler, R2 binding, CI secrets. Jangan commit file credential atau signing key.
- CI: format/lint → unit test → integration dan RLS tests di staging → build Flutter Android → deploy staging → manual approval prod → smoke tests. Rollback Worker version dan migration yang kompatibel ke belakang. Signing dan distribution APK/AAB dipisah dari debug.
- Monitor error rate, request count, storage bytes, retry backlog dan cost threshold tanpa merekam konten. Harga/kuota/versi terbaru harus diperiksa sebelum produksi.

## 11. Verification & traceability

| Test ID | Skenario | Expected result | Trace |
|---|---|---|---|
| T01 | Registrasi, login, refresh, reset, logout | Session benar, akun lama tidak muncul di cache | FR-01, SEC-07 |
| T02 | Dua user menerima invite sah | Dua slot aktif, invite consumed | FR-02–04 |
| T03 | Invite expired/reused/self-pair atau race tiga akun | Ditolak, invariant DB tetap benar | FR-02–04, SEC-04 |
| T04 | JWT palsu/expired/wrong issuer atau akses guest | 401/deny; tidak ada data | SEC-01–03 |
| T05 | Akun pasangan B membaca/mengubah surat/foto pasangan A dengan UUID diketahui, termasuk REST langsung | 403/404 atau hasil kosong sesuai RLS; tidak ada perubahan | SEC-03–05, FR-09,14 |
| T06 | Author palsu, direct membership write, relasi media lintas ruang | Ditolak oleh policy/constraint | SEC-03–04, BR-02–03 |
| T07 | Dashboard dua timezone perangkat, mood update/delete | Counter dan tanggal konsisten; ownership terjaga | FR-07–08 |
| T08 | Surat dikirim, jaringan putus sebelum respons, retry UUID sama | Tepat satu surat persisted, UI pulih | FR-09–10,23–24 |
| T09 | FCM izin ditolak, preferensi off, invalid token, duplikat | Data tetap tersedia; notifikasi sesuai preferensi, generik, dedupe | FR-11–12, SEC-10 |
| T10 | Foto normal, file palsu, oversized, EXIF, orphan upload, delete | Validasi, private access, cleanup dan retry bekerja | FR-13–15, SEC-05 |
| T11 | Kalender dan bucket update bersamaan dengan version lama | Konflik 409, tidak overwrite diam-diam | FR-16–17,25 |
| T12 | Canvas undo/redo/eraser/export pada layar berbeda | Snapshot/stroke konsisten, tidak duplikat | FR-18–19 |
| T13 | Dua socket aktif, third-party socket, disconnect/replay, unpair | Otorisasi benar, convergence, revocation window terpenuhi | FR-20, NFR-03–04 |
| T14 | Widget opt-in, deep link tanpa login, logout/unpair | Default aman, akses ditolak, widget direset | FR-21, SEC-10 |
| T15 | Offline, cache silang akun, replay setelah revoke | Tidak bocor; outbox room revoked tidak diproses | FR-22–25, NFR-04 |
| T16 | Unpair dan account deletion; R2 cleanup gagal sementara | Akses dicabut, job retry, jadwal purge dapat diaudit | FR-05–06, BR-06 |
| T17 | Profiling startup, frame, API, ukuran dan TalkBack | Target NFR diukur dan gap dicatat | NFR-01–03,07–09 |
| T18 | Backup/restore staging, scan log/secret/dependency, smoke deployment | Recovery dan security release gate terpenuhi | SEC-09,12, NFR-06,10–12 |

| Test ID | Skenario navigasi tambahan | Expected result | Trace |
|---|---|---|---|
| T19 | Launch guest baru/kembali, pending, active, offline | Guard benar; tidak tampil ruang tanpa otorisasi | NAV-01, FR-01–04 |
| T20 | Beranda/Kenangan/Surat/Kita switch berulang dan aksi Coretan; buka surat dari dua sumber dan Back | Tidak ada tab duplikat; kembali tepat ke asal | NAV-02–03 |
| T21 | Semua CTA P0/P1 pada prototype; editor dirty/cancel/commit | Target tersedia dan parent/hasil sesuai registry | NAV-02–05, FR-08–19 |
| T22 | Deep link FCM/widget cold/warm, guest, unpaired, ID lintas couple/hapus | Login bila perlu; akses salah ditolak; fallback aman | NAV-03–04, SEC-03–05 |
| T23 | Logout/unpair remote dari layar detail/editor dan Back | Stack privat hilang; widget/cache dibersihkan ketika status diketahui | NAV-06, FR-05–06 |
| T24 | Disabled P1/stretch, 401/403/404/409/429/5xx/offline | Tidak ada orphan/dead end; feedback dan retry sesuai guard | NAV-07 |
| T25 | Widget 2×2/4×2, preview off, resize, cancel config, widget tempat belum aktif | Konten privat off by default, opsi tidak didukung tidak muncul | NAV-08, FR-21 |
| T26 | Font Gaegu/Gochi Hand, text scaling, TalkBack, pairing code dan teks kecil | Terbaca; fallback jika perlu; tidak ada overflow | NAV-09, NFR-07 |

| T27 | Bucket List dari Kita, Kalender dari Kenangan; tambah agenda/modal | Parent dan filter tepat, modal tidak commit sebelum Simpan | NAV-10–11 |
| T28 | Kamera denied/cancel, galeri cancel, catatan tanpa foto, 10/11 foto | Draft tidak hilang, >10 ditolak, tanpa upload sebelum simpan | FR-13–15, NAV-11 |
| T29 | Simpan coretan pribadi, partner coba list/detail/media dengan UUID | Tidak muncul, 404 generik, RLS dan R2 menolak | FR-19/27, SEC-03/05, NAV-12 |
| T30 | Coretan dari tiap tab, galeri, pensil, dirty Back | Tidak ada stack ganda, return branch benar, draft aman | NAV-02–05 |
| T31 | Pairing expired, pending, already paired, offline | Navbar tidak muncul; validasi server sebelum active | FR-02–04, NAV-01 |
| T32 | Settings/profile, app lock + deep link, hide mood | Tidak ada bypass lock, partner tidak bisa membaca mood tersembunyi | NAV-10/12, SEC-03 |
| T33 | Sendiri/Kirim, snapshot shared, gagal reconnect/leave | Private tetap private; sesi tidak menyimpan otomatis | FR-19–20 |
| T34 | F18 lokasi langsung opt-in (off default, izin 2 tahap, notifikasi persisten, hentikan, purge unpair/logout); export flag off | Default off, tidak bocor lintas ruang, trigger purge bersih, export ditolak | NAV-07–08, BR-07, FR-33 |

T25 wajib bila widget dirilis. T19–T24 dan T26–T34 adalah release gate sesuai fitur aktif. T13–T14 wajib jika fitur stretch dirilis. Test RLS, mutation dan media harus mencakup pasangan dummy A/B dan akun unpaired. Release blocker: akses privat tidak sah, crash pada flow inti, kehilangan/duplikasi data yang tidak dapat dipulihkan, unpair gagal mencabut akses, atau secret server bocor. Tidak boleh mengklaim test lulus sebelum dijalankan.

## 12. Open issues dan referensi

1. Rive, ExodusUI dan runtime 3D ditunda. Lisensi dan keterbacaan Gaegu/Gochi Hand perlu diuji; Flutter Widgets merupakan baseline.
2. Supabase SDK, JWKS configuration, Workers runtime/limits, R2, FCM dan Android min/target SDK harus diverifikasi terhadap versi aktual. Belum ada benchmark atau pengujian live.
3. Tentukan kebijakan retensi backup, mekanisme ekspor data, penghapusan media milik pasangan, consent widget dan kebijakan legal privasi sebelum distribusi publik. Retensi 30 hari aktif adalah usulan; bukan jaminan atau nasihat hukum.
4. Komponen validasi gambar/decode dan pembuangan EXIF sisi server perlu dipilih dan diuji terhadap limit CPU Workers. Jika tidak feasible, tambahkan komponen pemrosesan tepercaya atau tunda upload foto.
5. Tetapkan kontrak revocation Realtime yang terbukti, terutama channel lama. Gunakan refetch terotorisasi dan payload minimal jika revocation tidak dapat dijamin.
6. E2EE, daily questions dan dunia virtual adalah backlog, belum memiliki spesifikasi normatif di v1.0.
7. F18 Lokasi langsung (opt-in real-time) telah ditentukan di BR-07/FR-33 dan memerlukan verifikasi kebijakan background location Google Play serta uji baterai/Doze di perangkat Android nyata. Ekspor data tetap flag off. Shared canvas session TTL dan kebijakan reconnect perlu diuji.
8. Pilihan worker upload streaming, Cloudflare R2 (bukan RustFS), staging pilot, Hono/TypeScript, dan limit numerik adalah baseline usulan, bukan keputusan final pengguna.

Referensi dokumentasi untuk implementasi (belum diverifikasi ulang saat penulisan):
- Flutter: https://docs.flutter.dev/
- Supabase RLS: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase API keys: https://supabase.com/docs/guides/api/api-keys
- Cloudflare Workers: https://developers.cloudflare.com/workers/
- Cloudflare R2: https://developers.cloudflare.com/r2/
- Durable Objects: https://developers.cloudflare.com/durable-objects/
- Firebase Cloud Messaging: https://firebase.google.com/docs/cloud-messaging
- Android developer: https://developer.android.com/
