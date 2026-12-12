import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/confirmation_dialog.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/partner_required.dart';
import 'letters_provider.dart';

/// SC-12 / DS-06 + S · Letters Empty (P0): letter list with direction labels
/// (`Dari <name>` / `Untuk <name>`), preview, timestamp and pending/failed
/// states carried by icon + text, never color alone. Unread is a local-only
/// marker — no read receipt is ever sent to the sender (FR-09/FR-10).
///
/// This is a tab root: no back arrow in the header (NAV-02 — Android back
/// from a non-home root goes to Beranda via the shell/router). Exactly ONE
/// "Tulis" CTA is visible at a time: the header pill on the populated list,
/// the single empty-state CTA when there are no letters (S · Letters Empty).
class LettersScreen extends ConsumerWidget {
  const LettersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final letters = ref.watch(lettersProvider);
    final user = session.user;
    final partnerName = session.couple?.partnerName;
    final isEmpty = letters.isEmpty;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header: title + ONE "Tulis" pill (hidden while the empty
            // state shows its own single CTA — no duplicate CTAs).
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.s,
              ),
              child: Row(
                children: [
                  Expanded(child: Text('Surat', style: DuodleTheme.h1)),
                  if (!isEmpty)
                    FilledButton.icon(
                      onPressed: () => context.push('/letters/new'),
                      style: FilledButton.styleFrom(
                        backgroundColor: DuodleTheme.primary,
                        foregroundColor: DuodleTheme.onPrimary,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: DuodleTheme.l,
                          vertical: DuodleTheme.s,
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Tulis'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: isEmpty
                  ? EmptyState(
                      icon: Icons.edit_outlined,
                      title: 'Belum ada surat',
                      message: 'Tulis sesuatu untuk pasanganmu.',
                      ctaLabel: 'Tulis surat pertama',
                      onCta: () => context.push('/letters/new'),
                    )
                  : ListView.separated(
                      // Newest first (lettersOf already sorts createdAt desc).
                      padding: const EdgeInsets.fromLTRB(
                        DuodleTheme.pageMargin,
                        0,
                        DuodleTheme.pageMargin,
                        104,
                      ),
                      itemCount: letters.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: DuodleTheme.m),
                      itemBuilder: (context, i) {
                        final letter = letters[i];
                        final isMine = letter.senderId == user?.id;
                        // Unread is a local-only marker (no receipts).
                        final unread = !isMine && !letter.read;
                        return LetterTile(
                          letter: letter,
                          isMine: isMine,
                          unread: unread,
                          partnerName: partnerName,
                          onTap: () {
                            if (unread) {
                              ref
                                  .read(lettersProvider.notifier)
                                  .markRead(letter.id);
                            }
                            context.push('/letters/${letter.id}');
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// PRD-Design §7 LetterTile variants: unread, read, pending, failed.
/// Every state pairs an icon with a text label so meaning never relies on
/// color alone (DG-06).
class LetterTile extends StatelessWidget {
  const LetterTile({
    super.key,
    required this.letter,
    required this.isMine,
    required this.unread,
    this.partnerName,
    this.onTap,
  });

  final Letter letter;
  final bool isMine;
  final bool unread;

  /// Recipient name for outgoing letters (`Untuk <name>`).
  final String? partnerName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final failed = letter.status == LetterStatus.failed;
    final pending = letter.status == LetterStatus.pending;

    // Variant visuals (icon + border + fill), all theme tokens.
    final (IconData icon, Color discColor, Color iconColor) = failed
        ? (Icons.error_outline, DuodleTheme.vanilla, DuodleTheme.error)
        : pending
        ? (Icons.schedule_outlined, DuodleTheme.vanilla, DuodleTheme.warning)
        : unread
        ? (
            Icons.mark_email_unread_outlined,
            DuodleTheme.peach,
            DuodleTheme.primary,
          )
        : (Icons.mail_outline_rounded, DuodleTheme.vanilla, DuodleTheme.primary);

    final borderColor = unread
        ? DuodleTheme.primary
        : DuodleTheme.outlineDecorative;
    final fill = unread ? DuodleTheme.blush : DuodleTheme.surface;

    // Direction label per SC-12: "Dari <name>" / "Untuk <name>".
    final title = isMine
        ? 'Untuk ${partnerName ?? 'pasanganmu'}'
        : 'Dari ${letter.senderName}';
    final preview = failed
        ? 'Belum terkirim. Coba lagi.'
        : pending
        ? 'Tersimpan di perangkat, menunggu koneksi.'
        : letter.body;

    return Material(
      color: fill,
      borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(DuodleTheme.l),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
            border: Border.all(
              color: borderColor,
              width: unread ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: discColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: DuodleTheme.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DuodleTheme.listTitle.copyWith(
                              fontSize: 15,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: DuodleTheme.primary,
                              borderRadius: BorderRadius.circular(
                                DuodleTheme.chipRadius,
                              ),
                            ),
                            child: const Text(
                              'Baru',
                              style: TextStyle(
                                color: DuodleTheme.onPrimary,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DuodleTheme.listSubtitle.copyWith(fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat('EEE, d MMM · HH.mm', 'id')
                          .format(letter.createdAt),
                      style: DuodleTheme.listSubtitle.copyWith(
                        fontSize: 11,
                        // Pen DS-06: unread tile meta reads in primary.
                        color: unread ? DuodleTheme.primary : null,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    // Pending/failed status: icon + text, never color alone.
                    if (pending || failed) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            pending
                                ? Icons.wifi_off_outlined
                                : Icons.error_outline,
                            size: 14,
                            color: pending
                                ? DuodleTheme.warning
                                : DuodleTheme.error,
                          ),
                          const SizedBox(width: DuodleTheme.xs),
                          Text(
                            pending
                                ? 'Barusan · menunggu koneksi'
                                : 'Gagal terkirim · coba lagi',
                            style: DuodleTheme.listSubtitle.copyWith(
                              fontSize: 11,
                              color: pending
                                  ? DuodleTheme.warning
                                  : DuodleTheme.error,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// SC-14 / DS-06b (P0): letter detail on a paper sheet — sender, time,
/// long-form Gaegu body and an honest status footnote for own letters.
/// Author delete lives in the overflow menu (⋮ → "Hapus surat") with a
/// confirmation, never a bare trash icon. This surface is outside the shell:
/// Back only, no navbar (NAV-10).
class LetterDetailScreen extends ConsumerWidget {
  const LetterDetailScreen({super.key, required this.letterId});

  final String letterId;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String letterId,
  ) async {
    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Hapus surat?',
      message:
          'Surat yang dihapus tidak dapat dikembalikan dan akan hilang dari '
          'ruang kalian.',
      confirmLabel: 'Hapus',
      variant: ConfirmationVariant.destructive,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(lettersProvider.notifier).delete(letterId);
    if (context.mounted) {
      // Delete → back to origin, falling back to the list (SC-14).
      popOrGo(context, '/letters');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final letters = ref.watch(lettersProvider);
    final user = session.user;
    final letter = letters.where((l) => l.id == letterId).firstOrNull;

    // Missing/deleted letter: generic empty state with ONE "Kembali" action.
    if (letter == null) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          title: const Text('Surat'),
        ),
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.mail_outline_rounded,
                  size: 48,
                  color: DuodleTheme.peach,
                ),
                const SizedBox(height: DuodleTheme.l),
                Text('Surat tidak ditemukan', style: DuodleTheme.h2),
                const SizedBox(height: DuodleTheme.s),
                Text(
                  'Surat mungkin sudah dihapus.',
                  style: DuodleTheme.body.copyWith(
                    color: DuodleTheme.inkMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: DuodleTheme.xl),
                DoodleButton(
                  label: 'Kembali',
                  variant: DoodleButtonVariant.secondary,
                  onPressed: () => popOrGo(context, '/letters'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isMine = letter.senderId == user?.id;
    final (IconData statusIcon, String statusText, Color statusColor) =
        letter.status == LetterStatus.sent
        ? (
            Icons.check_circle_outline,
            'Tersimpan di ruang kalian',
            DuodleTheme.inkMuted,
          )
        : letter.status == LetterStatus.pending
        ? (
            Icons.schedule_outlined,
            'Menunggu koneksi…',
            DuodleTheme.warning,
          )
        : (
            Icons.error_outline,
            'Gagal terkirim',
            DuodleTheme.error,
          );

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      // DS-06b header row: back arrow + inline title block ("Surat dari Raka"
      // 22 Gochi + date meta), no AppBar chrome.
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.s,
                DuodleTheme.s,
                DuodleTheme.pageMargin,
                DuodleTheme.s,
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Kembali',
                    onPressed: () => popOrGo(context, '/letters'),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 22,
                      color: DuodleTheme.ink,
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMine ? 'Suratmu' : 'Surat dari ${letter.senderName}',
                          style: DuodleTheme.h1.copyWith(fontSize: 22),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          DateFormat('EEEE, d MMM · HH.mm', 'id')
                              .format(letter.createdAt),
                          style: DuodleTheme.listSubtitle.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Author delete via overflow menu, not a bare trash icon.
                  if (isMine)
                    PopupMenuButton<String>(
                      tooltip: 'Opsi surat',
                      icon: const Icon(Icons.more_vert, color: DuodleTheme.ink),
                      color: DuodleTheme.surface,
                      onSelected: (value) {
                        if (value == 'delete') {
                          _confirmDelete(context, ref, letter.id);
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: DuodleTheme.error,
                              ),
                              SizedBox(width: DuodleTheme.s),
                              Text('Hapus surat'),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            // Paper sheet with the long-form body.
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  0,
                  DuodleTheme.pageMargin,
                  DuodleTheme.l,
                ),
                child: Container(
                  width: double.infinity,
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.sizeOf(context).height * 0.48,
                  ),
                  padding: const EdgeInsets.all(DuodleTheme.xl),
                  decoration: BoxDecoration(
                    color: DuodleTheme.surface,
                    borderRadius: BorderRadius.circular(
                      DuodleTheme.cardRadius,
                    ),
                    border: Border.all(
                      color: DuodleTheme.outlineDecorative,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Untuk kamu,',
                        style: TextStyle(
                          fontFamily: DuodleTheme.fontDisplay,
                          fontSize: 26,
                          color: DuodleTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 20),
                      SelectableText(
                        letter.body,
                        // Long-form body: Gaegu 16/26 with a little air.
                        style: DuodleTheme.body.copyWith(height: 1.7),
                      ),
                      if (!isMine) ...[
                        const SizedBox(height: 28),
                        Text(
                          '— ${letter.senderName}',
                          style: TextStyle(
                            fontFamily: DuodleTheme.fontDisplay,
                            fontSize: 22,
                            color: DuodleTheme.ink,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            // Status footnote — own letters only, honest wording per
            // DS-06b ("Tersimpan di ruang kalian", never "auto-saved to
            // Kenangan"). Icon + text, never color alone.
            if (isMine)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  0,
                  DuodleTheme.pageMargin,
                  DuodleTheme.l,
                ),
                child: Row(
                  children: [
                    Icon(statusIcon, size: 16, color: statusColor),
                    const SizedBox(width: DuodleTheme.xs),
                    Expanded(
                      child: Text(
                        statusText,
                        style: DuodleTheme.listSubtitle.copyWith(
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// SC-13 (P0) rebuilt to `DS-06a Compose Letter`: AppBar-less page with a
/// display title, a fixed "Untuk kamu," salutation, one large paper sheet
/// holding the full-height letter field, the character counter and the
/// autosave note at the sheet's bottom, and ONE full-width terracotta
/// "Kirim surat" CTA pinned above the safe-area bottom.
///
/// Draft autosave (NAV-05): every edit is debounced (~400 ms) into
/// [ComposeLetterScreen.draft], a session-scoped in-memory field; the draft
/// is restored on init and flushed on dispose, so leaving the screen never
/// loses text and no discard dialog is needed. The draft is cleared only
/// when the letter is actually sent or queued.
class ComposeLetterScreen extends ConsumerStatefulWidget {
  const ComposeLetterScreen({super.key, this.fallback});

  /// Origin path for external entry (e.g. `/home`); cancel/back uses
  /// `popOrGo(context, fallback ?? '/letters')`.
  final String? fallback;

  /// Session-scoped autosaved draft text. Persists until sent or queued,
  /// surviving navigation without touching the backend.
  static String draft = '';

  @override
  ConsumerState<ComposeLetterScreen> createState() =>
      _ComposeLetterScreenState();
}

class _ComposeLetterScreenState extends ConsumerState<ComposeLetterScreen> {
  static const int _maxChars = 5000;

  late final TextEditingController _controller = TextEditingController(
    text: ComposeLetterScreen.draft,
  );
  Timer? _debounce;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    // Flush any keystroke still inside the debounce window so "Draft
    // tersimpan otomatis" is always true.
    _debounce?.cancel();
    ComposeLetterScreen.draft = _controller.text;
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      ComposeLetterScreen.draft = value;
    });
    setState(() {
      if (_error != null && value.trim().isNotEmpty) _error = null;
    });
  }

  Future<void> _send() async {
    if (_sending) return;
    final body = _controller.text.trim();
    if (body.isEmpty) {
      setState(() => _error = 'Surat tidak boleh kosong.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    // FR-10: the notifier dedups retries on the same operation UUID.
    final result = await ref.read(lettersProvider.notifier).send(body);
    if (!mounted) return;
    setState(() => _sending = false);
    switch (result.status) {
      case LetterStatus.sent:
        // Registry rule: land on /letters so the status is visible.
        ComposeLetterScreen.draft = '';
        context.go('/letters');
      case LetterStatus.pending:
        // Queued locally — the draft is consumed, the status shows in the
        // list ("Tersimpan di perangkat, menunggu koneksi").
        ComposeLetterScreen.draft = '';
        context.go('/letters');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message ?? 'Menunggu koneksi.'),
          ),
        );
      case LetterStatus.failed:
        // Keep the draft so the author can retry the same content.
        setState(
          () => _error = result.message ?? 'Gagal mengirim. Coba lagi.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Composing needs the partner: gate before any draft state is touched.
    final session = ref.watch(sessionProvider);
    if (session.user == null || session.couple == null || !session.isPaired) {
      return const PartnerRequiredScreen();
    }
    return PopScope<Object?>(
      // Drafts autosave, so leaving never loses text — no discard dialog.
      // Back/cancel still honors the external-entry fallback (NAV-03).
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        popOrGo(context, widget.fallback ?? '/letters');
      },
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        body: SafeArea(
          child: Column(
            children: [
              // Header row per DS-06a: arrow-left back + inline title block.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.s,
                  DuodleTheme.s,
                  DuodleTheme.pageMargin,
                  DuodleTheme.xs,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',
                      onPressed: () =>
                          popOrGo(context, widget.fallback ?? '/letters'),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        size: 22,
                        color: DuodleTheme.ink,
                      ),
                    ),
                    const SizedBox(width: DuodleTheme.s),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tulis surat',
                            style: DuodleTheme.h1.copyWith(fontSize: 22),
                          ),
                          Text(
                            'Untuk pasanganmu',
                            style: DuodleTheme.listSubtitle,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.s,
                  DuodleTheme.pageMargin,
                  DuodleTheme.s,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Untuk kamu,',
                    style: TextStyle(
                      fontFamily: DuodleTheme.fontDisplay,
                      fontSize: 26,
                      color: DuodleTheme.ink,
                    ),
                  ),
                ),
              ),
              // The paper sheet fills the middle of the screen.
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DuodleTheme.pageMargin,
                    0,
                    DuodleTheme.pageMargin,
                    DuodleTheme.m,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: DuodleTheme.surface,
                      borderRadius: BorderRadius.circular(
                        DuodleTheme.cardRadius,
                      ),
                      border: Border.all(
                        color: DuodleTheme.outlineDecorative,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            autofocus: true,
                            maxLength: _maxChars,
                            keyboardType: TextInputType.multiline,
                            style: DuodleTheme.body.copyWith(height: 26 / 16),
                            onChanged: _onChanged,
                            decoration: InputDecoration(
                              hintText: 'Hari ini aku pengen bilang…',
                              hintStyle: DuodleTheme.body.copyWith(
                                color: DuodleTheme.inkMuted,
                              ),
                              counterText: '',
                              filled: false,
                              isDense: false,
                              contentPadding: const EdgeInsets.all(
                                DuodleTheme.l,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                        // Counter bottom-left, autosave note bottom-right.
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            DuodleTheme.l,
                            0,
                            DuodleTheme.l,
                            DuodleTheme.m,
                          ),
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${_controller.text.length} / $_maxChars',
                                  style: DuodleTheme.caption,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const Spacer(),
                              Flexible(
                                child: Text(
                                  'Draft tersimpan otomatis',
                                  style: DuodleTheme.caption,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Inline error: icon + text, never color alone.
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DuodleTheme.pageMargin,
                    0,
                    DuodleTheme.pageMargin,
                    DuodleTheme.s,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 16,
                        color: DuodleTheme.error,
                      ),
                      const SizedBox(width: DuodleTheme.xs),
                      Expanded(
                        child: Text(
                          _error!,
                          style: DuodleTheme.caption.copyWith(
                            color: DuodleTheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              // ONE full-width terracotta CTA, ≥48 dp, above the safe area.
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DuodleTheme.pageMargin,
                  DuodleTheme.xs,
                  DuodleTheme.pageMargin,
                  DuodleTheme.m,
                ),
                child: FilledButton(
                  onPressed: _sending ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: DuodleTheme.primary,
                    foregroundColor: DuodleTheme.onPrimary,
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                    textStyle: DuodleTheme.button,
                  ),
                  child: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: DuodleTheme.onPrimary,
                          ),
                        )
                      : const Text('Kirim surat'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
