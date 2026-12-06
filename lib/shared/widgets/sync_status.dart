import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';

/// PRD-Design component library: SyncStatus.
/// Offline / pending / syncing / sent / failed — text AND icon,
/// never color alone (DG-06).
enum SyncState { offline, pending, syncing, sent, failed }

class SyncStatus extends StatelessWidget {
  const SyncStatus({super.key, required this.state, this.compact = false});

  final SyncState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = switch (state) {
      SyncState.offline => (
        Icons.wifi_off_outlined,
        'Offline',
        AppColors.warning,
      ),
      SyncState.pending => (
        Icons.schedule_outlined,
        'Menunggu koneksi',
        AppColors.warning,
      ),
      SyncState.syncing => (
        Icons.sync_outlined,
        'Menyinkronkan…',
        AppColors.inkMuted,
      ),
      SyncState.sent => (
        Icons.check_circle_outline,
        'Terkirim',
        AppColors.success,
      ),
      SyncState.failed => (Icons.error_outline, 'Gagal', AppColors.error),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: compact ? 14 : 16, color: color),
        if (!compact) ...[
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: AppTypography.caption(context).copyWith(color: color),
          ),
        ],
      ],
    );
  }
}
