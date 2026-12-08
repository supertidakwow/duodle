import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/settings_card_tile.dart';
import 'bucket_provider.dart';
import 'us_cover_card.dart';

/// SC-15 / DS-07 "Kita" per duodle.pen: page title, couple card (two avatars,
/// cover photo, "Mulai bersama" date + Ubah) and the RUANG BERSAMA rows.
///
/// v0.3 audit (PRD-Design §6.1 "DS-07 Us"): pairing code removed after the
/// room is active, duplicate notification/preview toggles removed — Settings
/// owns preferences (NAV-10) — and each destination has exactly one entry
/// path: the date lives in the cover card's Ubah pill, the partner detail is
/// reached from the partner avatar *and* the Pasangan row.
///
/// Bottom nav comes from HomeShell; this screen never adds its own.
class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    if (user == null || couple == null || !session.isPaired) {
      // The guard sends unpaired sessions to /pairing; this is the defensive
      // render for a stale tab (no dead CTAs, no private content).
      return const Scaffold(
        backgroundColor: DuodleTheme.background,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(DuodleTheme.xl),
              child: Text(
                'Ruang kalian belum aktif.',
                style: DuodleTheme.body,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final backend = ref.read(backendProvider);
    final date = couple.relationshipStartDate;
    final dateText = date == null
        ? 'Belum ditentukan'
        : DateFormat('d MMMM yyyy', 'id').format(date);
    final partnerName = couple.partnerName ?? 'Pasangan';
    final myHandle = _handleOf(user);
    final partnerHandle = _displayHandle(
      partnerName,
      couple.partnerId == null ? null : backend.userOf(couple.partnerId!),
    );

    final bucket = ref.watch(bucketProvider);
    final done = bucket.where((BucketItem b) => b.done).length;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      body: SafeArea(
        bottom: false,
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

              // Couple card: avatars → Profil / detail pasangan; the only
              // entry path to SC-16 is the Ubah pill inside the card.
              UsCoverCard(
                name: user.displayName,
                handle: myHandle,
                partnerName: partnerName,
                partnerHandle: partnerHandle,
                dateText: dateText,
                onEditDate: () => context.push('/us/relationship-date'),
                onSelfTap: () => context.push('/profile'),
                onPartnerTap: () => context.push('/us/partner'),
              ),

              const SizedBox(height: DuodleTheme.xl),
              Text('RUANG BERSAMA', style: DuodleTheme.sectionLabel),
              const SizedBox(height: DuodleTheme.s),

              SettingsCardTile(
                icon: Icons.link,
                title: 'Pasangan',
                subtitle: 'Terhubung sebagai $partnerHandle',
                trailing: const TileChevron(),
                onTap: () => context.push('/us/partner'),
              ),
              SettingsCardTile(
                icon: Icons.settings_outlined,
                title: 'Pengaturan & privasi',
                subtitle: 'Notifikasi, kunci aplikasi, visibilitas mood',
                trailing: const TileChevron(),
                onTap: () => context.push('/settings'),
              ),
              SettingsCardTile(
                icon: Icons.checklist_rounded,
                title: 'Bucket List',
                subtitle: bucket.isEmpty
                    ? 'Belum ada impian'
                    : '$done dari ${bucket.length} selesai',
                trailing: const TileChevron(),
                onTap: () => context.push('/us/bucket-list'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// FR-28: the account's own handle comes from `username`, never invented.
  static String _handleOf(UserProfile user) =>
      user.username == null ? '@${user.displayName.toLowerCase()}' : '@${user.username}';

  /// The partner record only carries minimal fields (FR-28), so the handle
  /// shown beside their avatar is derived from what we legitimately have.
  static String _displayHandle(String fallbackName, UserProfile? partner) {
    if (partner?.username != null) return '@${partner!.username}';
    final base = fallbackName
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
    return base.isEmpty ? '@pasangan' : '@$base';
  }
}
