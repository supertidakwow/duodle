import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/duodle_app.dart';
import 'app/theme/theme_mode_provider.dart';
import 'core/config/supabase_env.dart';
import 'core/data/local_store.dart';
import 'core/diagnostics/error_reporter.dart';
import 'app/router.dart';
import 'core/notifications/push_service.dart';
import 'core/session/session_controller.dart';

@pragma('vm:entry-point')
Future<void> backgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorReporter.installGlobalHandlers();
  try {
    await LocalStore.init();
  } catch (_) {
    // Allow startup to continue even if local storage init fails early.
  }
  if (!SupabaseEnv.configured) {
    runApp(const MissingConfiguration());
    return;
  }
  await Firebase.initializeApp();
  FirebaseMessaging.onBackgroundMessage(backgroundHandler);
  final savedThemeMode = await loadSavedThemeMode();
  final container = ProviderContainer(
    overrides: [initialThemeModeProvider.overrideWithValue(savedThemeMode)],
  );
  await Supabase.initialize(
    url: SupabaseEnv.url,
    publishableKey: SupabaseEnv.key,
  );
  // The OAuth callback (deep link) signs in outside any screen: resolve
  // the session and let the bootstrap route pick the destination.
  Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
    if (data.event != AuthChangeEvent.signedIn) return;
    final alreadySignedIn =
        container.read(sessionProvider).phase == SessionPhase.authenticated;
    unawaited(PushService.instance.registerCurrentToken());
    if (alreadySignedIn) return;
    await container.read(sessionProvider.notifier).bootstrap();
    container.read(routerProvider).go('/');
  });
  unawaited(
    PushService.instance.init(
      onNavigate: (route) {
        final session = container.read(sessionProvider);
        if (session.isPaired) {
          container.read(routerProvider).go(route);
        } else if (session.phase != SessionPhase.authenticated) {
          PushService.instance.stashRoute(route);
        }
      },
    ),
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const DuodleApp()),
  );
}

class MissingConfiguration extends StatelessWidget {
  const MissingConfiguration({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
    home: Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Duodle belum terhubung ke Supabase.\n\n'
              'Isi SUPABASE_URL dan SUPABASE_PUBLISHABLE_KEY di .env.json, '
              'lalu jalankan flutter run --dart-define-from-file=.env.json.',
            ),
          ),
        ),
      ),
    ),
  );
}
