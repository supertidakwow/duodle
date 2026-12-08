# Duodle full pen-fidelity UI pass — design spec

**Date:** 2026-12-08
**Sources of truth:** `duodle.pen` (Pencil JSON, 34 frames, page `03 Screens` + `02 Components`), `PRD-Design-Duodle (1).md` (§6.1 audit fixes supersede pen where pen still shows the old design), `IMPLEMENTATION_CONTRACT.md` (spine/tokens/tests).
**Goal:** every screen matches `duodle.pen` and the design-doc audit, with UX better than both where the two conflict. The user asked for "A and B": fix the composer/auth gaps **and** run a full audit across all frames.

## Non-negotiable constraints (from IMPLEMENTATION_CONTRACT.md)

- Do not restructure `router.dart`, `home_shell.dart`, `nav.dart`, providers, models, or `mock_backend.dart`.
- Only `DuodleTheme` tokens; never invent hex; never `withValues(alpha:)` for status meaning.
- Copy in Bahasa Indonesia; warm, non-judgmental; no read receipts, streaks, or scores.
- Every screen keeps its states: loading / content / empty (max ONE CTA) / error+retry / offline.
- No dead buttons: `onPressed: () {}` forbidden — omit the control instead.
- Flag-gated features render nothing (never a disabled row).
- Touch targets ≥ 48 dp; icons 24 dp in nav, 16–20 dp in metadata; card radius 16, input 12, chip 8; border 1–1.5 dp.
- Pairing codes / error / security text use system monospace, never GochiHand.
- After a session change, `context.go('/')` — the bootstrap guard owns destinations.
- Verification: `flutter analyze` clean; `flutter test` green, including the currently-failing `journal_test.dart`.

## UX decision rule ("best UX" wins conflicts)

Where pen, docs, and current code disagree:

1. **Navigation contract (docs §5) beats pen** — e.g. pen's DS-06 Letters root shows a navbar in a specific position but the contract's ordering wins; pen's DS-01 back arrow follows Android back.
2. **Honest state beats pretty state** — offline/pending copy must never claim "terkirim"; the Google button shows an explicit "belum tersedia" snackbar rather than a silent no-op (it is a visible affordance only until real OAuth exists; removed the moment it lands).
3. **One CTA per affordance** — empty states have exactly one button; populated lists show exactly one Tulis.
4. **Touch-safety beats pixel fidelity** — CTAs never render under the capsule navbar; where pen's 800 dp artboard would collide, the CTA moves inside the body column.
5. **Color is never the only signal** — every selected/pending/failed state pairs icon + text with color.

## Changes by screen

### 1. Auth — DS-01 Onboarding, DS-02 Login, DS-02b Daftar
Files: `lib/features/onboarding/onboarding_screen.dart`, `lib/features/auth/auth_screens.dart`.

- **Onboarding (DS-01):** book + envelope illustration (flat shapes, `DuodleTheme` colors, semantics-excluded), headline "Satu ruang kecil, dua orang di dalamnya." (34 Gochi), value line, primary **Mulai** (→ register), alt row "Sudah punya akun? **Masuk**" (→ login), link "Privasi & data kalian" (→ privacy policy). Slide indicator only if a second slide exists — otherwise removed (doc audit).
- **Login (DS-02):** centered column; title **Masuk** (30 Gochi); labeled Email + Kata sandi fields (label above box, visibility toggle); "Lupa kata sandi?" right-aligned primary link (→ forgot flow); primary **Masuk**; "atau" divider (hairline `$outlineDecorative`); OAuth section "Lanjut dengan" + outlined **Google** pill (height 44, Google G mark in ink, terracotta label 14 bold); secondary **Buat akun baru** (→ register); foot note "Kami tidak pernah menjual data kalian." **No Apple button** (doc audit: MVP Android only).
  - Google tap → SnackBar "Masuk dengan Google belum tersedia di build ini." (honest affordance, not dead).
- **Register (DS-02b):** title **Buat akun** + sub "Dua orang, satu ruang. Mulai dari akunmu."; Nama kamu / Email / Kata sandi fields; primary **Daftar**; "atau" divider; same Google row; secondary "Sudah punya akun? Masuk"; same foot note.
- Auth screens keep loading/disabled states, error text under fields, password visibility toggles, and monospace for nothing (no codes here).

