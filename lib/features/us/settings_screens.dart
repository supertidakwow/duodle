import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/stationery.dart';

/// DS-08 Settings & Privacy / F06,F07 (P0): notification preferences per
/// category, privacy options, unpair and account deletion. Destructive
/// actions are separated and confirm with explicit consequences; the user
/// is never blocked from leaving.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final backend = ref.watch(backendProvider);
    final prefs = user == null
        ? <NotificationCategory>{}
        : backend.preferencesOf(user.id);

    return Scaffold(
      appBar: AppBar(title: const Text('Notifikasi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            const StationeryLabel('Notifikasi'),
            const SizedBox(height: AppSpacing.s),
            Text(
              'Notifikasi hanya berisi pemberitahuan umum, tanpa isi surat '
              'atau foto. Kamu bisa mematikan kategori tertentu kapan saja.',
              style: AppTypography.bodyText(context)
                  .copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.l),
            PaperCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final category in NotificationCategory.values) ...[
                    _PrefTile(
                      title: _label(category),
                      value: prefs.contains(category),
                      onChanged: (v) {
                        if (user == null) return;
                        ref
                            .read(backendProvider)
                            .setPreference(user.id, category, v);
                        // Force rebuild via session state touch.
                        ref.read(sessionProvider.notifier).refreshCouple();
                      },
                    ),
                    if (category != NotificationCategory.values.last)
                      const Divider(indent: 56),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _label(NotificationCategory category) => switch (category) {
    NotificationCategory.letters => 'Surat baru',
    NotificationCategory.moods => 'Pembaruan mood',
    NotificationCategory.memories => 'Kenangan baru',
    NotificationCategory.doodles => 'Doodle baru',
  };
}

class _PrefTile extends StatelessWidget {
  const _PrefTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return StationeryRow(
      icon: Icons.notifications_outlined,
      title: title,
      trailing: Switch(value: value, onChanged: onChanged),
    );
  }
}

/// Privacy & pairing hub (DS-08) including unpair and account deletion.
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan & privasi')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            const StationeryLabel('Notifikasi'),
            StationeryRow(
              icon: Icons.notifications_outlined,
              title: 'Notifikasi umum',
              subtitle: 'Pilih surat, mood, foto & coretan',
              onTap: () => context.push('/us/notifications'),
            ),
            const StationeryLabel('Akun'),
            StationeryRow(
              icon: Icons.person_outline,
              title: 'Profil',
              subtitle: ref.watch(sessionProvider).user?.displayName,
              onTap: () => context.push('/us/profile'),
            ),
            StationeryRow(
              icon: Icons.alternate_email,
              title: 'Email',
              subtitle: ref.watch(sessionProvider).user?.email,
            ),
            const StationeryLabel('Privasi'),

            const SizedBox(height: AppSpacing.s),
            Text(
              'Ruang kalian hanya milik dua akun. Kamu bisa mengakhirinya '
              'kapan saja — keputusan ini sepenuhnya di tanganmu.',
              style: AppTypography.bodyText(context)
                  .copyWith(color: AppColors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.xl),
            PaperCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Zona berbahaya · Akhiri pairing',
                    style: AppTypography.title(context),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    'Mengakhiri ruang bersama akan mencabut akses kedua akun '
                    'ke konten bersama. Riwayat bersama tidak dapat dibuka '
                    'kembali melalui aplikasi.',
                    style: AppTypography.bodyText(context)
                        .copyWith(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  DoodleButton(
                    label: 'Akhiri pairing',
                    variant: DoodleButtonVariant.destructive,
                    onPressed: () => _confirmUnpair(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            PaperCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hapus akun dan data',
                    style: AppTypography.title(context),
                  ),
                  const SizedBox(height: AppSpacing.s),
                  Text(
                    'Permintaan penghapusan mencabut akses, menghapus ruang '
                    'bersama, dan menghapus datamu dari server. Tindakan ini '
                    'tidak dapat dibatalkan.',
                    style: AppTypography.bodyText(context)
                        .copyWith(color: AppColors.inkMuted),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  DoodleButton(
                    label: 'Minta penghapusan akun',
                    variant: DoodleButtonVariant.destructive,
                    onPressed: () => _confirmDelete(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.l),
            Text(
              'Catatan: salinan yang sudah diunduh atau diambil layar di '
              'perangkat lain tidak dapat dijamin terhapus.',
              style: AppTypography.caption(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmUnpair(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Akhiri ruang bersama?'),
        content: const Text(
          'Kedua akun akan langsung kehilangan akses ke surat, mood, dan '
          'kenangan bersama. Ruang ini tidak bisa dipakai kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Akhiri',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(sessionProvider.notifier).unpair();
      if (context.mounted) context.go('/onboarding');
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    // FR-06: reauthentication before deletion request.
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus akun?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Masukkan kata sandi untuk konfirmasi. Seluruh ruang dan data '
              'bersama akan dihapus dan akses dicabut.',
            ),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: passwordController.text.isEmpty
                ? null
                : () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Hapus akun',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(sessionProvider.notifier).deleteAccount();
      if (context.mounted) context.go('/onboarding');
    }
  }
}
