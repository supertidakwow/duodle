# Duodle | Software Requirements Specification

**Versi:** 0.1 · Draft baseline  
**Platform:** Flutter Android  
**Dokumen terkait:** [PRD-Duodle.md](PRD-Duodle.md)  
**Konvensi:** “Harus” adalah requirement normatif; “usulan” adalah baseline yang perlu dikonfirmasi. F01–F17 merujuk PRD. Semua spesifikasi merupakan rancangan, bukan sistem yang sudah diimplementasikan.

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
| Mobile | Flutter, Dart, ExodusUI (conditional), Doodle Icons, Riverpod, GoRouter |
| Native | Kotlin, Android Photo Picker, home_widget/Glance atau AppWidgetProvider |
| Local | Drift/SQLite untuk cache metadata dan outbox lokal; secure storage untuk session |
| API | Cloudflare Workers + Hono/TypeScript; HTTP JSON dan streaming media |
| Auth | Supabase Auth; email/password baseline, OAuth tidak wajib |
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
| FR-02 | User harus dapat membuat undangan berumur pendek, sekali pakai, menyimpan digest kode alih-alih plaintext bila menggunakan lookup yang sesuai, dan dapat membatalkannya. | Usulan kode acak 8 karakter, TTL 15 menit; expired/revoked/reused ditolak, rate limit berlaku |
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
| FR-14 | Sistem harus menampilkan foto dan thumbnail hanya kepada anggota ruang aktif, menggunakan pagination. | User pasangan lain dan guest tidak bisa membaca objek meskipun mengetahui object key |
| FR-15 | Pengunggah harus dapat menghapus foto dan turunannya; record tersembunyi segera setelah delete diterima. | Penghapusan R2 diretry; metadata tidak lagi menyajikan objek yang ditandai deleted |
| FR-16 | Member harus dapat CRUD agenda bersama dengan timezone, tanggal/jam, judul, dan reminder opsional. | Agenda all-day menggunakan tanggal; agenda waktu menggunakan instant dan timezone; update konflik terdeteksi |
| FR-17 | Member harus dapat CRUD dan menandai status bucket list bersama. | Kedua perangkat melihat status terbaru; stale write menghasilkan conflict dan refresh |

### 3.4 Doodle dan Android (F11–F13)

| ID | Requirement | Acceptance / verifikasi |
|---|---|---|
| FR-18 | Kanvas harus mendukung stroke, warna, brush size, eraser, undo/redo lokal dan preview. | CustomPainter menghasilkan garis proporsional pada viewport berbeda; eraser dan undo tidak merusak stroke lain |
| FR-19 | User harus dapat menyimpan dan mengirim doodle; sistem menyimpan snapshot dan stroke yang diperlukan. | Doodle dapat dibuka kembali; operasi ulang tidak membuat duplikasi; gambar ekspor dibatasi seperti media |
| FR-20 | Fitur stretch harus mendukung room realtime per couple dan canvas aktif, dengan WebSocket yang diotorisasi. | Dua anggota dapat berbagi stroke; koneksi akun ketiga ditolak; reconnect mengambil snapshot dan replay event |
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
| `profiles` | `id` PK FK auth.users, display_name, avatar_key (opsional), timezone |
| `couples` | id, state, relationship_start_date, timezone, revoked_at, purge_at, version |
| `couple_members` | couple_id, user_id, slot (1/2), membership_state, joined_at; PK(couple_id,user_id), unique active slot per couple dan partial unique user untuk pending/active |
| `pairing_invites` | id, couple_id, creator_id, token_digest unique, expires_at, consumed_at, revoked_at; tidak readable umum |
| `moods` | id, couple_id, author_id, local_date, mood_code, note, version; unique(couple_id,author_id,local_date) |
| `letters` | id, couple_id, sender_id, body, deleted_at; immutable setelah dikirim kecuali delete |
| `media_objects` | id, couple_id, owner_id, object_key unique, thumbnail_key, mime_type, size_bytes, status, upload_expires_at, deleted_at |
| `memories` | id, couple_id, author_id, media_id, caption, memory_date, version, deleted_at |
| `calendar_events` | id, couple_id, author_id, title, all_day, local_date atau starts_at/ends_at, timezone, reminder_at, version |
| `bucket_items` | id, couple_id, author_id, title, completed_at, completed_by, version |
| `doodles` | id, couple_id, author_id, media_id, mode, revision, status, deleted_at |
| `doodle_strokes` | id, couple_id, doodle_id, author_id, seq, tool, color, width, points_json, deleted_at; unique(doodle_id,seq) jika kolaboratif |
| `device_tokens` | id, user_id, token unique, platform, enabled, last_seen_at; akses server dan pemilik terbatas |
| `notification_preferences` | user_id, category, enabled; PK(user_id,category) |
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
| DELETE `/letters/:id` | Hapus surat sendiri | → 204 |
| POST `/media/uploads` | Reservasi upload | purpose, mime, size → media_id, upload_path |
| PUT `/media/:id/content` | Upload streaming | raw image → status |
| POST `/media/:id/complete` | Verifikasi dan finalize | → ready/processing/failed |
| GET `/media/:id/content` | Baca file privat | → bytes (private/no-store) |
| GET `/media/:id/thumbnail` | Baca thumbnail privat | → bytes (private/no-store) |
| DELETE `/media/:id` | Hapus media milik sendiri | → 204 |
| GET/POST `/memories` | Timeline/buat | media_id, caption, memory_date → memory |
| PATCH/DELETE `/memories/:id` | Ubah caption/hapus | version → updated/204 |
| GET/POST `/calendar/events` | Daftar/buat | title, date/time, timezone → event |
| PATCH/DELETE `/calendar/events/:id` | Edit/hapus agenda | version → updated/204 |
| GET/POST `/bucket-items` | Daftar/buat item | title → item |
| PATCH/DELETE `/bucket-items/:id` | Ubah/hapus item | title/status/version → updated/204 |
| GET/POST `/doodles` | Galeri/buat doodle | mode, media_id → doodle |
| GET `/doodles/:id` | Ambil snapshot/stroke | → revision, strokes, media |
| POST `/doodles/:id/strokes` | Persist batch stroke | strokes, revision → new revision |
| DELETE `/doodles/:id` | Hapus doodle yang diizinkan | → 204 |
| POST `/doodles/:id/socket-ticket` | Tiket realtime stretch | → short-lived one-time ticket |
| GET `/doodles/:id/ws` | Upgrade WebSocket stretch | ticket → authenticated socket |
| PUT/DELETE `/devices/:id` | Register/unregister FCM token | token/platform → 200/204 |
| PATCH `/notification-preferences` | Ubah preferensi | category flags → preferences |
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

