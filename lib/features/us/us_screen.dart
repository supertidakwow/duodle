import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/paper_card.dart';
import '../mood/mood_sheet.dart';

/// DS-07 Us / F03,F07 (P0): two avatars, names, relationship start date,
/// notification, privacy and account settings. No location sharing or
/// partner-surveillance indicators.
class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    return Scaffold(
      appBar: AppBar(title: const Text('Kita')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          children: [
            // Two avatars + names + relationship date.
            PaperCard(
              variant: PaperCardVariant.note,
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Avatar(name: user?.displayName ?? '?', seed: 0),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
                        child: Icon(
                          Icons.favorite_rounded,
                          color: AppColors.rose,
                          semanticLabel: null,
                        ),
                      ),
                      _Avatar(name: couple?.partnerName ?? '?', seed: 1),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.m),
                  Text(
                    user?.displayName ?? '',
                    style: AppTypography.title(context),
                  ),
                  Text(
                    'bersama ${couple?.partnerName ?? 'pasangan'}',
                    style: AppTypography.caption(context),
                  ),
                  const SizedBox(height: AppSpacing.l),
                  Text('Mulai bersama', style: AppTypography.caption(context)),
                  Text(
                    couple?.relationshipStartDate == null
                        ? 'Belum diatur'
                        : DateFormat('d MMMM yyyy', 'id_ID')
                            .format(couple!.relationshipStartDate!),
                    style: AppTypography.h2(context),
                  ),
                  const SizedBox(height: AppSpacing.m),
                  DoodleButton(
                    label: 'Ubah tanggal',
                    variant: DoodleButtonVariant.text,
                    onPressed: () => _editStartDate(context, ref),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            Text('Akun', style: AppTypography.h2(context)),
            const SizedBox(height: AppSpacing.m),
            _SectionCard(
              children: [
                _ListTile(
                  icon: Icons.face_outlined,
                  label: 'Mood hari ini',
                  onTap: () => showMoodSheet(context),
                ),
                const Divider(indent: 56),
                _ListTile(
                  icon: Icons.person_outline,
                  label: 'Profil',
                  onTap: () => context.push('/us/profile'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.l),

            Text('Pengaturan', style: AppTypography.h2(context)),
            const SizedBox(height: AppSpacing.m),
            _SectionCard(
              children: [
                _ListTile(
                  icon: Icons.notifications_outlined,
                  label: 'Notifikasi',
                  onTap: () => context.push('/us/notifications'),
                ),
                const Divider(indent: 56),
                _ListTile(
                  icon: Icons.lock_outline,
                  label: 'Privasi & pairing',
                  onTap: () => context.push('/us/privacy'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    );
  }

  void _editStartDate(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider);
    final initial = session.couple?.relationshipStartDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      helpText: 'Kapan kalian mulai?',
    );
    if (picked != null) {
      await ref.read(sessionProvider.notifier).setRelationshipStart(picked);
    }
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.seed});

  final String name;
  final int seed;

  @override
  Widget build(BuildContext context) {
    const colors = [AppColors.peach, AppColors.olive, AppColors.rose, AppColors.honey];
    final color = colors[seed % colors.length];
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.outlineDecorative, width: 1.5),
          ),
          child: Center(
            child: Text(
              name.isEmpty ? '?' : name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      padding: EdgeInsets.zero,
      child: Column(children: children),
    );
  }
}

class _ListTile extends StatelessWidget {
  const _ListTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.l, vertical: AppSpacing.m,
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.inkMuted, size: 24),
              const SizedBox(width: AppSpacing.l),
              Expanded(child: Text(label, style: AppTypography.bodyText(context))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkMuted),
            ],
          ),
        ),
      ),
    );
  }
}
