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
    const paths = ['/home', '/memories', '/doodle', '/letters', '/us'];
    const labels = ['Beranda', 'Kenangan', 'Coretan', 'Surat', 'Kita'];
    const icons = [
      Icons.home_outlined,
      Icons.photo_library_outlined,
      Icons.draw_outlined,
      Icons.mail_outline,
      Icons.people_outline,
    ];
    final index = paths.indexWhere((path) => location.startsWith(path));
    return Scaffold(
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.outlineDecorative),
              borderRadius: BorderRadius.circular(28),
            ),
            child: NavigationBar(
              height: 72,
              backgroundColor: Colors.transparent,
              selectedIndex: index < 0 ? 0 : index,
              onDestinationSelected: (i) => context.go(paths[i]),
              destinations: [
                for (var i = 0; i < paths.length; i++)
                  NavigationDestination(
                    icon: i == 2
                        ? Container(
                            padding: const EdgeInsets.all(10),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.draw_outlined,
                              color: Colors.white,
                              size: 21,
                            ),
                          )
                        : Icon(icons[i]),
                    label: labels[i],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Offline banner per DS-04: shows cached-data notice, never penalizes.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(sessionProvider.select((s) => s.offline));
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
              const Icon(
                Icons.wifi_off_outlined,
                size: 16,
                color: AppColors.warning,
              ),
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
