import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'journal.dart';
import 'memories.dart';
import 'drawing.dart';
import '../features/home/widget_preview_screen.dart';

import '../core/session/session_controller.dart';
import '../features/auth/auth_screens.dart';
import '../features/doodle/doodle_screen.dart';
import '../features/home/home_screen.dart';
import '../features/memories/memories_screen.dart';
import '../features/home/home_shell.dart';
import '../features/letters/letters_screens.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/pairing/pairing_screens.dart';
import '../features/us/profile_screen.dart';
import '../features/us/settings_screens.dart';
import '../features/us/us_screen.dart';

final _albumProvider = Provider<Album>((ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.couple?.id)));
  return Album();
});
final _drawingsProvider = Provider<List<Drawing>>((ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.couple?.id)));
  return [];
});

/// GoRouter per SRS section 2 (Riverpod + GoRouter).
/// Auth and pairing guards: unauthenticated users land on onboarding;
/// unpaired users land on pairing; private routes require an active room.
GoRouter buildRouter(Ref ref) {
  return GoRouter(
    initialLocation: '/onboarding',
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final path = state.uri.path;
      if (path == '/contoh') return null;
      final isPublic =
          path == '/onboarding' ||
          path == '/login' ||
          path == '/register' ||
          path.startsWith('/pairing');

      if (session.phase != SessionPhase.authenticated) {
        return isPublic ? null : '/onboarding';
      }
      // Authenticated but not paired: allow pairing and auth screens only.
      if (!session.isPaired) {
        return isPublic ? null : '/pairing';
      }
      // Paused: authenticated+paired users skip onboarding/auth/pairing.
      if (path == '/onboarding' || path == '/login' || path == '/register') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/contoh', builder: (_, _) => const Journal()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/pairing',
        builder: (context, state) => const PairingScreen(),
        routes: [
          GoRoute(
            path: 'enter',
            builder: (context, state) => const EnterCodeScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/widget-preview',
        builder: (_, _) => const WidgetPreviewScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => HomeShell(
          location: state.uri.path,
          child: Column(
            children: [
              const OfflineBanner(),
              Expanded(child: child),
            ],
          ),
        ),
        routes: [
          GoRoute(
            path: '/letters',
            builder: (context, state) => const LettersScreen(),
            routes: [
              GoRoute(
                path: 'compose',
                builder: (context, state) => const ComposeLetterScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) =>
                    LetterDetailScreen(letterId: state.pathParameters['id']!),
              ),
            ],
          ),
          GoRoute(
            path: '/memories',
            builder: (_, _) => Memories(ref.read(_albumProvider)),
          ),
          GoRoute(
            path: '/doodle',
            builder: (_, _) => DoodleGallery(ref.read(_drawingsProvider)),
          ),
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/memories',
            builder: (context, state) => const MemoriesScreen(),
          ),
          GoRoute(
            path: '/doodle',
            builder: (context, state) => const DoodleScreen(),
          ),
          GoRoute(
            path: '/us',
            builder: (context, state) => const UsScreen(),
            routes: [
              GoRoute(
                path: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
              GoRoute(
                path: 'notifications',
                builder: (context, state) => const NotificationsScreen(),
              ),
              GoRoute(
                path: 'privacy',
                builder: (context, state) => const PrivacyScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) =>
        const Scaffold(body: Center(child: Text('Halaman tidak ditemukan.'))),
  );
}

final routerProvider = Provider<GoRouter>((ref) => buildRouter(ref));
