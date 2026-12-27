import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/location/live_location_controller.dart';
import '../../core/session/session_controller.dart';
import '../../shared/widgets/doodle_button.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/settings_card_tile.dart';
import 'bucket_provider.dart';
import 'us_cover_card.dart';

/// SC-15 / DS-07 "Kita" per duodle.pen: couple card and the RUANG BERSAMA rows.
class UsScreen extends ConsumerWidget {
  const UsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    if (user == null) {
      // The guard sends unauthenticated sessions to /onboarding; defensive fallback.
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        body: EmptyState(
          icon: Icons.people_outline,
          title: 'Ruang kalian belum aktif',
          message: 'Ajak pasanganmu masuk ke ruang bersama untuk mulai.',
          ctaLabel: 'Ajak pasangan',
          onCta: () => context.go('/pairing'),
        ),
      );
    }

    if (couple == null || !session.isPaired) {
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
                PaperCard(
                  variant: PaperCardVariant.note,
                  padding: const EdgeInsets.all(DuodleTheme.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Ruang kalian belum aktif', style: DuodleTheme.title),
                      const SizedBox(height: DuodleTheme.xs),
                      Text(
                        'Ajak pasanganmu masuk ke ruang bersama untuk mulai.',
                        style: DuodleTheme.body.copyWith(
                          color: DuodleTheme.muted,
                        ),
                      ),
                      const SizedBox(height: DuodleTheme.m),
                      DoodleButton(
                        label: 'Ajak pasangan',
                        expanded: true,
                        onPressed: () => context.go('/pairing'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DuodleTheme.xl),
                Text('AKUN', style: DuodleTheme.sectionLabel),
                const SizedBox(height: DuodleTheme.s),
                SettingsCardTile(
                  icon: Icons.person_outline,
                  title: 'Profil',
                  subtitle: 'Ubah nama, kata sandi, atau keluar',
                  trailing: const TileChevron(),
                  onTap: () => context.push('/profile'),
                ),
                SettingsCardTile(
                  icon: Icons.settings_outlined,
                  title: 'Pengaturan & privasi',
                  subtitle: 'Notifikasi, privasi & hapus akun',
                  trailing: const TileChevron(),
                  onTap: () => context.push('/settings'),
                ),
              ],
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
    final liveLocationEnabled = ref.watch(liveLocationEnabledProvider);
    final sharingLocation = ref.watch(liveLocationProvider).isSharing;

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
              if (liveLocationEnabled)
                SettingsCardTile(
                  icon: Icons.my_location_rounded,
                  title: 'Lokasi langsung',
                  subtitle: sharingLocation
                      ? 'Aktif di latar belakang'
                      : 'Nonaktif',
                  trailing: const TileChevron(),
                  onTap: () => context.push('/us/location'),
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
              SettingsCardTile(
                icon: Icons.extension_outlined,
                title: 'Buku Main',
                subtitle: 'Tebak Coretan, Telepati & Titik Kotak',
                trailing: const TileChevron(),
                onTap: () => context.push('/us/games'),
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