### 2. Compose letter — DS-06a (fixes the failing test)
File: `lib/features/letters/letters_screens.dart` (`ComposeLetterScreen`).

- Header **row**: arrow-left back IconButton (48 dp, tooltip "Kembali") + inline title block ("Tulis surat" 22 Gochi / "Untuk pasanganmu" 12 Gaegu) replacing the stacked header.
- Keep "Untuk kamu," salutation (26 Gochi) and the paper sheet (radius 18, `$outlineDecorative` 1.5) with counter left / "Draf tersimpan otomatis" right at its foot.
- **Kirim surat CTA stays inside the body column** (after the error row) with bottom padding ≥ 20 dp — never under the navbar. Draft autosave (debounce, flush on dispose) unchanged. Sending → `/letters`.

### 3. Letters — DS-06, S · Letters Empty, DS-06b
File: `lib/features/letters/letters_screens.dart`.

- List header: "Surat" 26 Gochi + Tulis pill (unchanged structurally).
- LetterTile to pen spec: 44 dp envelope disc (peach/primary for unread; vanilla/inkMuted read; vanilla/warning pending; vanilla/error failed), title 15 bold, snippet 12, meta 11 bold; **unread meta in primary**; unread border primary 1.5 + fill `blush`; "Baru" chip kept.
- Detail (DS-06b): header row (back + "Surat dari Raka" 22 Gochi + date meta) instead of AppBar; letter paper 18 radius; body 19 Gochi long-form; signature "— name"; foot row: heart + "Tersimpan di ruang kalian" (own letters: honest status). Overflow menu delete unchanged.

### 4. Pairing — DS-03 + expired variants
File: `lib/features/pairing/pairing_screens.dart`.

- Header row: back + "Ajak pasanganmu" / "Masukkan kode" (24 Gochi).
- **Segmented tabs** in a vanilla track (radius 12): "Buat kode" / "Masukkan kode", selected = surface fill + primary text + primary border.
- Create tab: invite card (label "UNDANGAN UNTUK PASANGAN", code 40 Gochi, expiry line in warning color), Salin/Bagikan chips (radius 10), waiting card ("Menghubungkan ruang bersama…"), primary **Masukkan kode** CTA, lock foot note.
- Enter tab: code field (monospace), "Undangan dari" vanilla card (inviter name 24 Gochi + explanation), primary **Terima pairing**, lock foot note.
- Expired/invalid/already-paired/offline states per pen error cards ("Kode ini sudah kedaluwarsa" etc.) with primary **Minta kode baru**.

### 5. Mood sheet — DS-05
File: `lib/features/mood/mood_sheet.dart`.

- PaperSheet: drag handle, "Suasana hari ini" 24 Gochi + 44 dp close button.
- **2-column mood grid** (rows of 2, tiles 72 dp, vanilla, radius 12, icon 24 + label 12 bold); selected tile = primary fill + white icon/text + check glyph.
- Note field (64 dp) labeled "Catatan (opsional)".
- Actions row: **Hapus mood** text-button (error color) left + **Simpan** primary right; dirty-dismiss confirm unchanged; offline keeps "Disimpan" honesty.

### 6. Home — DS-04 + S · Home Offline
File: `lib/features/home/home_screen.dart`.

- Already matches pen structurally; polish: date caption 12 bold, mood card share-status line ("Hanya kamu" / "Belum dibagikan ke <partner>"), letter row icon 22 inline (drop the 40 dp vanilla disc behind it), and keep counter 36 Gochi in primary.
- Offline (S · Home Offline): cached caption "Disimpan HH.mm" next to greeting; pending-letter warning card with retry affordance when outgoing letters are queued. No permanent spinner.

### 7. Us — DS-07
File: `lib/features/us/us_screen.dart`, `us_cover_card.dart`.

- Title "Kita" 30 Gochi; pair card: two 72 dp avatar discs (ink fill, vanilla ring, primary/olive glyph) with name + @handle, divider, "Mulai bersama" row (caption label + date 22 Gochi in primary + outlined **Ubah** chip), "RUANG BERSAMA" group label.
- Setting rows (Kunci aplikasi / Pasangan / Pengaturan & privasi / Bucket List) 56 dp rows, 34 dp vanilla icon disc, chevron; Bucket List subtitle shows progress ("4 dari 12 selesai").

