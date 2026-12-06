import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';
import 'doodle_button.dart';

/// PRD-Design component library: ConfirmationDialog.
/// Destructive variant states consequences explicitly (DS-08 acceptance).
class ConfirmationDialog extends StatelessWidget {
  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.variant = ConfirmationVariant.neutral,
    this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final ConfirmationVariant variant;
  final VoidCallback? onConfirm;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    ConfirmationVariant variant = ConfirmationVariant.neutral,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => ConfirmationDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        variant: variant,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final destructive = variant == ConfirmationVariant.destructive;
    return AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        DoodleButton(
          label: confirmLabel,
          variant: destructive
              ? DoodleButtonVariant.destructive
              : DoodleButtonVariant.primary,
          onPressed: () {
            onConfirm?.call();
            Navigator.of(context).pop(true);
          },
        ),
      ],
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.s,
        AppSpacing.xl,
        AppSpacing.l,
      ),
    );
  }
}

enum ConfirmationVariant { neutral, destructive }
