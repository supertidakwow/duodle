import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/duodle_app.dart';
import 'core/config/supabase_env.dart';
import 'app/router.dart';
import 'core/notifications/push_service.dart';
import 'core/session/session_controller.dart';

@pragma('vm:entry-point')
Future<void> backgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  // Optional at build time: --dart-define-from-file=.env.json selects the
  // real backend; otherwise the in-memory backend runs.
  final container = ProviderContainer();
  if (SupabaseEnv.configured) {
    await Supabase.initialize(
      url: SupabaseEnv.url,
      publishableKey: SupabaseEnv.key,
    );
    // The OAuth callback (deep link) signs in outside any screen: resolve
    // the session and let the bootstrap route pick the destination.
    Supabase.instance.client.auth.onAuthStateChange.listen((data) async {
      if (data.event != AuthChangeEvent.signedIn) return;
      await container.read(sessionProvider.notifier).bootstrap();
      container.read(routerProvider).go('/');
      await PushService.instance.registerCurrentToken();
    });
  }
  unawaited(PushService.instance.init());
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DuodleApp(),
    ),
  );
}
