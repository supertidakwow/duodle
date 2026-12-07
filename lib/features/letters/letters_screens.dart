import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/empty_state.dart';
import 'letters_provider.dart';

/// DS-06 Letters / F05 (P0): letter list with envelope discs, sender title,
/// preview and timestamp. Unread, pending and failed are distinguished by
/// icon + label, never color alone. No read-receipt pressure on the sender.
class LettersScreen extends ConsumerWidget {
  const LettersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final letters = ref.watch(lettersProvider);
    final user = session.user;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Header: back + title + Tulis pill (DS-06).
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
                    onPressed: () => context.go('/home'),
                    icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
                  ),
                  Expanded(
                    child: Text('Surat', style: DuodleTheme.h1),
                  ),
                  FilledButton.icon(
                    onPressed: () => context.push('/letters/compose'),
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
              child: letters.isEmpty
                  ? EmptyState(
                      icon: Icons.mail_outline_rounded,
                      title: 'Belum ada surat',
                      message: 'Tulis sesuatu untuk pasanganmu.',
                      ctaLabel: 'Tulis surat',
                      onCta: () => context.push('/letters/compose'),
                    )
                  : ListView.separated(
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
                        final unread = !isMine && !letter.read;
                        return LetterTile(
                          letter: letter,
                          isMine: isMine,
                          unread: unread,
                          onTap: () async {
                            if (unread) {
                              ref
                                  .read(lettersProvider.notifier)
                                  .markRead(letter.id);
                            }
                            await context.push('/letters/${letter.id}');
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

/// LetterTile variants: unread (highlighted border), read, pending, failed.
class LetterTile extends StatelessWidget {
  const LetterTile({
    super.key,
    required this.letter,
    required this.isMine,
    required this.unread,
    this.onTap,
  });

  final Letter letter;
  final bool isMine;
  final bool unread;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final failed = letter.status == LetterStatus.failed;
    final pending = letter.status == LetterStatus.pending;

    // Variant visuals (icon + border + fill), all theme tokens.
    final (IconData icon, Color discColor, Color iconColor) = failed
        ? (Icons.priority_high_rounded, DuodleTheme.vanilla, DuodleTheme.error)
        : pending
        ? (Icons.schedule_outlined, DuodleTheme.vanilla, DuodleTheme.primary)
        : unread
        ? (
            Icons.mark_email_unread_outlined,
            DuodleTheme.peach,
            DuodleTheme.primary,
          )
        : (Icons.mail_outline_rounded, DuodleTheme.vanilla, DuodleTheme.primary);

    final borderColor = unread || failed
        ? DuodleTheme.primary.withValues(alpha: 0.55)
        : DuodleTheme.line;
    final fill = unread ? DuodleTheme.blush.withValues(alpha: 0.45) : DuodleTheme.surface;

    final title = isMine
        ? 'Surat untuk pasangan'
        : 'Surat dari ${letter.senderName}';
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
            border: Border.all(color: borderColor, width: 1.5),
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
                            style: DuodleTheme.listTitle.copyWith(fontSize: 15),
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
                      style: DuodleTheme.listSubtitle.copyWith(fontSize: 11),
                    ),
                    if (pending) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Barusan · offline',
                        style: DuodleTheme.listSubtitle.copyWith(fontSize: 11),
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

/// Letter detail on a readable paper surface; long text scrolls.
class LetterDetailScreen extends ConsumerWidget {
  const LetterDetailScreen({super.key, required this.letterId});

  final String letterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final letters = ref.watch(lettersProvider);
    final user = session.user;
    final letter = letters.where((l) => l.id == letterId).firstOrNull;

    if (letter == null) {
      return const Scaffold(
        body: EmptyState(
          title: 'Surat tidak ditemukan',
          message: 'Surat mungkin sudah dihapus pengirimnya.',
        ),
      );
    }

    final isMine = letter.senderId == user?.id;
    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        title: Text(
          isMine ? 'Suratmu' : 'Surat dari ${letter.senderName}',
        ),
        actions: [
          if (isMine)
            IconButton(
              tooltip: 'Hapus surat',
              icon: const Icon(Icons.delete_outline, color: DuodleTheme.error),
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Hapus surat?'),
                    content: const Text(
                      'Surat yang dihapus tidak dapat dikembalikan dan '
                      'akan hilang dari ruang kalian.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                        child: const Text('Batal'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                        child: const Text(
                          'Hapus',
                          style: TextStyle(color: DuodleTheme.error),
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) {
                  await ref.read(lettersProvider.notifier).delete(letter.id);
                  if (context.mounted) context.go('/letters');
                }
              },
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DuodleTheme.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                DateFormat('EEEE, d MMM · HH.mm', 'id')
                    .format(letter.createdAt),
                style: DuodleTheme.listSubtitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: DuodleTheme.l),
              Container(
                padding: const EdgeInsets.all(DuodleTheme.xl),
                decoration: BoxDecoration(
                  color: DuodleTheme.surface,
                  borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
                  border: Border.all(color: DuodleTheme.line, width: 1.5),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.sizeOf(context).height * 0.48,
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
                        style: DuodleTheme.body.copyWith(height: 1.8),
                      ),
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
                  ),
                ),
              ),
              const SizedBox(height: DuodleTheme.m),
              if (isMine)
                Center(
                  child: Text(
                    letter.status == LetterStatus.sent
                        ? 'Tersimpan di ruang kalian'
                        : letter.status == LetterStatus.pending
                        ? 'Menunggu koneksi · tidak akan terkirim dua kali'
                        : 'Gagal terkirim · coba lagi',
                    style: DuodleTheme.listSubtitle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compose with local draft preservation while typing (DS-02 acceptance
/// carries over: input must survive transient states); send with
/// pending→sent feedback and idempotent retry (FR-10).
class ComposeLetterScreen extends ConsumerStatefulWidget {
  const ComposeLetterScreen({super.key});

  @override
  ConsumerState<ComposeLetterScreen> createState() =>
      _ComposeLetterScreenState();
}

class _ComposeLetterScreenState extends ConsumerState<ComposeLetterScreen> {
  final _controller = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Surat tidak boleh kosong.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final result = await ref
        .read(lettersProvider.notifier)
        .send(_controller.text);
    if (!mounted) return;
    setState(() => _sending = false);
    switch (result.status) {
      case LetterStatus.sent:
        context.go('/letters');
      case LetterStatus.pending:
        context.go('/letters');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message ?? 'Menunggu koneksi.')),
        );
      case LetterStatus.failed:
        setState(() => _error = result.message ?? 'Gagal mengirim.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _controller.text.isEmpty,
      // Confirm before discarding a draft (PRD-Design section 5: back
      // confirms when a draft would be lost).
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        final discard = await ConfirmationDialogHelper.confirmDiscard(context);
        if (discard && context.mounted) context.go('/letters');
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Tulis surat')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(DuodleTheme.pageMargin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Untuk kamu,',
                  style: TextStyle(
                    fontFamily: DuodleTheme.fontDisplay,
                    fontSize: 26,
                    color: DuodleTheme.ink,
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  maxLines: 10,
                  minLines: 6,
                  maxLength: 5000,
                  style: DuodleTheme.body.copyWith(height: 1.6),
                  decoration: const InputDecoration(
                    hintText: 'Tulis sesuatu yang hangat hari ini…',
                    alignLabelWithHint: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (_error != null) ...[
                  const SizedBox(height: DuodleTheme.m),
                  Text(_error!, style: const TextStyle(color: DuodleTheme.error)),
                ],
                const SizedBox(height: DuodleTheme.l),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  style: FilledButton.styleFrom(
                    backgroundColor: DuodleTheme.primary,
                    foregroundColor: DuodleTheme.onPrimary,
                    minimumSize: const Size(double.infinity, 48),
                  ),
                  icon: _sending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: DuodleTheme.onPrimary,
                          ),
                        )
                      : const Icon(Icons.send_outlined, size: 18),
                  label: const Text('Kirim surat'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small helper to avoid importing the shared dialog with a name clash.
abstract final class ConfirmationDialogHelper {
  static Future<bool> confirmDiscard(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Buang draf?'),
        content: const Text(
          'Suratmu belum terkirim. Jika keluar sekarang, tulisan ini hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Lanjut menulis'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Buang',
              style: TextStyle(color: DuodleTheme.error),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
