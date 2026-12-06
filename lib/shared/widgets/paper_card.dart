import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';

/// PRD-Design component library: PaperCard.
/// Variants: plain, note, photo. Decoration is optional and must never
/// sit behind long body text (DG-01, section 3).
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.variant = PaperCardVariant.plain,
    this.onTap,
    this.margin,
    this.padding,
    this.semanticLabel,
  });

  final Widget child;
  final PaperCardVariant variant;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final Color color;
    switch (variant) {
      case PaperCardVariant.plain:
        color = AppColors.surface;
      case PaperCardVariant.note:
        color = AppColors.surfaceSecondary;
      case PaperCardVariant.photo:
        color = AppColors.surface;
    }
    final card = Material(
      color: color,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppSpacing.l),
          child: child,
        ),
      ),
    );
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: Border.all(color: AppColors.outlineDecorative, width: 1),
      ),
      child: card,
    );
  }
}

enum PaperCardVariant { plain, note, photo }
