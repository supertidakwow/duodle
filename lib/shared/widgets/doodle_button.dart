import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_motion.dart';
import '../../app/theme/app_theme.dart';

/// PRD-Design component library: DoodleButton.
enum DoodleButtonVariant { primary, secondary, text, destructive }

class DoodleButton extends StatefulWidget {
  const DoodleButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = DoodleButtonVariant.primary,
    this.loading = false,
    this.expanded = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final DoodleButtonVariant variant;
  final bool loading;
  final bool expanded;
  final IconData? icon;

  @override
  State<DoodleButton> createState() => _DoodleButtonState();
}

class _DoodleButtonState extends State<DoodleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.loading;
    final duration = AppMotion.adapt(context, AppMotion.buttonPress);

    Widget buildChild(Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading) ...[
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          ),
          const SizedBox(width: AppSpacing.s),
        ] else if (widget.icon != null) ...[
          Icon(widget.icon, size: 20, color: color),
          const SizedBox(width: AppSpacing.s),
        ],
        Flexible(
          child: Text(widget.label, style: TextStyle(color: color)),
        ),
      ],
    );

    final button = switch (widget.variant) {
      DoodleButtonVariant.primary => ElevatedButton(
        onPressed: disabled ? null : () => _tap(duration),
        style: ElevatedButton.styleFrom(
          shape: const StadiumBorder(),
          elevation: 0,
          backgroundColor: DuodleTheme.primary,
          foregroundColor: DuodleTheme.onPrimary,
          disabledBackgroundColor: DuodleTheme.primary.withValues(
            alpha: 0.5,
          ),
        ),
        child: buildChild(DuodleTheme.onPrimary),
      ),
      DoodleButtonVariant.secondary => OutlinedButton(
        onPressed: disabled ? null : () => _tap(duration),
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          side: BorderSide(
            color: disabled
                ? DuodleTheme.primary.withValues(alpha: 0.4)
                : DuodleTheme.primary,
          ),
        ),
        child: buildChild(DuodleTheme.primary),
      ),
      DoodleButtonVariant.text => TextButton(
        onPressed: disabled ? null : () => _tap(duration),
        child: buildChild(DuodleTheme.primary),
      ),
      DoodleButtonVariant.destructive => OutlinedButton(
        onPressed: disabled ? null : () => _tap(duration),
        style: OutlinedButton.styleFrom(
          shape: const StadiumBorder(),
          foregroundColor: DuodleTheme.error,
          side: BorderSide(
            color: disabled
                ? DuodleTheme.error.withValues(alpha: 0.4)
                : DuodleTheme.error,
          ),
        ),
        child: buildChild(DuodleTheme.error),
      ),
    };

    return AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: duration,
      child: SizedBox(
        width: widget.expanded ? double.infinity : null,
        child: button,
      ),
    );
  }

  void _tap(Duration duration) {
    setState(() => _pressed = true);
    Future<void>.delayed(duration, () {
      if (mounted) setState(() => _pressed = false);
    });
    widget.onPressed?.call();
  }
}
