import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/feature_flags.dart';
import '../core/diagnostics/error_reporter.dart';
import '../core/notifications/push_service.dart';
import '../core/session/session_controller.dart';
import 'theme/app_motion.dart';
import 'theme/app_theme.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/doodle/doodle_screens.dart';
import '../features/games/games_hub_screen.dart';
import '../features/games/tebak_coretan_screen.dart';
import '../features/games/telepati_coretan_screen.dart';
import '../features/games/titik_kotak_screen.dart';
import '../features/home/home_screen.dart';
import '../features/home/home_shell.dart';
import '../features/letters/letters_screens.dart';
import '../features/location/live_location_screen.dart';
import '../features/memories/memories_screens.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/pairing/pairing_screens.dart';
import '../features/privacy/privacy_policy_screen.dart';
import '../features/settings/settings_screens.dart';
import '../features/unavailable_screen.dart';
import '../features/us/bucket_list_screen.dart';
import '../features/us/partner_screen.dart';
import '../features/us/profile_screen.dart';
import '../features/us/relationship_date_screen.dart';
import '../features/us/us_screen.dart';

/// SC-00 bootstrap: resolve session, membership and flags, then replace to
/// SC-00 bootstrap: resolve session, membership and flags, then replace to the destination the guard picked (NAV-01).
class BootstrapScreen extends ConsumerStatefulWidget {
  const BootstrapScreen({super.key});

  @override
  ConsumerState<BootstrapScreen> createState() => _BootstrapScreenState();
}

