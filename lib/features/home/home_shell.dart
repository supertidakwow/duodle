import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_typography.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/session/session_controller.dart';

/// Bottom navigation shell per PRD-Design section 5.
/// MVP P0 shows Home and Us only; Memories and Doodle tabs are hidden until
/// functional — no dead tabs, labels always visible, not icon-only.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    final destinations = <Widget>[
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Home',
      ),
      const NavigationDestination(
        icon: Icon(Icons.favorite_outline),
        selectedIcon: Icon(Icons.favorite_rounded),
        label: 'Us',
      ),
    ];

    var index = 0;
    if (location.startsWith('/us')) index = 1;

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) {
          switch (i) {
            case 0:
              context.go('/home');
            case 1:
              context.go('/us');
          }
        },
        destinations: destinations,
      ),
      // Session is guaranteed by the router redirect; this guard is for
      // safety after unpair.
      extendBody: false,
      floatingActionButton: session.isPaired && location.startsWith('/home')
          ? FloatingActionButton(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.onPrimary,
              tooltip: 'Tulis surat',
              onPressed: () => context.push('/letters/compose'),
              child: const Icon(Icons.edit_note_rounded),
            )
          : null,
    );
  }
}

/// Offline banner per DS-04: shows cached-data notice, never penalizes.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(
      sessionProvider.select((s) => s.offline),
    );
    if (!offline) return const SizedBox.shrink();
    return Material(
      color: AppColors.surfaceSecondary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pageMargin,
            vertical: AppSpacing.s,
          ),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_outlined,
                  size: 16, color: AppColors.warning),
              const SizedBox(width: AppSpacing.s),
              Expanded(
                child: Text(
                  'Kamu sedang offline. Menampilkan data terakhir yang tersedia.',
                  style: AppTypography.caption(context)
                      .copyWith(color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