### 8. Settings & profile — DS-08, DS-17, S · Unpair Confirm
Files: `lib/features/settings/settings_screens.dart`, `lib/features/us/settings_screens.dart`, `lib/features/us/profile_screen.dart`.

- Settings header row (back + "Pengaturan & privasi" 24 Gochi); groups NOTIFIKASI / PRIVASI / AKUN with 11 bold caption labels; rows 30 dp discs, toggle 42×24; flag-off "Unduh data" row hidden (contract) — pen's 45% opacity row is replaced by full hiding.
- **Danger Zone card**: error-tinted container (radius 16, error border), "Zona berbahaya" title, consequence copy, actions: secondary **Akhiri ruang** + destructive **Hapus akun**; both keep their existing confirmation dialogs (unpair dialog per S · Unpair Confirm: "Akhiri ruang bersama?" + "…Tindakan ini tidak bisa dibatalkan.").
- Profile (DS-17): hero card (avatar 72 + camera badge 26, name 24 Gochi, @handle, "Bergabung sejak …" vanilla pill), groups AKUN / KEAMANAN rows, version footnote "Duodle 1.0 · dibuat untuk dua orang", **Keluar dari akun** outlined-error button (48 dp) with confirm.

### 9. Memories — DS-09, DS-09b, DS-10, DS-10a, DS-10b
Files: `lib/features/memories/memories_screens.dart`.

- Head: "Kenangan" 30 Gochi + count caption ("38 foto · 6 cerita" computed from data) + 44 dp primary add button.
- Segment chips: Timeline / Kalender (vanilla selected, radius 10).
- **Timeline rail**: 14 dp rail with primary dot per entry; cards surface/outline radius 16; photo entries show cover image 100 dp radius 10; note entries show **honey card** (100 dp, radius 10) with 19 Gochi note text; meta row caption 14 bold + date 11.
- Detail (DS-09b): header row back + "Kenangan" + overflow menu; photo 224 dp radius 18; by-line "Kamu · 5 Desember 2025 · <place>"; caption 28 Gochi; note 14 Gaegu; tag pills (vanilla, radius 99); more-photos thumb row; menu = "Ubah kenangan" / "Hapus kenangan" (error bold), author-only.
- Add memory (DS-10): close + "Tambah kenangan" header; FOTO label row with "n dipilih · maks 10"; preview 190 dp; thumbs row + vanilla "add more" tile; caption field; picker note ("Duodle tidak membaca galeri kalian."); foot Batal + Simpan. Progress/retry row while uploading.
- Source sheet (DS-10a): "Tambah kenangan" title + close; 3 option rows (Kamera / Galeri / Catatan saja) with 38 dp icon discs and privacy note. Bucket List chip removed from the segment (doc audit).
- Camera (DS-10b): ink scrim top bar (close + "Kenangan baru" + flash), hint pill, bottom controls (last photo, flip, 72 dp shutter), caption "Foto hanya tersimpan setelah kalian menekan Simpan…". Permission denial → back to source options.

### 10. Calendar & events — DS-11, DS-11b, DS-11c
File: `lib/features/memories/memories_screens.dart` (calendar section).

- Head: prev/next chevrons + "Desember 2025" 24 Gochi + 40 dp primary add button; segment with Kalender selected.
- **Month card** (surface, radius 16): weekday row (Sen…Min), day grid; today = primary fill + white number + dot; event markers = shape glyphs (◆ primary, ▲ olive, ■ honey); legend row (Anniversary/Mood/Foto/Agenda).
- Agenda list under the card: "Sabtu, 5 Desember" heading + event tiles (34 dp vanilla mark disc, title 13 bold, meta 11, reminder toggle).
- Add event (DS-11b): header row back + "Tambah acara"; fields Judul/Catatan; Tanggal & Waktu chips opening the date-time modal; Pengingat chip; "Pengulangan" label reads "Sekali saja" (doc audit); foot Batal + **Simpan acara**.
- Date-time modal (DS-11c): surface card radius 20; quick chips Hari ini/Besok/Pilih tanggal; embedded mini calendar (bg card, 32 dp day cells); WAKTU chips (17.30/18.30/19.30/20.00 + "Jam bebas"); actions Batal + **Pilih** (fills the form, does not save).

### 11. Bucket list — DS-12
File: `lib/features/us/bucket_list_screen.dart`.