1. Flutter memilih foto melalui Android Photo Picker, mengompresi, dan menghapus EXIF lokasi; UI menampilkan preview.
2. Worker mengotorisasi membership dan membuat `media_objects` pending dengan UUID serta object key server-generated. Contoh `couples/{couple_id}/media/{media_id}/original.webp`.
3. Client PUT bytes ke Worker; Worker mengecek token, ownership, masa upload, batas byte dan tipe; stream ke R2 menggunakan binding privat. Jangan membuat bucket publik atau menyimpan access key di APK.
4. Worker memeriksa ukuran aktual, signature file dan decode/dimensi melalui komponen validasi yang sesuai sebelum menjadikan status ready. Metadata EXIF harus dibuang melalui proses decode/re-encode yang diverifikasi; apabila validasi server tidak tersedia, jangan klaim penghapusan EXIF terjamin. Thumbnail diperlakukan seperti objek privat dan harus tervalidasi.
5. Finalize metadata dan event outbox; hanya objek ready yang bisa dipasang pada memory. Bila gagal, client retry atau job cleanup menghapus objek orphan/pending setelah 24 jam (usulan). Tidak ada transaksi tunggal antara R2 dan DB.
6. GET media selalu memeriksa membership dan status ready sebelum membaca R2; kirim `Cache-Control: private, no-store`. CDN public cache dimatikan untuk rute media. Local app cache harus mengikuti NFR-04. Presigned URL adalah opsi masa depan, bukan jalur default.

### 7.3 Notifikasi

Setiap mutation yang relevan menulis event outbox dalam transaksi DB. Dispatcher memproses event, memeriksa membership terkini dan preferensi, lalu menggunakan FCM HTTP v1 dengan kredensial server. Retry dengan backoff dan dead-letter/failure state. FCM bersifat best effort dan dapat mengirim duplikat; client dedupe berdasarkan event_id. Jangan mengirim body surat, mood, foto atau kode undangan. Payload memuat event_id, tipe generik, dan opaque reference untuk deep link yang diotorisasi ulang. FCM token invalid dihapus.

### 7.4 Doodle realtime (stretch)

