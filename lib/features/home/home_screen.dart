import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'place_card.dart';
import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/empty_state.dart';
import '../letters/letters_provider.dart';
import '../mood/mood_provider.dart';
import '../mood/mood_sheet.dart' show showMoodSheet;

/// DS-04 Home per duodle.pen: greeting + avatar dots, counter card, today's
/// moods, shared place, home-widget teaser and letters shortcut. Days
/// together is the visual focus; no judgment copy about missing moods.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    if (user == null || couple == null || !session.isPaired) {
      return const Scaffold(
        body: EmptyState(
          title: 'Ruang belum aktif',
          message: 'Selesaikan pairing untuk membuka ruang kalian.',
        ),
      );
    }

    final backend = ref.read(backendProvider);
    final days = backend.daysTogether(couple);
    final letters = ref.watch(lettersProvider);
    final todaysMoods = ref.watch(moodsProvider);
    final unread = letters
        .where((l) => l.senderId != user.id && !l.read)
        .length;
    final myMood = todaysMoods.where((m) => m.authorId == user.id).firstOrNull;
    final partnerMood = todaysMoods
        .where((m) => m.authorId != user.id)
        .firstOrNull;
    final partnerName = couple.partnerName ?? 'Raka';
    final now = DateTime.now();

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
            // Greeting row with couple avatar dots (tap -> Us).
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
                      Text(
                        'Halo, kalian!',
                        style: DuodleTheme.h1,
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => context.go('/us'),
                  borderRadius: BorderRadius.circular(24),
                  child: Padding(
                    padding: const EdgeInsets.all(DuodleTheme.xs),
                    child: Row(
                      children: [
                        Stack(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: const BoxDecoration(
                                color: DuodleTheme.olive,
                                shape: BoxShape.circle,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              child: Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: DuodleTheme.peach,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: DuodleTheme.background,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Icon(
                          Icons.chevron_right,
                          color: DuodleTheme.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.l),

            // Counter card — the visual focus.
            _PaperBox(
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
                  Text(
                    '$days hari bersama',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: DuodleTheme.fontDisplay,
                      fontSize: 34,
                      color: DuodleTheme.primary,
                    ),
                  ),
                  if (couple.relationshipStartDate != null) ...[
                    const SizedBox(height: DuodleTheme.xs),
                    Text(
                      'Sejak '
                      '${DateFormat('d MMMM yyyy', 'id').format(couple.relationshipStartDate!)}',
                      style: DuodleTheme.listSubtitle,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: DuodleTheme.xl),

            // Today's moods.
            _SectionHead(
              title: 'Suasana hari ini',
              trailing: myMood?.updatedAt == null
                  ? null
                  : Text(
                      'Diperbarui ${DateFormat.Hm().format(myMood!.updatedAt!)}',
                      style: DuodleTheme.listSubtitle,
                    ),
            ),
            const SizedBox(height: DuodleTheme.m),
            Row(
              children: [
                Expanded(
                  child: _MoodCard(
                    label: 'Kamu',
                    mood: myMood,
                    tint: DuodleTheme.vanilla,
                    status: partnerMood == null
                        ? null
                        : 'Belum dibagikan ke $partnerName',
                    onTap: () => showMoodSheet(context),
                  ),
                ),
                const SizedBox(width: DuodleTheme.m),
                Expanded(
                  child: _MoodCard(
                    label: partnerName,
                    mood: partnerMood,
                    tint: DuodleTheme.peach,
                    status: partnerMood?.updatedAt == null
                        ? null
                        : 'Barusan',
                    onTap: null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.xl),

            // Shared place.
            const _SectionHead(
              title: 'Tempat bersama',
              trailing: Text('2 hari lalu', style: DuodleTheme.listSubtitle),
            ),
            const SizedBox(height: DuodleTheme.m),
            const PlaceCard(),
            const SizedBox(height: DuodleTheme.xl),

            // Home widget teaser.
            const _SectionHead(
              title: 'Widget layar utama',
              trailing: Text('Belum dipasang', style: DuodleTheme.listSubtitle),
            ),
            const SizedBox(height: DuodleTheme.m),
            _PaperBox(
              onTap: () => context.push('/widget-preview'),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: DuodleTheme.ink,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Text(
                          '248',
                          style: TextStyle(
                            color: DuodleTheme.honey,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'hari',
                          style: TextStyle(
                            color: DuodleTheme.onPrimary,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.m),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ringkasan hari kalian',
                            style: DuodleTheme.listTitle),
                        SizedBox(height: 2),
                        Text('Dua ukuran · isi tetap privat',
                            style: DuodleTheme.listSubtitle),
                      ],
                    ),
                  ),
                  _PillButton(
                    label: 'Pasang',
                    filled: true,
                    onTap: () => context.push('/widget-preview'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: DuodleTheme.xl),

            // Letters shortcut.
            Text('Surat kecil', style: DuodleTheme.h2),
            const SizedBox(height: DuodleTheme.m),
            _PaperBox(
              color: DuodleTheme.blush,
              onTap: () => context.go('/letters'),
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
                      unread > 0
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
                          unread > 0
                              ? 'Ada surat untukmu'
                              : 'Belum ada surat',
                          style: DuodleTheme.listTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          unread > 0
                              ? 'dari $partnerName · baru saja'
                              : 'Tulis sesuatu untuk pasanganmu.',
                          style: DuodleTheme.listSubtitle,
                        ),
                      ],
                    ),
                  ),
                  _PillButton(
                    label: 'Tulis',
                    icon: Icons.edit_outlined,
                    filled: true,
                    onTap: () => context.push('/letters/compose'),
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

/// Rounded paper box used across Home cards.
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
    return Material(
      color: color ?? DuodleTheme.surface,
      borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
            border: Border.all(color: DuodleTheme.line, width: 1.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Small pill button (Pasang / Tulis).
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
          )
        : OutlinedButton.styleFrom(
            foregroundColor: DuodleTheme.ink,
            side: const BorderSide(color: DuodleTheme.line),
          );
    final button = filled
        ? FilledButton.icon(
            onPressed: onTap,
            icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 15),
            label: Text(label),
            style: style,
          )
        : OutlinedButton.icon(
            onPressed: onTap,
            icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 15),
            label: Text(label),
            style: style,
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 36),
      child: button,
    );
  }
}

/// Mood card used in the "Suasana hari ini" row.
class _MoodCard extends StatelessWidget {
  const _MoodCard({
    required this.label,
    required this.mood,
    required this.tint,
    required this.status,
    required this.onTap,
  });

  final String label;
  final MoodEntry? mood;
  final Color tint;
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
              Icon(
                label == 'Kamu'
                    ? Icons.person_outline
                    : Icons.volunteer_activism_outlined,
                size: 16,
                color: DuodleTheme.ink,
              ),
              const SizedBox(width: DuodleTheme.xs),
              Text(label, style: DuodleTheme.listTitle),
            ],
          ),
          const SizedBox(height: DuodleTheme.s),
          Text(
            code?.label ?? 'Belum ada mood',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: DuodleTheme.fontDisplay,
              fontSize: 22,
              color: DuodleTheme.ink,
            ),
          ),
          const SizedBox(height: DuodleTheme.xs),
          Text(
            status ?? 'Belum berbagi hari ini',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DuodleTheme.listSubtitle,
          ),
        ],
      ),
    );
  }
}
