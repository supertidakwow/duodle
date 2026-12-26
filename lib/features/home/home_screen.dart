import '../../core/network/connection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';
import '../../shared/widgets/empty_state.dart';
import '../../core/location/live_location_controller.dart';
import '../letters/letters_provider.dart';
import '../mood/mood_provider.dart';
import '../mood/mood_sheet.dart' show showMoodSheet;
import 'place_card.dart';

/// DS-04 Home + S · Home Offline per duodle.pen (SC-10).
/// today's moods (own editable, partner read-only) and one letters shortcut.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    // Browsing before pairing: the room shell is open, but partner-owned
    if (user == null || couple == null || !session.isPaired) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        body: EmptyState(
          icon: Icons.people_outline,
          title: 'Ruang belum aktif',
          message: 'Selesaikan pairing untuk membuka ruang kalian.',
          ctaLabel: 'Ajak pasangan',
          onCta: () => context.go('/pairing'),
        ),
      );
    }

    final offline = ref.watch(connectionProvider).unavailable;
    final days = ref.read(backendProvider).daysTogether(couple);
    final startDate = couple.relationshipStartDate;
    final partnerName = couple.partnerName ?? 'Pasanganmu';
    final letters = ref.watch(lettersProvider);
    final moods = ref.watch(moodsProvider);
    final now = DateTime.now();

    final myMood = moods.where((m) => m.authorId == user.id).firstOrNull;
    final partnerMood = moods.where((m) => m.authorId != user.id).firstOrNull;

    // lettersProvider is newest-first, so the first unread is the newest.
    final newestUnread = letters
        .where((l) => l.senderId != user.id && !l.read)
        .firstOrNull;
    final hasPendingOutgoing = letters.any(
      (l) => l.status == LetterStatus.pending,
    );

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            104,
          ),
          children: [
            // ── Greeting + overlapping couple dots (→ SC-15) ────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('EEEE, d MMMM', 'id').format(now),
                        style: DuodleTheme.listSubtitle,
                      ),
                      const SizedBox(height: 2),
                      Text('Halo, kalian!', style: DuodleTheme.h1),
                    ],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'Buka Kita',
                  child: InkWell(
                    onTap: () => context.go('/us'),
                    borderRadius: BorderRadius.circular(DuodleTheme.m),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: DuodleTheme.minTouchTarget,
                        minWidth: 48,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: DuodleTheme.s,
                          vertical: DuodleTheme.xs,
                        ),
                        child: Row(
                          children: [
                            const _CoupleDots(),
                            const Icon(
                              Icons.chevron_right,
                              color: DuodleTheme.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.l),

            // ── Counter card: the visual focus (SC-10 → SC-16 when unset) ───
            _PaperBox(
              // Tappable only in the empty-date state: one CTA per affordance.
              onTap: startDate == null
                  ? () => context.push('/us/relationship-date')
                  : null,
              padding: const EdgeInsets.symmetric(
                horizontal: DuodleTheme.l,
                vertical: DuodleTheme.xl,
              ),
              child: Column(
                children: [
                  // Small decorative doodle row (semantics excluded).
                  ExcludeSemantics(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.wb_sunny_outlined,
                            size: 18, color: DuodleTheme.honey),
                        SizedBox(width: DuodleTheme.m),
                        Icon(Icons.favorite_outline,
                            size: 16, color: DuodleTheme.rose),
                        SizedBox(width: DuodleTheme.m),
                        Icon(Icons.edit_outlined,
                            size: 16, color: DuodleTheme.olive),
                      ],
                    ),
                  ),
                  const SizedBox(height: DuodleTheme.m),
                  if (startDate != null) ...[
                    Text(
                      '$days hari bersama',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: DuodleTheme.fontDisplay,
                        fontSize: 34,
                        height: 1.1,
                        color: DuodleTheme.primary,
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      'Sejak ${DateFormat('d MMMM yyyy', 'id').format(startDate)}',
                      style: DuodleTheme.listSubtitle,
                    ),
                  ] else ...[
                    Text(
                      'Tentukan tanggal kalian',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: DuodleTheme.fontDisplay,
                        fontSize: 28,
                        height: 1.15,
                        color: DuodleTheme.primary,
                      ),
                    ),
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      'Ketuk untuk mulai menghitung hari.',
                      style: DuodleTheme.listSubtitle,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: DuodleTheme.xl),

            // ── Suasana hari ini (SC-11 via the mood sheet) ─────────────────
            _SectionHead(
              title: 'Suasana hari ini',
              trailing: myMood?.updatedAt == null
                  ? null
                  : Text(
                      // Offline: cached values stay visible but are labelled
                      '${offline ? 'Disimpan' : 'Diperbarui'} '
                      '${timeLabel(myMood!.updatedAt!)}',
                      style: DuodleTheme.listSubtitle,
                    ),
            ),
            const SizedBox(height: DuodleTheme.m),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _MoodCard(
                      label: 'Kamu',
                      icon: Icons.person_outline,
                      mood: myMood,
                      tint: DuodleTheme.vanilla,
                      emptyLabel: 'Belum dipilih',
                      // DS-04: a saved own mood reads "Hanya kamu" — never
                      status: myMood == null ? null : 'Hanya kamu',
                      onTap: () => showMoodSheet(context),
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.m),
                  Expanded(
                    child: _MoodCard(
                      label: partnerName,
                      icon: Icons.volunteer_activism_outlined,
                      mood: partnerMood,
                      tint: DuodleTheme.peach,
                      emptyLabel: 'Belum ada mood',
                      status: _partnerStatus(partnerMood, offline: offline),
                      // Read-only display card: no ripple, no navigation.
                      onTap: null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DuodleTheme.xl),

            // ── Surat kecil (SC-14 on card tap, SC-13 on Tulis) ─────────────
            const _SectionHead(title: 'Surat kecil'),
            const SizedBox(height: DuodleTheme.m),
            _PaperBox(
              color: DuodleTheme.blush,
              // Unread letter → its detail; otherwise the card is not a button.
              onTap: newestUnread == null
                  ? null
                  : () => context.push('/letters/${newestUnread.id}'),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: DuodleTheme.vanilla,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      newestUnread != null
                          ? Icons.mark_email_unread_outlined
                          : Icons.mail_outline_rounded,
                      size: 20,
                      color: DuodleTheme.primary,
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          newestUnread != null
                              ? 'Ada surat untukmu'
                              : letters.isEmpty
                              ? 'Belum ada surat'
                              : 'Tidak ada surat baru',
                          style: DuodleTheme.listTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          newestUnread != null
                              // Timestamps cannot be verified offline.
                              ? (offline
                                    ? 'Menunggu koneksi'
                                    : 'dari ${newestUnread.senderName} · '
                                          '${_agoLabel(newestUnread.createdAt, now)}')
                              : hasPendingOutgoing
                              ? 'Menunggu koneksi'
                              : 'Tulis sesuatu untuk pasanganmu.',
                          style: DuodleTheme.listSubtitle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.s),
                  _PillButton(
                    label: 'Tulis',
                    icon: Icons.edit_outlined,
                    filled: true,
                    onTap: () => context.push('/letters/new?from=/home'),
                  ),
                ],
              ),
            ),
            if (ref.watch(liveLocationEnabledProvider)) ...[
              const SizedBox(height: DuodleTheme.xl),
              const _SectionHead(title: 'Lokasi langsung'),
              const SizedBox(height: DuodleTheme.m),
              const PlaceCard(),
            ],
          ],
        ),
      ),
    );
  }

  /// Partner mood freshness. Never claims "Barusan" while offline, and says
  /// nothing when there is no partner mood to show.
  static String? _partnerStatus(MoodEntry? mood, {required bool offline}) {
    if (mood == null) return null;
    final at = mood.updatedAt;
    if (offline) {
      return at == null ? 'Menunggu koneksi' : 'Disimpan ${timeLabel(at)}';
    }
    if (at == null) return 'Barusan';
    return DateTime.now().difference(at).inMinutes < 2
        ? 'Barusan'
        : timeLabel(at);
  }
}

