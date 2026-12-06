import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/sync_status.dart';
import 'letters_provider.dart';

/// DS-06 Letters / F05 (P0): list with envelope, sender name, date;
/// unread label; pending/sent/failed distinguished; no read receipt
/// pressure for the sender.
class LettersScreen extends ConsumerWidget {
  const LettersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final letters = ref.watch(lettersProvider);
    final user = session.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Surat'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => context.push('/letters/compose'),
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Tulis'),
            ),
          ),
        ],
      ),
      body: letters.isEmpty
          ? EmptyState(
              icon: Icons.mail_outline_rounded,
              title: 'Belum ada surat',
              message: 'Tulis sesuatu untuk pasanganmu.',
              ctaLabel: 'Tulis surat',
              onCta: () => context.push('/letters/compose'),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              itemCount: letters.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.m),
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
                      ref.read(lettersProvider.notifier).markRead(letter.id);
                    }
                    await context.push('/letters/${letter.id}');
                  },
                );
              },
            ),
    );
  }
}

/// LetterTile: unread/read/pending/failed variants.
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
    return PaperCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            unread
                ? Icons.mark_email_unread_outlined
                : Icons.mail_outline_rounded,
            color: unread ? AppColors.primary : AppColors.rose,
            size: 32,
          ),
          const SizedBox(width: AppSpacing.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isMine
                            ? 'Surat untuk pasangan'
                            : 'Surat dari ${letter.senderName}',
                        style: AppTypography.title(context),
                      ),
                    ),
                    if (unread)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.chipRadius,
                          ),
                        ),
                        child: const Text(
                          'Baru',
                          style: TextStyle(
                            color: AppColors.onPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  letter.body,
                  style: AppTypography.bodyText(context)
                      .copyWith(color: AppColors.inkMuted, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        DateFormat(
                          'd MMM yyyy, HH:mm',
                          'id_ID',
                        ).format(letter.createdAt),
                        style: AppTypography.caption(context),
                      ),
                    ),
                    _DeliveryBadge(status: letter.status),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryBadge extends StatelessWidget {
  const _DeliveryBadge({required this.status});

  final LetterStatus status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      LetterStatus.sent => const SyncStatus(
        state: SyncState.sent,
        compact: true,
      ),
      LetterStatus.pending => const SyncStatus(
        state: SyncState.pending,
        compact: true,
      ),
      LetterStatus.failed => const SyncStatus(
        state: SyncState.failed,
        compact: true,
      ),
    };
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
      appBar: AppBar(
        title: Text(
          isMine ? 'Suratmu' : 'Dari ${letter.senderName}',
          style: AppTypography.h1(context),
        ),
        actions: [
          if (isMine)
            IconButton(
              tooltip: 'Hapus surat',
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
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
                          style: TextStyle(color: AppColors.error),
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
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                DateFormat(
                  'EEEE, d MMMM yyyy • HH:mm',
                  'id_ID',
                ).format(letter.createdAt),
                style: AppTypography.caption(context),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.l),
              // Paper surface — porcelain for readable body text.
              PaperCard(
                variant: PaperCardVariant.plain,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.sizeOf(context).height * 0.48,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Untuk kamu,', style: AppTypography.h1(context)),
                      const SizedBox(height: 20),
                      SelectableText(
                        letter.body,
                        style: AppTypography.bodyText(context)
                            .copyWith(height: 1.8),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        '— ${letter.senderName}',
                        style: AppTypography.h1(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              if (isMine) Center(child: _DeliveryBadge(status: letter.status)),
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
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Untuk kamu,', style: AppTypography.h1(context)),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  maxLines: 10,
                  minLines: 6,
                  maxLength: 5000,
                  style: AppTypography.bodyText(context).copyWith(height: 1.6),
                  decoration: const InputDecoration(
                    hintText: 'Tulis sesuatu yang hangat hari ini…',
                    alignLabelWithHint: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpacing.m),
                  Text(_error!, style: const TextStyle(color: AppColors.error)),
                ],
                const SizedBox(height: AppSpacing.l),
                DoodleButton(
                  label: 'Kirim surat',
                  expanded: true,
                  loading: _sending,
                  icon: Icons.send_outlined,
                  onPressed: _sending ? null : _send,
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
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
