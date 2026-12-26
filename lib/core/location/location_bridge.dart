import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

/// Native Android location permission & foreground service snapshot.
class LocationPermissionStatus {
  const LocationPermissionStatus({
    this.supported = false,
    this.running = false,
    this.hasForegroundPermission = false,
    this.hasBackgroundPermission = false,
    this.hasNotificationPermission = false,
    this.locationServicesEnabled = false,
    this.lastLocation,
  });

  final bool supported;
  final bool running;
  final bool hasForegroundPermission;
  final bool hasBackgroundPermission;
  final bool hasNotificationPermission;
  final bool locationServicesEnabled;
  final LocationFixPayload? lastLocation;

  factory LocationPermissionStatus.fromMap(Map<Object?, Object?> raw) {
    final last = raw['lastLocation'];
    return LocationPermissionStatus(
      supported: true,
      running: raw['running'] == true,
      hasForegroundPermission: raw['hasForegroundPermission'] == true,
      hasBackgroundPermission: raw['hasBackgroundPermission'] == true,
      hasNotificationPermission: raw['hasNotificationPermission'] == true,
      locationServicesEnabled: raw['locationServicesEnabled'] == true,
      lastLocation: last is Map
          ? LocationFixPayload.fromMap(last)
          : null,
    );
  }
}

class LocationFixPayload {
  const LocationFixPayload({
    required this.latitude,
    required this.longitude,
    required this.updatedAt,
    this.accuracyMeters,
    this.heading,
    this.speedMps,
  });

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
  final double? heading;
  final double? speedMps;
  final DateTime updatedAt;

  factory LocationFixPayload.fromMap(Map<Object?, Object?> raw) {
    final ts = raw['updatedAt'];
    final updatedAt = ts is String
        ? (DateTime.tryParse(ts)?.toLocal() ?? DateTime.now())
        : DateTime.now();
    return LocationFixPayload(
      latitude: (raw['latitude'] as num).toDouble(),
      longitude: (raw['longitude'] as num).toDouble(),
      accuracyMeters: (raw['accuracyMeters'] as num?)?.toDouble(),
      heading: (raw['heading'] as num?)?.toDouble(),
      speedMps: (raw['speedMps'] as num?)?.toDouble(),
      updatedAt: updatedAt,
    );
  }
}

sealed class LocationServiceEvent {
  const LocationServiceEvent();

  static LocationServiceEvent? fromRaw(Object? raw) {
    if (raw is! Map) return null;
    switch (raw['type']) {
      case 'location':
        return LocationFixEvent(LocationFixPayload.fromMap(raw));
      case 'state':
        return LocationStateEvent(
          running: raw['running'] == true,
          reason: raw['reason'] as String? ?? 'sync',
        );
      case 'error':
        return LocationErrorEvent(
          code: raw['code'] as String? ?? 'UNKNOWN',
          message: raw['message'] as String? ?? 'Gagal membaca lokasi.',
        );
      default:
        return null;
    }
  }
}

class LocationFixEvent extends LocationServiceEvent {
  const LocationFixEvent(this.fix);
  final LocationFixPayload fix;
}

class LocationStateEvent extends LocationServiceEvent {
  const LocationStateEvent({required this.running, required this.reason});
  final bool running;
  final String reason;
}

class LocationErrorEvent extends LocationServiceEvent {
  const LocationErrorEvent({required this.code, required this.message});
  final String code;
  final String message;
}

class StartTrackingResult {
  const StartTrackingResult({required this.ok, this.error, this.message});
  final bool ok;
  final String? error;
  final String? message;
}

/// Platform seam for Android `LiveLocationService`.
abstract interface class LiveLocationBridge {
  Stream<LocationServiceEvent> get events;
  Future<LocationPermissionStatus> getStatus();
  Future<LocationPermissionStatus> requestPermissions({
    bool requestBackground = false,
  });
  Future<void> openAppSettings();
  Future<StartTrackingResult> startTracking({
    required String supabaseUrl,
    required String apiKey,
    required String accessToken,
    required String coupleId,
    required String userId,
    required int intervalMs,
    required double minDistanceMeters,
  });
  Future<void> updateAuthToken(String? accessToken);
  Future<void> stopTracking({bool deleteRemote = true});
  Future<bool> openInMaps({
    required double latitude,
    required double longitude,
    required String label,
  });
}

class MethodChannelLiveLocationBridge implements LiveLocationBridge {
  MethodChannelLiveLocationBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _method =
           methodChannel ??
           const MethodChannel('com.subbar.duodle/live_location'),
       _events =
           eventChannel ??
           const EventChannel('com.subbar.duodle/live_location_events');