/// Relative Indonesian time label for letter metadata.
String _agoLabel(DateTime when, DateTime now) {
  final diff = now.difference(when);
  if (diff.inMinutes < 1) return 'baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  return dayMonthLabel(when);
}

/// Two overlapping discs (peach in front, olive behind) — the couple mark.
class _CoupleDots extends StatelessWidget {
  const _CoupleDots();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      height: 30,
      child: Stack(
        children: [
          Positioned(
            left: 16,
            child: Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: DuodleTheme.olive,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: DuodleTheme.peach,
              shape: BoxShape.circle,
              border: Border.all(color: DuodleTheme.background, width: 2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Section header with Gochi Hand title and optional trailing caption.
class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: DuodleTheme.h2)),
        ?trailing,
      ],
    );
  }
}

/// Rounded paper box used across Home cards. Without `onTap` it renders no
/// ink response at all, so a display card never looks like a button.
class _PaperBox extends StatelessWidget {
  const _PaperBox({
    required this.child,
    this.color,
    this.onTap,
    this.padding = const EdgeInsets.all(DuodleTheme.l),
  });

  final Widget child;
  final Color? color;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(DuodleTheme.cardRadius);
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: DuodleTheme.line, width: 1.5),
      ),
      child: child,
    );
    return Material(
      color: color ?? DuodleTheme.surface,
      borderRadius: radius,
      child: onTap == null
          ? box
          : InkWell(onTap: onTap, borderRadius: radius, child: box),
    );
  }
}