- Stroke memiliki `stroke_id`, `author_id` dari server, tool, color, width ternormalisasi, array koordinat `[x,y]` dalam rentang 0..1, dan aspect ratio kanvas yang konsisten.
- Client menggambar lokal tanpa menunggu jaringan, melakukan batching 50–100 ms (usulan), dan menyimpan completed stroke. Maksimal awal 1.024 titik per stroke/batch yang divalidasi; pecah stroke panjang. Server membatasi ukuran dan frekuensi pesan.
- Worker mengeluarkan tiket sekali pakai, TTL usulan 60 detik, terikat user/couple/canvas. Jangan taruh access token jangka panjang di URL; redaksi tiket dari log. Durable Object memvalidasi tiket dan membership; satu room per couple aktif dapat mengelola canvas id.
- Durable Object memberi sequence monotonik per canvas, melakukan deduplikasi stroke_id, dan menyiarkan event. Snapshot/replay digunakan saat reconnect. Completed stroke harus durable sebelum status saved dikirim; retry DB memakai outbox/kompensasi. Undo direpresentasikan sebagai tombstone pada stroke milik sendiri. Eraser menggunakan stroke/mask dengan urutan server deterministik.
- Cek ulang membership ketika reconnect dan berkala (target ≤ 30 detik) serta sebelum commit. Event unpair menutup socket. Jika validasi gagal, fail closed; tidak ada akses room lama setelah revocation window.

### 7.5 Offline dan konflik

Drift menyimpan cache per user, room ID, revisi, dan pending operation. UI optimistic dengan status pending. Retry transient network/429/503, hormati Retry-After, batasi attempt lalu tampilkan retry manual. Surat menggunakan append/idempotency; mood upsert versi terbaru secara server-authoritative (bukan jam perangkat); agenda/bucket memakai version compare-and-set; canvas memakai seq dan stroke UUID. Saat reconnect, cek session dan status pairing sebelum replay, buang outbox room revoked, lalu refresh daftar. Untuk MVP, cache konten privat hanya metadata minimal; penyimpanan surat/foto offline penuh bukan syarat.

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
| Mood | Member aktif | Own | Own |
| Media/memories | Member aktif dan ready | Own di ruang aktif | Owner/author |
| Calendar/bucket | Member aktif | Member aktif | Member aktif + version |
| Doodle/stroke | Member aktif | Member sebagai author sendiri | Own atau aturan kolaborasi yang disepakati |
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

T13–T14 wajib jika fitur stretch dirilis. Test RLS, mutation dan media harus mencakup pasangan dummy A/B dan akun unpaired. Release blocker: akses privat tidak sah, crash pada flow inti, kehilangan/duplikasi data yang tidak dapat dipulihkan, unpair gagal mencabut akses, atau secret server bocor. Tidak boleh mengklaim test lulus sebelum dijalankan.

## 12. Open issues dan referensi

1. Identitas, dukungan Flutter Android, lisensi dan API ExodusUI belum diverifikasi. Spike minggu 1, fallback Flutter widgets.
2. Supabase SDK, JWKS configuration, Workers runtime/limits, R2, FCM dan Android min/target SDK harus diverifikasi terhadap versi aktual. Belum ada benchmark atau pengujian live.
3. Tentukan kebijakan retensi backup, mekanisme ekspor data, penghapusan media milik pasangan, consent widget dan kebijakan legal privasi sebelum distribusi publik. Retensi 30 hari aktif adalah usulan; bukan jaminan atau nasihat hukum.
4. Komponen validasi gambar/decode dan pembuangan EXIF sisi server perlu dipilih dan diuji terhadap limit CPU Workers. Jika tidak feasible, tambahkan komponen pemrosesan tepercaya atau tunda upload foto.
5. Tetapkan kontrak revocation Realtime yang terbukti, terutama channel lama. Gunakan refetch terotorisasi dan payload minimal jika revocation tidak dapat dijamin.
6. E2EE, daily questions dan dunia virtual adalah backlog, belum memiliki spesifikasi normatif di v1.0.
7. Pilihan worker upload streaming, Cloudflare R2 (bukan RustFS), staging pilot, Hono/TypeScript, dan limit numerik adalah baseline usulan, bukan keputusan final pengguna.

Referensi dokumentasi untuk implementasi (belum diverifikasi ulang saat penulisan):
- Flutter: https://docs.flutter.dev/
- Supabase RLS: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase API keys: https://supabase.com/docs/guides/api/api-keys
- Cloudflare Workers: https://developers.cloudflare.com/workers/
- Cloudflare R2: https://developers.cloudflare.com/r2/
- Durable Objects: https://developers.cloudflare.com/durable-objects/
- Firebase Cloud Messaging: https://firebase.google.com/docs/cloud-messaging
- Android developer: https://developer.android.com/
