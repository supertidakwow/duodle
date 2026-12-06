import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../core/session/session_controller.dart';

/// Bottom navigation shell per PRD-Design section 5:
/// Home / Memories / Doodle / Us. Labels always visible, not icon-only.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);

    var index = 0;
    if (location.startsWith('/memories')) {
      index = 1;
    } else if (location.startsWith('/doodle')) {
      index = 2;
    } else if (location.startsWith('/us')) {
      index = 3;
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) {
          switch (i) {
            case 0:
              context.go('/home');
            case 1:
              context.go('/memories');
            case 2:
              context.go('/doodle');
            case 3:
              context.go('/us');
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library_rounded),
            label: 'Kenangan',
          ),
          NavigationDestination(
            icon: Icon(Icons.draw_outlined),
            selectedIcon: Icon(Icons.draw_rounded),
            label: 'Doodle',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_outline),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Us',
          ),
        ],
      ),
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
    final offline = ref.watch(sessionProvider.select((s) => s.offline));
    if (!offline) return const SizedBox.shrink();
    return Material(
      color: AppColors.surfaceSecondary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 8,
          ),
          child: Row(
            children: [
              const Icon(Icons.wifi_off_outlined,
                  size: 16, color: AppColors.warning),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Kamu sedang offline. Menampilkan data terakhir yang tersedia.',
                  style: TextStyle(
                    fontFamily: DuodleTheme.fontBody,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
