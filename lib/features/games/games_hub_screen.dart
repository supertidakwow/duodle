import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/paper_card.dart';
import 'game_shared.dart';

class GameEntry {
  const GameEntry({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.route,
    required this.requiresInternet,
    required this.tag,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final String route;
  final bool requiresInternet;
  final String tag;
}

const List<GameEntry> duodleGames = [
  GameEntry(
    id: 'tebak-coretan',
    title: 'Tebak Coretan',
    subtitle: 'Satu gambar petunjuk dari soal pasangan, satu lagi menebak.',
    icon: Icons.brush_outlined,
    tint: DuodleTheme.butterCard,
    route: '/us/games/tebak-coretan',
    requiresInternet: false,
    tag: 'Offline · 1 HP',
  ),
  GameEntry(
    id: 'telepati-coretan',
    title: 'Telepati Coretan',
    subtitle: 'Gambar soal yang sama tanpa mengintip, lalu lihat seberapa sehati.',
    icon: Icons.auto_awesome_outlined,
    tint: DuodleTheme.blush,
    route: '/us/games/telepati-coretan',
    requiresInternet: false,
    tag: 'Offline · 1 HP',
  ),
  GameEntry(
    id: 'titik-kotak',
    title: 'Titik & Kotak',
    subtitle: 'Tarik garis tinta di kertas titik dan rebut kotak terbanyak.',
    icon: Icons.grid_3x3_rounded,
    tint: DuodleTheme.oliveCard,
    route: '/us/games/titik-kotak',
    requiresInternet: false,
    tag: 'Offline · 1 HP',
  ),
];

/// Shelf of Duodle's 3 doodle mini-games (Buku Main).
class GamesHubScreen extends ConsumerWidget {
  const GamesHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.user == null || session.couple == null || !session.isPaired) {
      return const UnpairedGameScaffold(title: 'Buku Main');
    }

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/us'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Buku Main'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            Text(
              'Pilih game coretan untuk dimainkan berdua di satu HP.',
              style: DuodleTheme.body.copyWith(color: DuodleTheme.muted),
            ),
            const SizedBox(height: DuodleTheme.l),
            for (final game in duodleGames) ...[
              _GameCard(
                game: game,
                onTap: () {
                  if (!guardGameInternet(
                    context,
                    ref,
                    requiresInternet: game.requiresInternet,
                  )) {
                    return;
                  }
                  context.push(game.route);
                },
              ),
              const SizedBox(height: DuodleTheme.m),
            ],
            const SizedBox(height: DuodleTheme.s),
            Text(
              'Semua game 1 HP bisa dimainkan tanpa internet.',
              style: DuodleTheme.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onTap});

  final GameEntry game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.all(DuodleTheme.l),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: game.tint,
              borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
              border: Border.all(color: DuodleTheme.line),
            ),
            child: Icon(game.icon, color: DuodleTheme.ink, size: 24),
          ),
          const SizedBox(width: DuodleTheme.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: DuodleTheme.s,
                  runSpacing: DuodleTheme.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(game.title, style: DuodleTheme.title),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DuodleTheme.s,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: DuodleTheme.vanilla,
                        borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
                      ),
                      child: Text(game.tag, style: DuodleTheme.caption),
                    ),
                  ],
                ),
                const SizedBox(height: DuodleTheme.xs),
                Text(
                  game.subtitle,
                  style: DuodleTheme.body.copyWith(color: DuodleTheme.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: DuodleTheme.xs),
          const Padding(
            padding: EdgeInsets.only(top: DuodleTheme.s),
            child: Icon(Icons.chevron_right, color: DuodleTheme.muted),
          ),
        ],
      ),
    );
  }
}
