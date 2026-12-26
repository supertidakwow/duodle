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

  static final _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// NAV-04: allowlist notification types and opaque UUID references only.
  /// Rejects unknown types or malformed IDs so pushes cannot trigger arbitrary routes.
  static String? routeForPayload(Map<String, dynamic> data) {
    final type = data['type'];
    if (type is! String || type.isEmpty) return null;
    final rawId = data['id'];
    String? id;
    if (rawId != null) {
      if (rawId is! String) return null;
      if (rawId.isNotEmpty) {
        if (!_uuidPattern.hasMatch(rawId)) return null;
        id = rawId;
      }
    }
    return switch (type) {
      'letter' => id != null ? '/letters/$id' : '/letters',
      'memory' => id != null ? '/memories/$id' : '/memories',
      'doodle' => id != null ? '/doodles/$id' : '/doodles',
      'mood' => '/home',
      'calendar' => '/memories/calendar',
      'bucket_item' => '/us/bucket-list',
      'location' => '/us/location',
      _ => null,
    };
  }

  final _local = FlutterLocalNotificationsPlugin();
  void Function(String route)? _onNavigate;
  String? _pendingRoute;
  bool _ready = false;

  void stashRoute(String route) => _pendingRoute = route;

  String? consumePendingRoute() {
    final route = _pendingRoute;
    _pendingRoute = null;
    return route;
  }

  bool get _supabaseConfigured => SupabaseEnv.configured;

  Future<void> init({void Function(String route)? onNavigate}) async {
    if (onNavigate != null) _onNavigate = onNavigate;
    if (_ready) return;
    _ready = true;
    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission();
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (response) =>
          _navigate(response.payload),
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
        payload: routeForPayload(message.data),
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
    FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedMessage);
    final initial = await messaging.getInitialMessage();
    if (initial != null) _handleOpenedMessage(initial);
  }

  void _navigate(String? route) {
    if (route != null && route.startsWith('/')) _onNavigate?.call(route);
  }

  void _handleOpenedMessage(RemoteMessage message) {
    _navigate(routeForPayload(message.data));
  }

  /// Called after sign-in: the token may predate the session.
  Future<void> registerCurrentToken() async {
    try {
      await _registerToken(await FirebaseMessaging.instance.getToken());
    } catch (_) {
      // Never surface background FCM failures as unhandled async errors.
    }
  }

  /// Best-effort removal of this device's token before sign-out so a logged-out
  /// device stops receiving background pushes.
  Future<void> unregisterCurrentToken() async {
    if (!_supabaseConfigured) return;
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await client
          .from('device_tokens')
          .delete()
          .eq('token', token)
          .eq('user_id', userId);
    } catch (_) {
      // Never block logout on network or FCM token cleanup errors.
    }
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