/// Small pill button (Tulis). Meets the 48 dp minimum touch target (§4.3).
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    this.icon,
    this.filled = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final bool filled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = filled
        ? FilledButton.styleFrom(
            backgroundColor: DuodleTheme.primary,
            foregroundColor: DuodleTheme.onPrimary,
            minimumSize: const Size(0, DuodleTheme.minTouchTarget),
            padding: const EdgeInsets.symmetric(horizontal: DuodleTheme.l),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
            ),
          )
        : OutlinedButton.styleFrom(
            foregroundColor: DuodleTheme.ink,
            side: const BorderSide(color: DuodleTheme.line),
            minimumSize: const Size(0, DuodleTheme.minTouchTarget),
            padding: const EdgeInsets.symmetric(horizontal: DuodleTheme.l),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
            ),
          );
    final child = icon == null
        ? Text(label)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label),
              const SizedBox(width: DuodleTheme.xs),
              Icon(icon, size: 16),
            ],
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: DuodleTheme.minTouchTarget),
      child: filled
          ? FilledButton(onPressed: onTap, style: style, child: child)
          : OutlinedButton(onPressed: onTap, style: style, child: child),
    );
  }
}

/// Mood card used in the "Suasana hari ini" row. `onTap == null` renders a
/// plain read-only display card (the partner side per DS-04).
class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.label,
    required this.icon,
    required this.mood,
    required this.tint,
    required this.emptyLabel,
    required this.status,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final MoodEntry? mood;
  final Color tint;
  final String emptyLabel;
  final String? status;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final code = mood == null
        ? null
        : MoodCode.values.where((m) => m.name == mood!.moodCode).firstOrNull;
    return _PaperBox(
      color: tint,
      onTap: onTap,
      padding: const EdgeInsets.all(DuodleTheme.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: DuodleTheme.ink),
              const SizedBox(width: DuodleTheme.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DuodleTheme.listTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: DuodleTheme.s),
          Text(
            code?.label ?? emptyLabel,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: DuodleTheme.fontDisplay,
              fontSize: 22,
              color: DuodleTheme.ink,
            ),
          ),
          if (status != null) ...[
            const SizedBox(height: DuodleTheme.xs),
            Text(
              status!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DuodleTheme.listSubtitle,
            ),
          ],
        ],
      ),
    );
  }
}