- Header: vanilla 36 dp back circle + "Bucket list" 30 Gochi + progress caption + 44 dp primary add button; **progress track** (vanilla 8 dp bar, primary fill) under the header.
- Items: 24 dp checkbox (primary+check when done, surface+outline when not), title 13 bold, meta "Diusulkan <name>[ · selesai <date>]", overflow icon; **done items = vanilla fill at 72% presence** (implemented as reduced-opacity content colors via tokens, not `withValues` on meaning-bearing color — use vanilla background + muted text).
- Editor sheet unchanged (Tambah impian) but styled to the sheet spec.

### 12. Doodle canvas & gallery — DS-13, DS-14
Files: `lib/features/doodle/doodle_screens.dart`.

- Canvas header row: vanilla 36 dp **Galeri** circle button + back + "Coretan" 24 Gochi.
- Above the canvas: **Sendiri / Kirim chips** (radius 10; selected = vanilla fill + primary border + icon; unselected outlined) — these act as the save-target selector, replacing "the two footer buttons mean different things" ambiguity; note line "Sendiri: tersimpan di galerimu. Kirim: surat untuk <partner>." (Bersama chip only when the flag is on.)
- Toolbar: swatch row (ink/primary/peach/honey/olive/rose, 30 dp circles, selected = check ring) + **Bersihkan** text chip (error); stroke size row: 4 size pips (3/6/10/16) with "Ukuran" label + "6 dp" value caption; undo/redo/eraser in the top vanilla row per pen.
- Footer: **Simpan** (secondary) + **Kirim** (primary) side by side — commit uses the selected chip's mode; draft guard unchanged.
- Gallery (DS-14): head "Galeri coretan" 28 Gochi + count caption + 44 dp primary new button; filter chips Semua/Terkirim/Pribadi (vanilla selected); **white polaroid cards** (radius 14, thumb 112 vanilla, meta "Kamu · 5 Des", status line: success "Terkirim" / muted "Pribadi · kamu" / error "Gagal terkirim" with icon + text).
- Private doodles never appear for the partner (unchanged rule).

### 13. Shared canvas — DS-15, DS-15a (flag-gated)
`sharedCanvas` is default-off: nothing renders. If enabled, implement DS-15a waiting screen + DS-15 connected canvas per pen (olive banner, live avatars, Simpan untuk sendiri / Kirim ke <partner> footer, explicit "unsaved strokes are lost" copy). Out of MVP scope otherwise; no placeholder UI.

### 14. Widget — DS-16 (flag-gated)
`homeWidget` is default-off: nothing renders beyond the existing flag-guarded preview entry. Widget preview screen may adopt DS-16 preview card styling (counter 56 Gochi in primary on surface, privacy tile in ink) when shown.

## Shared component updates (`lib/shared/widgets/`)

- `EmptyState`: icon disc 64 vanilla + primary icon 26, title 16 bold, body 13 (max width 220), single CTA.
- `ConfirmationDialog`: surface radius 16, title 18 bold, body 13, actions right-aligned Batal (text) + Konfirmasi (filled/destructive).
- `DoodleButton`: keeps primary/secondary/text/destructive + loading variants (pen §02); radius 28, padding 14/28, Gaegu bold 16.
- `PaperToggle`: 42×24, radius 12, knob 18.
- New small shared widgets where reused ≥ 2 screens: `IconDisc` (vanilla circle + primary/ink icon), `GroupLabel` (11 bold caption), `SheetHeader` (handle + title + close). Created only if genuinely reused; otherwise kept local to a file.

## Test plan

- Update `test/journal_test.dart` composer steps only if flow wording changes ("Tulis surat pertama" CTA and "Kirim surat" stay the same labels — the layout fix should make the existing tap land; if a finder needs the back arrow semantics, adjust to `byTooltip`).
- Extend `test/screen_layout_test.dart` expectations for: login Google row presence, composer back affordance, mood grid tiles, settings danger zone, bucket progress track.
- All existing tests must pass; `dart analyze` clean (project uses `dart analyze`; run `flutter analyze` too — both must be clean).

## Out of scope (explicit)

- No real Google OAuth backend; no new dependencies; no changes to router/shell/nav/providers/models/backend/pubspec/android/docs.
- No dark mode; no Rive/3D; no redesign of the bottom navbar (it already matches pen).
