import 'package:duodle/core/data/backend.dart';
import 'package:duodle/core/data/errors.dart';
import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/data/supabase_backend.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/auth/login_screen.dart';
import 'package:duodle/features/auth/register_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

class _ConfirmRequiredBackend implements DuodleBackend {
  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String displayName,
  }) async {
    throw AuthException(
      'EMAIL_NOT_CONFIRMED',
      'Cek email untuk menyelesaikan pendaftaran.',
    );
  }

  @override
  Future<UserProfile> login({
    required String email,
    required String password,
  }) async {
    throw AuthException(
      'EMAIL_NOT_CONFIRMED',
      'Email belum diverifikasi.',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('SupabaseBackend.mapAuthError normalizes common auth errors', () {
    expect(
      SupabaseBackend.mapAuthError(
        const AuthApiException('Email not confirmed', code: 'email_not_confirmed'),
      ).code,
      'EMAIL_NOT_CONFIRMED',
    );
    expect(
      SupabaseBackend.mapAuthError(
        const AuthApiException('User already registered', code: 'user_already_exists'),
      ).code,
      'EMAIL_TAKEN',
    );
    expect(
      SupabaseBackend.mapAuthError(
        const AuthApiException('Invalid login credentials', code: 'invalid_credentials'),
      ).code,
      'INVALID_CREDENTIALS',
    );
  });

  testWidgets('RegisterScreen routes unconfirmed signup to VerifyEmailScreen', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/auth/register',
      routes: [
        GoRoute(
          path: '/auth/register',
          builder: (_, _) => const RegisterScreen(),
        ),
        GoRoute(
          path: '/auth/verify',
          builder: (_, state) =>
              VerifyEmailScreen(email: state.uri.queryParameters['email']),
        ),
        GoRoute(
          path: '/auth/login',
          builder: (_, _) => const LoginScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      overrides: [
        backendProvider.overrideWithValue(_ConfirmRequiredBackend()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Ayu');
    await tester.enterText(fields.at(1), 'ayu@duodle.test');
    await tester.enterText(fields.at(2), 'password123');
    await tester.tap(find.text('Daftar'));
    await tester.pumpAndSettle();

    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.text('ayu@duodle.test'), findsOneWidget);
    expect(
      container.read(sessionProvider).phase,
      SessionPhase.unauthenticated,
    );
  });

  testWidgets('LoginScreen routes email_not_confirmed to VerifyEmailScreen', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/auth/login',
      routes: [
        GoRoute(
          path: '/auth/login',
          builder: (_, _) => const LoginScreen(),
        ),
        GoRoute(
          path: '/auth/verify',
          builder: (_, state) =>
              VerifyEmailScreen(email: state.uri.queryParameters['email']),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendProvider.overrideWithValue(_ConfirmRequiredBackend()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'ayu@duodle.test');
    await tester.enterText(fields.at(1), 'password123');
    await tester.tap(find.text('Masuk').last);
    await tester.pumpAndSettle();

    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(find.text('ayu@duodle.test'), findsOneWidget);
  });
}
