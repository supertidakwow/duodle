import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/settings_card_tile.dart';
import '../../shared/widgets/stationery.dart';

/// SC-36 / "Profil pasangan" (FR-28): a deliberately minimal, read-only
/// surface. The partner is represented by name, avatar and connection
/// status only — never their email, password or account settings. No
/// actions, no navbar; Back returns to SC-15.
class PartnerScreen extends ConsumerWidget {
  const PartnerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final couple = session.couple;
    final partnerName = couple?.partnerName ?? 'Pasangan';
    final since = couple?.relationshipStartDate;

    // FR-28: only the minimal fields exist for the partner. The handle is
    // derived from their display name because their account record is not
    // exposed to us; their email/username are never fetched or shown.
    final handleBase = partnerName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    final handle = handleBase.isEmpty ? '@pasangan' : '@$handleBase';

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/us'),
          icon: const Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Pasangan'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            PaperCard(
              child: Center(
                child: ProfileMedallion(
                  name: partnerName,
                  partner: true,
                ),
              ),
            ),
            const StationeryLabel('Identitas'),
            SettingsCardTile(
              icon: Icons.badge_outlined,
              title: 'Nama',
              subtitle: partnerName,
              trailing: const SizedBox.shrink(),
            ),
            SettingsCardTile(
              icon: Icons.alternate_email,
              title: 'Nama pengguna',
              subtitle: handle,
              trailing: const SizedBox.shrink(),
            ),
            SettingsCardTile(
              icon: Icons.link,
              title: 'Status',
              subtitle: since == null
                  ? 'Terhubung sebagai pasangan'
                  : 'Terhubung sebagai pasanganmu sejak '
                      '${DateFormat('d MMMM yyyy', 'id').format(since)}',
              trailing: const SizedBox.shrink(),
            ),
            const SizedBox(height: DuodleTheme.l),
            Text(
              'Kalian bisa saling mengubah nama masing-masing dari profil '
              'sendiri.',
              style: DuodleTheme.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
