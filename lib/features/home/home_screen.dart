import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'place_card.dart';
import '../../shared/widgets/stationery.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/paper_card.dart';
import '../letters/letters_provider.dart';
import '../mood/mood_provider.dart';

/// DS-04 Home / F03 (P0): greeting, days-together counter, both moods,
/// letter shortcut, brief activity. Days together is the visual focus;
/// unlaunched features stay hidden; no judgment copy about missing moods.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    if (user == null || couple == null || !session.isPaired) {
      // Should be unreachable via router redirect; safe fallback.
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
    final myMood = todaysMoods
        .where((m) => m.authorId == user.id)
        .toList()
        .firstOrNull;
    final partnerMood = todaysMoods
        .where((m) => m.authorId != user.id)
        .toList()
        .firstOrNull;
    final partnerName = couple.partnerName ?? 'Pasangan';

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DateFormat('EEEE, d MMMM', 'id_ID').format(DateTime.now()),
              style: AppTypography.caption(context),
            ),
            Text('Halo, kalian!', style: AppTypography.h1(context)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Profil dan pengaturan',
            icon: const Icon(Icons.favorite_rounded, color: AppColors.primary),
            onPressed: () => context.go('/us'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            // Counter focus card.
            PaperCard(
              variant: PaperCardVariant.plain,
              margin: const EdgeInsets.only(bottom: AppSpacing.l),
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.xl,
                horizontal: AppSpacing.l,
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.local_florist_outlined,
                    color: AppColors.olive,
                    size: 32,
                  ),
                  const SizedBox(height: AppSpacing.m),
                  Text(
                    '$days hari bersama',
                    style: AppTypography.display1(context)
                        .copyWith(color: AppColors.primary),
                  ),
                  if (couple.relationshipStartDate != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Sejak ${DateFormat('d MMMM yyyy', 'id_ID').format(couple.relationshipStartDate!)}',
                      style: AppTypography.caption(context),
                    ),
                  ],
                ],
              ),
            ),

            // Today's moods.
            Text('Suasana hari ini', style: AppTypography.h2(context)),
            const SizedBox(height: AppSpacing.m),
            Row(
              children: [
                Expanded(
                  child: _MoodSlot(
                    label: 'Kamu',
                    mood: myMood,
                    emptyLabel: 'Belum berbagi suasana hati hari ini.',
                    onAction: () => context.push('/mood'),
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: _MoodSlot(
                    label: partnerName,
                    mood: partnerMood,
                    emptyLabel: 'Belum berbagi suasana hati hari ini.',
                    onAction: null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),

            const StationeryLabel('Tempat bersama'),
            const PlaceCard(),
            const StationeryLabel('Widget layar utama'),
            StationeryRow(
              icon: Icons.widgets_outlined,
              title: 'Widget hari bersama',
              subtitle: 'Lihat pilihan tampilan',
              onTap: () => context.push('/widget-preview'),
            ),
            // Letters shortcut.
            Text('Surat kecil', style: AppTypography.h2(context)),
            const SizedBox(height: AppSpacing.m),
            PaperCard(
              onTap: () => context.go('/letters'),
              child: Row(
                children: [
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
                      Icon(
                        unread > 0
                            ? Icons.mark_email_unread_outlined
                            : Icons.mail_outline_rounded,
                        color: AppColors.rose,
                        size: 36,
                      ),
                      if (unread > 0)
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xs),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$unread',
                            style: const TextStyle(
                              color: AppColors.onPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: AppSpacing.l),
                  Expanded(
                    child: Text(
                      unread > 0
                          ? 'Ada $unread surat untukmu'
                          : 'Belum ada surat. Tulis sesuatu untuk pasanganmu.',
                      style: AppTypography.bodyText(context),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.inkMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            DoodleShortcutCard(onTap: () => context.push('/mood')),
            const SizedBox(height: AppSpacing.m),
            PaperCard(
              onTap: () => context.go('/memories'),
              child: Row(
                children: [
                  const Icon(Icons.photo_library_outlined,
                      color: AppColors.olive, size: 36),
                  const SizedBox(width: AppSpacing.l),
                  Expanded(
                    child: Text(
                      'Kenangan kalian',
                      style: AppTypography.bodyText(context),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            PaperCard(
              onTap: () => context.go('/doodle'),
              child: Row(
                children: [
                  const Icon(Icons.draw_outlined, color: AppColors.honey, size: 36),
                  const SizedBox(width: AppSpacing.l),
                  Expanded(
                    child: Text(
                      'Buku coretan',
                      style: AppTypography.bodyText(context),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.inkMuted),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DoodleShortcutCard extends StatelessWidget {
  const DoodleShortcutCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Small static doodle accent — decorative only, functional CTA is mood.
    return PaperCard(
      onTap: onTap,
      child: Row(
        children: [
          const Icon(Icons.draw_outlined, color: AppColors.peach, size: 36),
          const SizedBox(width: AppSpacing.l),
          Expanded(
            child: Text(
              'Bagikan suasana hatimu',
              style: AppTypography.bodyText(context),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
        ],
      ),
    );
  }
}

class _MoodSlot extends StatelessWidget {
  const _MoodSlot({
    required this.label,
    required this.mood,
    required this.emptyLabel,
    required this.onAction,
  });

  final String label;
  final MoodEntry? mood;
  final String emptyLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final code = mood == null
        ? null
        : MoodCode.values.where((m) => m.name == mood!.moodCode).firstOrNull;
    return PaperCard(
      onTap: onAction,
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Column(
        children: [
          Text(label, style: AppTypography.caption(context)),
          const SizedBox(height: AppSpacing.s),
          Icon(
            code?.icon ?? Icons.sentiment_neutral_outlined,
            size: 28,
            color: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.s),
          Text(
            code?.label ?? emptyLabel,
            style: AppTypography.caption(context),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
