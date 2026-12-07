import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';

/// Rounded list-tile card matching the design file rows: surface fill,
/// 12 radius, vanilla icon disc, bold title + muted subtitle and a
/// trailing widget (chevron or PaperToggle). Reusable across screens.
class SettingsCardTile extends StatelessWidget {
  const SettingsCardTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: DuodleTheme.surface,
        borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DuodleTheme.m,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DuodleTheme.inputRadius),
              border: Border.all(color: DuodleTheme.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: DuodleTheme.vanilla,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 18, color: DuodleTheme.primary),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: DuodleTheme.listTitle),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DuodleTheme.listSubtitle,
                      ),
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standard trailing chevron for tappable rows.
class TileChevron extends StatelessWidget {
  const TileChevron({super.key});

  @override
  Widget build(BuildContext context) => const Icon(
    Icons.chevron_right,
    size: 18,
    color: DuodleTheme.muted,
  );
}
