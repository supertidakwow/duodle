import 'package:material_ui/material_ui.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';

/// PRD-Design component library: DoodleButton.
/// Variants: primary (terracotta), secondary (outline), text, destructive.
/// States: enabled/pressed/disabled/loading. Press animation 80-120 ms.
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
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: color,
                ),
              ),
              const SizedBox(width: AppSpacing.s),
            ] else if (widget.icon != null) ...[
              Icon(widget.icon, size: 20, color: color),
              const SizedBox(width: AppSpacing.s),
            ],
            Flexible(child: Text(widget.label, style: TextStyle(color: color))),
          ],
        );

    final button = switch (widget.variant) {
      DoodleButtonVariant.primary => ElevatedButton(
          onPressed: disabled ? null : () => _tap(duration),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColorsFromVariant.primary,
            foregroundColor: AppColorsFromVariant.onPrimary,
            disabledBackgroundColor:
                AppColorsFromVariant.primary.withValues(alpha: 0.5),
          ),
          child: buildChild(AppColorsFromVariant.onPrimary),
        ),
      DoodleButtonVariant.secondary => OutlinedButton(
          onPressed: disabled ? null : () => _tap(duration),
          style: OutlinedButton.styleFrom(
            side: BorderSide(
              color: disabled
                  ? AppColorsFromVariant.primary.withValues(alpha: 0.4)
                  : AppColorsFromVariant.primary,
            ),
          ),
          child: buildChild(AppColorsFromVariant.primary),
        ),
      DoodleButtonVariant.text => TextButton(
          onPressed: disabled ? null : () => _tap(duration),
          child: buildChild(AppColorsFromVariant.primary),
        ),
      DoodleButtonVariant.destructive => OutlinedButton(
          onPressed: disabled ? null : () => _tap(duration),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColorsFromVariant.error,
            side: BorderSide(
              color: disabled
                  ? AppColorsFromVariant.error.withValues(alpha: 0.4)
                  : AppColorsFromVariant.error,
            ),
          ),
          child: buildChild(AppColorsFromVariant.error),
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

/// Local alias so the widget compiles without extra imports at call sites.
abstract final class AppColorsFromVariant {
  static const Color primary = Color(0xFFA34E37);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color error = Color(0xFFA02F32);
}
