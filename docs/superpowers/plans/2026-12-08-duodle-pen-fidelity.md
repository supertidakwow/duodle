# Duodle pen-fidelity UI pass — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Align every Duodle screen with `duodle.pen` + PRD-Design §6.1 audit fixes, with best-UX conflict resolution per the spec.

**Architecture:** Pure UI-layer changes inside the existing spine (router/shell/providers untouched). One task per screen group; shared widgets touched only where reused. Verification gates: `dart analyze` clean + `flutter test` green (note: full analyze takes ~10 min on this host, so analyze/test gates run at milestones, not per task).

**Tech Stack:** Flutter 3.50, Riverpod, GoRouter, existing `DuodleTheme` tokens.

## Global Constraints (from spec, verbatim)

- Do not restructure `router.dart`, `home_shell.dart`, `nav.dart`, providers, models, or `mock_backend.dart`.
- Only `DuodleTheme` tokens; never invent hex; never `withValues(alpha:)` for status meaning.
- Copy in Bahasa Indonesia; warm, non-judgmental; no read receipts, streaks, or scores.
- Every screen keeps loading / content / empty (ONE CTA) / error+retry / offline states.
- No dead buttons: omit controls instead of `onPressed: () {}`.
- Flag-gated features render nothing.
- Touch targets ≥ 48 dp; icons 24 dp nav, 16–20 metadata; card radius 16, input 12, chip 8; border 1–1.5.
- Pairing codes / error / security text: system monospace (`DuodleTheme.fontMono`).
- Session changes → `context.go('/')`; guard owns destinations.
- Do not touch `pubspec.yaml`, `android/`, or the docs.

---

### Task 1: Compose letter (DS-06a) — fixes failing journal_test
- Modify: `lib/features/letters/letters_screens.dart` (`ComposeLetterScreen` build)
- Header row: back IconButton (tooltip 'Kembali') + inline title block ("Tulis surat" h1 size 22 Gochi + "Untuk pasanganmu" caption). CTA remains in body column. Verify journal_test green.

### Task 2: Auth screens (DS-01/02/02b) — Google row
- Modify: `lib/features/auth/auth_screens.dart`, `lib/features/onboarding/onboarding_screen.dart`
- Login/Register: "atau" divider + "Lanjut dengan" + outlined Google pill (height 44) → SnackBar "Masuk dengan Google belum tersedia di build ini." No Apple. Onboarding per DS-01 (Mulai / Masuk alt row / Privasi link).

### Task 3: Letters list + detail polish (DS-06/06b)
- Modify: `lib/features/letters/letters_screens.dart`
- Unread meta primary; detail header row back+title block instead of AppBar title.

### Task 4: Mood sheet (DS-05)
- Modify: `lib/features/mood/mood_sheet.dart`
- 2-col grid tiles 72dp (selected primary + check), title 24 Gochi + 44dp close, actions Hapus/Simpan row.

### Task 5: Pairing (DS-03)
- Modify: `lib/features/pairing/pairing_screens.dart`
- Segmented tabs, invite card 40 Gochi code, Salin/Bagikan chips, waiting card, error cards, foot notes.

### Task 6: Us screen (DS-07)
- Modify: `lib/features/us/us_screen.dart`, `us_cover_card.dart`
- 72dp avatar discs + @handles, Mulai bersama row + Ubah chip, RUANG BERSAMA group rows w/ progress.

### Task 7: Settings + Profile (DS-08/DS-17)
- Modify: `lib/features/settings/settings_screens.dart`, `lib/features/us/settings_screens.dart`, `lib/features/us/profile_screen.dart`
- Grouped rows + Danger Zone card + profile hero + Keluar button.

### Task 8: Memories (DS-09/09b/10/10a/10b)
- Modify: `lib/features/memories/memories_screens.dart`
- Timeline rail + honey note cards, head count, detail header/menu, add editor, source sheet.

### Task 9: Calendar (DS-11/11b/11c)
- Modify: `lib/features/memories/memories_screens.dart`
- Month card + markers/legend, agenda tiles, add-event chips, date-time modal.

### Task 10: Bucket list (DS-12)
- Modify: `lib/features/us/bucket_list_screen.dart`
- Progress track, done = vanilla fill + muted text, vanilla back circle.

### Task 11: Doodle canvas + gallery (DS-13/14)
- Modify: `lib/features/doodle/doodle_screens.dart`
- Galeri circle btn, Sendiri/Kirim chips, swatches + stroke sizes, gallery filter + white cards + status lines.

### Task 12: Final verification
- `dart analyze` clean; `flutter test` all green; commit remaining work.
