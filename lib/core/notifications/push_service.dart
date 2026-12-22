// getToken/onTokenRefresh are deprecated in favor of register/onRegistered,
// which yield the Firebase Installation ID, not an FCM send token.
// ignore_for_file: deprecated_member_use
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_env.dart';

/// FCM wiring: permission, device token registration (device_tokens), token
/// refresh and foreground display. Server pushes come from the
/// send-notification edge function; content is a generic preview (FR-29).
class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const _channel = AndroidNotificationChannel(
    'duodle_messages',
    'Duodle',
    description: 'Surat, mood, kenangan dan coretan baru',
    importance: Importance.high,
  );

  final _local = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get _supabaseConfigured => SupabaseEnv.configured;

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);

    await _registerToken(await messaging.getToken());
    messaging.onTokenRefresh.listen(_registerToken);
    // Foreground pushes are not shown by the OS: mirror them locally.
    FirebaseMessaging.onMessage.listen((message) {
      final n = message.notification;
      if (n == null) return;
      _local.show(
        id: n.hashCode,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _channel.id,
            _channel.name,
            channelDescription: _channel.description,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    });
  }

  /// Called after sign-in: the token may predate the session.
  Future<void> registerCurrentToken() async {
    await _registerToken(await FirebaseMessaging.instance.getToken());
  }

  Future<void> _registerToken(String? token) async {
    if (token == null || !_supabaseConfigured) return;
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      await client.from('device_tokens').upsert({
        'token': token,
        'user_id': userId,
        'platform': 'android',
      });
    } catch (_) {
      // Token registration retries on the next refresh; never block the UI.
    }
  }
}
