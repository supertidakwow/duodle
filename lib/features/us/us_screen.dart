import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/paper_toggle.dart';
import '../../shared/widgets/settings_card_tile.dart';
import 'us_cover_card.dart';

/// DS-07 "Kita" per duodle.pen: pairing strip, couple card (avatars, divider,
/// "Mulai bersama" date + Ubah) and RUANG BERSAMA rows. Bottom nav comes from
/// HomeShell — this screen must not add its own.
class UsScreen extends ConsumerStatefulWidget {
  const UsScreen({super.key});

  @override
  ConsumerState<UsScreen> createState() => _UsScreenState();
}

class _UsScreenState extends ConsumerState<UsScreen> {
  bool _notificationsOn = true;
  bool _previewOn = false;

  Future<void> _editStartDate() async {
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

  String _handle(String? name) {
    final base = (name ?? '').trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
    return base.isEmpty ? '@kamu' : '@$base';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final couple = session.couple;
    final date = couple?.relationshipStartDate;
    final dateText = date == null
        ? 'Pilih tanggal'
        : DateFormat('d MMMM yyyy', 'id').format(date);
    final partnerName = couple?.partnerName ?? 'Raka';

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                DuodleTheme.pageMargin,
                DuodleTheme.l,
                DuodleTheme.pageMargin,
                104,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Kita', style: DuodleTheme.h1),
                  const SizedBox(height: DuodleTheme.l),
                  // Couple card — background photo optional via UsCoverCard.
                  UsCoverCard(
                    name: session.user?.displayName ?? 'Kamu',
                    handle: _handle(session.user?.displayName),
                    partnerName: partnerName,
                    partnerHandle: _handle(partnerName),
                    dateText: dateText,
                    onEditDate: _editStartDate,
                  ),
                  const SizedBox(height: DuodleTheme.l),
                  Text('RUANG BERSAMA', style: DuodleTheme.sectionLabel),
                  const SizedBox(height: DuodleTheme.s),
                  SettingsCardTile(
                    icon: Icons.link,
                    title: 'Pasangan',
                    subtitle: 'Terhubung sebagai ${_handle(partnerName)}',
                    trailing: const TileChevron(),
                    onTap: () => context.push('/us/privacy'),
                  ),
                  SettingsCardTile(
                    icon: Icons.calendar_today_outlined,
                    title: 'Tanggal hubungan',
                    subtitle: dateText,
                    trailing: const TileChevron(),
                    onTap: _editStartDate,
                  ),
                  SettingsCardTile(
                    icon: Icons.notifications_none,
                    title: 'Notifikasi',
                    subtitle: 'Hanya surat & mood',
                    trailing: PaperToggle(
                      value: _notificationsOn,
                      onChanged: (v) => setState(() => _notificationsOn = v),
                    ),
                  ),
                  SettingsCardTile(
                    icon: Icons.chat_bubble_outline,
                    title: 'Pratinjau di notifikasi',
                    subtitle: 'Sembunyikan isi surat',
                    trailing: PaperToggle(
                      value: _previewOn,
                      onChanged: (v) => setState(() => _previewOn = v),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
