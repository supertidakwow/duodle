import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';

class StationeryRow extends StatelessWidget {
  const StationeryRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.tint = AppColors.surface,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color tint;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: tint,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.outlineDecorative),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(9),
          decoration: const BoxDecoration(
            color: AppColors.surfaceSecondary,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 19, color: AppColors.primary),
        ),
        title: Text(
          title,
          style: AppTypography.bodyText(context)
              .copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: AppTypography.caption(context)),
        trailing:
            trailing ??
            (onTap == null ? null : const Icon(Icons.chevron_right, size: 20)),
        onTap: onTap,
      ),
    ),
  );
}

class StationeryLabel extends StatelessWidget {
  const StationeryLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        letterSpacing: 1.6,
        color: AppColors.inkMuted,
      ),
    ),
  );
}

class ProfileMedallion extends StatelessWidget {
  const ProfileMedallion({super.key, required this.name, this.partner = false});
  final String name;
  final bool partner;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.ink,
          border: Border.all(color: AppColors.outlineDecorative, width: 3),
        ),
        child: Icon(
          Icons.person_outline,
          size: 30,
          color: partner ? AppColors.olive : AppColors.peach,
        ),
      ),
      const SizedBox(height: 8),
      Text(name, style: AppTypography.title(context)),
      Text(
        partner ? 'Pasangan' : 'Kamu',
        style: AppTypography.caption(context),
      ),
    ],
  );
}