class _BootstrapScreenState extends ConsumerState<BootstrapScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final Animation<double> _iconScale = Tween<double>(
    begin: 0.72,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.60, curve: Curves.easeOutBack),
    ),
  );
  late final Animation<double> _iconTilt = Tween<double>(
    begin: -0.06,
    end: 0.0,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.60, curve: Curves.easeOutCubic),
    ),
  );
  late final Animation<double> _iconFade = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    ),
  );
  late final Animation<double> _textFade = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.30, 0.85, curve: Curves.easeOut),
    ),
  );
  late final Animation<Offset> _textSlide = Tween<Offset>(
    begin: const Offset(0, 0.25),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.30, 0.85, curve: Curves.easeOutCubic),
    ),
  );

  bool _started = false;
  bool _animDone = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _controller.duration = AppMotion.adapt(
      context,
      const Duration(milliseconds: 900),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _resolve());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _playIntro() async {
    if (_controller.duration == Duration.zero) {
      _controller.value = 1.0;
    } else {
      await _controller.forward(from: 0);
    }
    if (mounted) setState(() => _animDone = true);
  }

  Future<void> _resolve() async {
    final introFuture = _animDone ? Future<void>.value() : _playIntro();
    try {
      await ref.read(sessionProvider.notifier).bootstrap();
    } catch (e, st) {
      ErrorReporter.recordError('bootstrap.resolve', e, st);
      await introFuture;
      // NAV-01: a network error is not a logout; offer a retry instead.
      if (mounted) setState(() => _failed = true);
      return;
    }
    await introFuture;
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    final pending = PushService.instance.consumePendingRoute();
    final target = (session.isPaired && pending != null)
        ? pending
        : _bootstrapTarget(session);
    context.replace(target);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: DuodleTheme.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(DuodleTheme.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) => Opacity(
                    opacity: _iconFade.value,
                    child: Transform.rotate(
                      angle: _iconTilt.value,
                      child: Transform.scale(
                        scale: _iconScale.value,
                        child: child,
                      ),
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 156,
                        height: 156,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: DuodleTheme.primary.withValues(alpha: 0.14),
                        ),
                      ),
                      Image.asset(
                        'assets/logo-duodle.png',
                        width: 132,
                        height: 132,
                        fit: BoxFit.contain,
                        semanticLabel: 'Logo Duodle',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: DuodleTheme.m),
                FadeTransition(
                  opacity: _textFade,
                  child: SlideTransition(
                    position: _textSlide,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Duodle', style: DuodleTheme.display1),
                        const SizedBox(height: DuodleTheme.xs),
                        Text(
                          'Ruang kecil untuk berdua',
                          style: DuodleTheme.caption,
                        ),
                      ],
                    ),
                  ),
                ),
                if (_failed) ...[
                  const SizedBox(height: DuodleTheme.xl),
                  const Text('Koneksi gagal.'),
                  const SizedBox(height: DuodleTheme.m),
                  FilledButton(
                    onPressed: () {
                      setState(() => _failed = false);
                      _resolve();
                    },
                    child: const Text('Coba lagi'),
                  ),
                ] else if (_animDone) ...[
                  const SizedBox(height: DuodleTheme.xl),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: DuodleTheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _bootstrapTarget(SessionState session) {
  if (session.phase != SessionPhase.authenticated) {
    return session.user == null ? '/onboarding' : '/auth/login';
  }
  if (session.isPaired) return '/home';
  // Pending invite that has not been joined → resume SC-07.
  return session.pendingInvite != null ? '/pairing/invite' : '/pairing';
}

/// GoRouter per SRS §2 and the v0.3 navigation contract.
///   their scroll position and selection (NAV-02).
GoRouter buildRouter(Ref ref) {
  final refresh = ref.read(sessionRefreshProvider);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final flags = ref.read(featureFlagsProvider);
      final path = state.uri.path;

      // The bootstrap route resolves its own target after GET /me.
      if (path == '/') return null;

      final isPublic =
          path == '/onboarding' ||
          path.startsWith('/auth') ||
          path == '/privacy-policy' ||
          path.startsWith('/pairing') ||
          path == '/unavailable';

      if (session.phase != SessionPhase.authenticated) {
        return isPublic ? null : '/onboarding';
      }
      // Authenticated but unpaired: the room is browsable ("lihat-lihat
      if (!session.isPaired) {
        return null;
      }
      // Paired: guest/pairing screens are not part of the room IA.
      if (path == '/onboarding' ||
          path.startsWith('/auth') ||
          path.startsWith('/pairing')) {
        return '/home';
      }
      // NAV-07: guarded features must not be reachable by direct URL.
      if (((path.startsWith('/us/location') || path.startsWith('/us/places')) &&
              !flags.liveLocation) ||
          (path.startsWith('/settings/widgets') && !flags.homeWidget) ||
          (path.startsWith('/settings/export') && !flags.dataExport)) {
        return '/unavailable';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const BootstrapScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/privacy-policy',
        builder: (context, state) => const PrivacyPolicyScreen(),
      ),
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      // SC-03V: shown after signup when email verification is enabled.
      GoRoute(
        path: '/auth/verify',
        builder: (context, state) =>
            VerifyEmailScreen(email: state.uri.queryParameters['email']),
      ),
      GoRoute(
        path: '/auth/forgot',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/unavailable',
        builder: (context, state) => const UnavailableScreen(),
      ),
      // ── Pairing (no navbar before the room is active — NAV-10) ──────────
      GoRoute(
        path: '/pairing',
        builder: (context, state) => const PairingScreen(),
      ),
      GoRoute(
        path: '/pairing/invite',
        builder: (context, state) => const PairingScreen(initialTab: 0),
      ),
      GoRoute(
        path: '/pairing/join',
        builder: (context, state) => const PairingScreen(initialTab: 1),
      ),
      GoRoute(
        path: '/pairing/confirm',
        builder: (context, state) =>
            PairingConfirmScreen(inviterName: state.uri.queryParameters['from'] ?? ''),
      ),
      // ── Account exits reachable while unpaired (SC-06 → SC-35) ──────────
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      // ── Room: four persistent branches (NAV-02) ─────────────────────────
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            HomeShell(shell: shell, location: state.uri.path),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/memories',
                builder: (context, state) => const MemoriesScreen(),
                routes: [
                  // Kalender is a subview of Kenangan and keeps the navbar
                  GoRoute(
                    path: 'calendar',
                    builder: (context, state) => const CalendarScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/letters',
                builder: (context, state) => const LettersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/us',
                builder: (context, state) => const UsScreen(),
              ),
            ],
          ),
        ],
      ),
      // ── Room surfaces WITHOUT navbar (contract: detail, editor, profil,
      GoRoute(
        path: '/letters/new',
        builder: (context, state) =>
            ComposeLetterScreen(fallback: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: '/letters/:id',
        builder: (context, state) =>
            LetterDetailScreen(letterId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/memories/source',
        builder: (context, state) => const MemorySourceSheetRoute(),
      ),
      GoRoute(
        path: '/memories/new',
        builder: (context, state) => const AddMemoryScreen(),
      ),
      GoRoute(
        path: '/memories/:id',
        builder: (context, state) =>
            MemoryDetailScreen(memoryId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/memories/calendar/event',
        builder: (context, state) =>
            EventEditorScreen(eventId: state.uri.queryParameters['id']),
      ),
      GoRoute(
        path: '/doodle',
        builder: (context, state) =>
            DoodleCanvasScreen(returnTo: state.uri.queryParameters['return']),
      ),
      GoRoute(
        path: '/doodles',
        builder: (context, state) =>
            DoodleGalleryScreen(returnTo: state.uri.queryParameters['return']),
      ),
      GoRoute(
        path: '/doodles/:id',
        builder: (context, state) =>
            DoodleDetailScreen(doodleId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/us/bucket-list',
        builder: (context, state) => const BucketListScreen(),
      ),
      GoRoute(
        path: '/us/relationship-date',
        builder: (context, state) => const RelationshipDateScreen(),
      ),
      GoRoute(
        path: '/us/partner',
        builder: (context, state) => const PartnerScreen(),
      ),
      GoRoute(
        path: '/us/location',
        builder: (context, state) => const LiveLocationScreen(),
      ),
      GoRoute(
        path: '/us/places',
        builder: (context, state) => const LiveLocationScreen(),
      ),
      GoRoute(
        path: '/us/games',
        builder: (context, state) => const GamesHubScreen(),
      ),
      GoRoute(
        path: '/us/games/tebak-coretan',
        builder: (context, state) => const TebakCoretanScreen(),
      ),
      GoRoute(
        path: '/us/games/telepati-coretan',
        builder: (context, state) => const TelepatiCoretanScreen(),
      ),
      GoRoute(
        path: '/us/games/titik-kotak',
        builder: (context, state) => const TitikKotakScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/settings/storage',
        builder: (context, state) => const StorageScreen(),
      ),
    ],
    errorBuilder: (context, state) => const UnavailableScreen(),
  );
}

final routerProvider = Provider<GoRouter>((ref) => buildRouter(ref));
