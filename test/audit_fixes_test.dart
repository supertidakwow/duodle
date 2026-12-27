import 'package:duodle/app/router.dart';
import 'package:duodle/core/data/errors.dart';
import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/data/supabase_backend.dart';
import 'package:duodle/core/notifications/push_service.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/location/live_location_screen.dart';
import 'package:duodle/features/onboarding/onboarding_screen.dart';
import 'package:duodle/features/pairing/pairing_screens.dart';
import 'package:duodle/features/settings/settings_screens.dart';
import 'package:duodle/features/us/us_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/mock_backend.dart';

class _PreloadedSession extends SessionController {
  _PreloadedSession(super.backend, super.refresh, SessionState initial) {
    state = initial;
  }
}

void main() {
  tearDown(() {
    PushService.instance.consumePendingRoute();
  });

  group('PushService.routeForPayload (NAV-04)', () {
    const validUuid = '12345678-1234-4abc-8def-1234567890ab';

    test('maps allowlisted types with valid UUIDs and without IDs', () {
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': validUuid}),
        '/letters/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'letter'}), '/letters');
      expect(
        PushService.routeForPayload({'type': 'memory', 'id': validUuid}),
        '/memories/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'memory'}), '/memories');
      expect(
        PushService.routeForPayload({'type': 'doodle', 'id': validUuid}),
        '/doodles/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'doodle'}), '/doodles');
      expect(PushService.routeForPayload({'type': 'mood'}), '/home');
      expect(
        PushService.routeForPayload({'type': 'calendar'}),
        '/memories/calendar',
      );
      expect(
        PushService.routeForPayload({'type': 'bucket_item'}),
        '/us/bucket-list',
      );
      expect(PushService.routeForPayload({'type': 'location'}), '/us/location');
    });

    test('rejects unknown types, non-string IDs, and malformed/malicious IDs', () {
      expect(PushService.routeForPayload({'type': 'unknown'}), isNull);
      expect(PushService.routeForPayload({'type': '../settings'}), isNull);
      expect(
        PushService.routeForPayload({'type': 'https://evil.example'}),
        isNull,
      );
      expect(PushService.routeForPayload({}), isNull);
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': '../settings'}),
        isNull,
      );
      expect(
        PushService.routeForPayload({
          'type': 'memory',
          'id': 'https://evil.example',
        }),
        isNull,
      );
      expect(
        PushService.routeForPayload({'type': 'doodle', 'id': 12345}),
        isNull,
      );
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': ''}),
        '/letters',
      );
    });
  });

  group('PushService pending cold-start route', () {
    test('stashRoute is consumed once and then returns null', () {
      expect(PushService.instance.consumePendingRoute(), isNull);
      PushService.instance.stashRoute('/us/location');
      expect(PushService.instance.consumePendingRoute(), '/us/location');
      expect(PushService.instance.consumePendingRoute(), isNull);
    });

    testWidgets('BootstrapScreen opens stashed route when paired', (
      tester,
    ) async {
      final backend = MockBackend();
      late UserProfile user;
      late Couple couple;
      await tester.runAsync(() async {
        user = await backend.register(
          email: 'a@duodle.test',
          password: 'password123',
          displayName: 'A',
        );
        final partner = await backend.register(
          email: 'b@duodle.test',
          password: 'password123',
          displayName: 'B',
        );
        final invite = await backend.createInvite(user);
        await backend.acceptInvite(acceptor: partner, code: invite.code);
        couple = backend.coupleOf(user.id)!;
      });

      PushService.instance.stashRoute('/us/location');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(backend),
            sessionProvider.overrideWith(
              (ref) => _PreloadedSession(
                backend,
                ref.read(sessionRefreshProvider),
                SessionState(
                  user: user,
                  couple: couple,
                  phase: SessionPhase.authenticated,
                ),
              ),
            ),
          ],
          child: Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              locale: const Locale('id'),
              supportedLocales: const [Locale('id')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: ref.watch(routerProvider),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LiveLocationScreen), findsOneWidget);
      expect(PushService.instance.consumePendingRoute(), isNull);
    });

    testWidgets(
      'BootstrapScreen discards stashed route when unauthenticated',
      (tester) async {
        final backend = MockBackend();
        PushService.instance.stashRoute('/us/location');

        await tester.pumpWidget(
          ProviderScope(
            overrides: [backendProvider.overrideWithValue(backend)],
            child: Consumer(
              builder: (context, ref, _) => MaterialApp.router(
                locale: const Locale('id'),
                supportedLocales: const [Locale('id')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                routerConfig: ref.watch(routerProvider),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(PushService.instance.consumePendingRoute(), isNull);
      },
    );
  });

  group('SupabaseBackend.mapAccountDeletionError', () {
    test('maps REAUTH_REQUIRED and 401/403 to AuthException', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 403,
          code: 'REAUTH_REQUIRED',
        ),
        isA<AuthException>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 401),
        isA<AuthException>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 403),
        isA<AuthException>(),
      );
    });

    test('maps UPLOAD_RECONCILIATION_REQUIRED to ConflictException', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 409,
          code: 'UPLOAD_RECONCILIATION_REQUIRED',
        ),
        isA<ConflictException>(),
      );
    });

    test('maps generic 500/503 errors to StateError', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 500,
          code: 'INTERNAL_ERROR',
        ),
        isA<StateError>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 503),
        isA<StateError>(),
      );
    });
  });

  group('Unpaired Profile and Settings access', () {
    testWidgets(
      'PairingScreen exposes Profil & Pengaturan and hides Akhiri ruang',
      (tester) async {
        final backend = MockBackend();
        late UserProfile user;
        await tester.runAsync(() async {
          user = await backend.register(
            email: 'unpaired-settings@duodle.test',
            password: 'password123',
            displayName: 'Nadia',
          );
        });

        final router = GoRouter(
          initialLocation: '/pairing',
          routes: [
            GoRoute(
              path: '/pairing',
              builder: (_, _) => const PairingScreen(),
            ),
            GoRoute(
              path: '/settings',
              builder: (_, _) => const SettingsScreen(),
            ),
            GoRoute(
              path: '/us',
              builder: (_, _) => const UsScreen(),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              backendProvider.overrideWithValue(backend),
              sessionProvider.overrideWith(
                (ref) => _PreloadedSession(
                  backend,
                  ref.read(sessionRefreshProvider),
                  SessionState(user: user, phase: SessionPhase.authenticated),
                ),
              ),
            ],
            child: MaterialApp.router(
              locale: const Locale('id'),
              supportedLocales: const [Locale('id')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: router,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byTooltip('Profil'), findsOneWidget);
        expect(find.byTooltip('Pengaturan & privasi'), findsOneWidget);

        await tester.tap(find.byTooltip('Pengaturan & privasi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(SettingsScreen), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Hapus akun'),
          150,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Hapus akun'), findsOneWidget);
        expect(find.text('Akhiri ruang'), findsNothing);

        router.go('/us');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Ajak pasangan'), findsOneWidget);
        expect(find.text('Profil'), findsOneWidget);
        expect(find.text('Pengaturan & privasi'), findsOneWidget);
      },
    );
  });
}
