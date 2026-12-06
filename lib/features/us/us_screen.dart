import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/stationery.dart';

class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final couple = session.couple;
    final date = couple?.relationshipStartDate;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kita'),
        actions: [
          IconButton(
            tooltip: 'Pengaturan & privasi',
            onPressed: () => context.push('/us/privacy'),
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          PaperCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ProfileMedallion(
                        name: session.user?.displayName ?? 'Kamu',
                      ),
                    ),
                    Expanded(
                      child: ProfileMedallion(
                        name: couple?.partnerName ?? 'Pasangan',
                        partner: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mulai bersama',
                            style: AppTypography.caption(context),
                          ),
                          Text(
                            date == null
                                ? 'Pilih tanggal'
                                : DateFormat('d MMMM yyyy', 'id').format(date),
                            style: AppTypography.h1(
                              context,
                            ).copyWith(fontSize: 25, color: AppColors.primary),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _editStartDate(context, ref),
                      icon: const Icon(Icons.edit_outlined, size: 14),
                      label: const Text('Ubah'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const StationeryLabel('Ruang bersama'),
          StationeryRow(
            icon: Icons.people_outline,
            title: 'Pasangan',
            subtitle: couple?.partnerName ?? 'Belum terhubung',
            onTap: () => context.push('/us/privacy'),
          ),
          StationeryRow(
            icon: Icons.calendar_today_outlined,
            title: 'Tanggal hubungan',
            subtitle: date == null
                ? 'Belum diatur'
                : DateFormat('d MMMM yyyy', 'id').format(date),
            onTap: () => _editStartDate(context, ref),
          ),
          StationeryRow(
            icon: Icons.notifications_outlined,
            title: 'Notifikasi',
            subtitle: 'Surat, mood, kenangan & coretan',
            onTap: () => context.push('/us/notifications'),
          ),
          const StationeryLabel('Akun & privasi'),
          StationeryRow(
            icon: Icons.person_outline,
            title: 'Profil',
            subtitle: session.user?.displayName,
            onTap: () => context.push('/us/profile'),
          ),
          StationeryRow(
            icon: Icons.lock_outline,
            title: 'Pengaturan & privasi',
            subtitle: 'Kelola akun dan ruang kalian',
            onTap: () => context.push('/us/privacy'),
          ),
        ],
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