  final MethodChannel _method;
  final EventChannel _events;
  Stream<LocationServiceEvent>? _cachedStream;

  bool get _isAndroid => Platform.isAndroid;

  @override
  Stream<LocationServiceEvent> get events {
    if (!_isAndroid) return const Stream<LocationServiceEvent>.empty();
    return _cachedStream ??= _events
        .receiveBroadcastStream()
        .map(LocationServiceEvent.fromRaw)
        .where((e) => e != null)
        .cast<LocationServiceEvent>()
        .handleError((Object _) {
          // Non-Android / test hosts may not implement the EventChannel.
        });
  }

  @override
  Future<LocationPermissionStatus> getStatus() async {
    if (!_isAndroid) return const LocationPermissionStatus();
    try {
      final raw = await _method.invokeMethod<Map<Object?, Object?>>('getStatus');
      if (raw == null) return const LocationPermissionStatus();
      return LocationPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const LocationPermissionStatus();
    } on PlatformException {
      return const LocationPermissionStatus();
    }
  }

  @override
  Future<LocationPermissionStatus> requestPermissions({
    bool requestBackground = false,
  }) async {
    if (!_isAndroid) return const LocationPermissionStatus();
    try {
      final raw = await _method.invokeMethod<Map<Object?, Object?>>(
        'requestPermissions',
        {'requestBackground': requestBackground},
      );
      if (raw == null) return const LocationPermissionStatus();
      return LocationPermissionStatus.fromMap(raw);
    } on MissingPluginException {
      return const LocationPermissionStatus();
    } on PlatformException {
      return const LocationPermissionStatus();
    }
  }

  @override
  Future<void> openAppSettings() async {
    if (!_isAndroid) return;
    try {
      await _method.invokeMethod<void>('openAppSettings');
    } on MissingPluginException {
      // No-op in tests / unsupported hosts.
    } on PlatformException {
      // Ignore launcher failures gracefully.
    }
  }

  @override
  Future<StartTrackingResult> startTracking({
    required String supabaseUrl,
    required String apiKey,
    required String accessToken,
    required String coupleId,
    required String userId,
    required int intervalMs,
    required double minDistanceMeters,
  }) async {
    if (!_isAndroid) {
      return const StartTrackingResult(
        ok: false,
        error: 'UNSUPPORTED',
        message: 'Layanan lokasi latar belakang hanya tersedia di Android.',
      );
    }
    try {
      final raw = await _method.invokeMethod<Map<Object?, Object?>>(
        'startTracking',
        {
          'supabaseUrl': supabaseUrl,
          'apiKey': apiKey,
          'accessToken': accessToken,
          'coupleId': coupleId,
          'userId': userId,
          'intervalMs': intervalMs,
          'minDistanceMeters': minDistanceMeters,
        },
      );
      if (raw == null) {
        return const StartTrackingResult(
          ok: false,
          error: 'START_FAILED',
          message: 'Tidak ada respons dari layanan lokasi.',
        );
      }
      return StartTrackingResult(
        ok: raw['ok'] == true,
        error: raw['error'] as String?,
        message: raw['message'] as String?,
      );
    } on MissingPluginException {
      return const StartTrackingResult(
        ok: false,
        error: 'UNSUPPORTED',
        message: 'Layanan lokasi belum tersedia di platform ini.',
      );
    } on PlatformException catch (e) {
      return StartTrackingResult(
        ok: false,
        error: e.code,
        message: e.message ?? 'Gagal memulai layanan lokasi.',
      );
    }
  }

  @override
  Future<void> updateAuthToken(String? accessToken) async {
    if (!_isAndroid) return;
    try {
      await _method.invokeMethod<void>('updateAuthToken', {
        'accessToken': accessToken,
      });
    } on MissingPluginException {
      // No-op in tests / unsupported hosts.
    } on PlatformException {
      // Ignore bridge errors during token sync.
    }
  }

  @override
  Future<void> stopTracking({bool deleteRemote = true}) async {
    if (!_isAndroid) return;
    try {
      await _method.invokeMethod<void>('stopTracking', {
        'deleteRemote': deleteRemote,
      });
    } on MissingPluginException {
      // No-op in tests / unsupported hosts.
    } on PlatformException {
      // Best-effort stop.
    }
  }

  @override
  Future<bool> openInMaps({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    if (!_isAndroid) return false;
    try {
      return await _method.invokeMethod<bool>('openInMaps', {
            'latitude': latitude,
            'longitude': longitude,
            'label': label,
          }) ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
