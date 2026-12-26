import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/feature_flags.dart';
import '../config/supabase_env.dart';
import '../data/backend.dart';
import '../data/models.dart';
import '../session/session_controller.dart';
import 'location_bridge.dart';

class LiveLocationState {
  const LiveLocationState({
    this.isSharing = false,
    this.isBusy = false,
    this.permission = const LocationPermissionStatus(),
    this.interval = LocationUpdateInterval.balanced,
    this.ownLocation,
    this.partnerLocation,
    this.error,
  });

  final bool isSharing;
  final bool isBusy;
  final LocationPermissionStatus permission;
  final LocationUpdateInterval interval;
  final LiveLocation? ownLocation;
  final LiveLocation? partnerLocation;
  final String? error;

  double? get distanceMeters {
    final own = ownLocation;
    final partner = partnerLocation;
    if (own == null || partner == null) return null;
    return own.distanceMetersTo(partner);
  }

  String? get compassToPartner {
    final own = ownLocation;
    final partner = partnerLocation;
    if (own == null || partner == null) return null;
    return own.compassLabelTo(partner);
  }

  bool get needsBackgroundPermission =>
      permission.supported &&
      permission.hasForegroundPermission &&
      !permission.hasBackgroundPermission;

  LiveLocationState copyWith({
    bool? isSharing,
    bool? isBusy,
    LocationPermissionStatus? permission,
    LocationUpdateInterval? interval,
    LiveLocation? ownLocation,
    LiveLocation? partnerLocation,
    String? error,
    bool clearOwn = false,
    bool clearPartner = false,
    bool clearError = false,
  }) => LiveLocationState(
    isSharing: isSharing ?? this.isSharing,
    isBusy: isBusy ?? this.isBusy,
    permission: permission ?? this.permission,
    interval: interval ?? this.interval,
    ownLocation: clearOwn ? null : (ownLocation ?? this.ownLocation),
    partnerLocation: clearPartner
        ? null
        : (partnerLocation ?? this.partnerLocation),
    error: clearError ? null : (error ?? this.error),
  );
}

class LiveLocationController extends StateNotifier<LiveLocationState> {
  LiveLocationController({
    required this._backend,
    required this._bridge,
    this._userId,
    this._coupleId,
  }) : super(const LiveLocationState()) {
    _bridgeSub = _bridge.events.listen(_handleBridgeEvent);
    _attachLifecycle();
    _attachAuthListener();
    if (_userId != null && _coupleId != null) {
      _subscribeRoom(_coupleId!);
      unawaited(refresh());
    }
  }

  final DuodleBackend _backend;
  final LiveLocationBridge _bridge;
  String? _userId;
  String? _coupleId;

  StreamSubscription<LocationServiceEvent>? _bridgeSub;
  StreamSubscription<List<LiveLocation>>? _roomSub;
  StreamSubscription<AuthState>? _authSub;
  AppLifecycleListener? _lifecycle;

  void _attachLifecycle() {
    try {
      _lifecycle = AppLifecycleListener(onResume: () => unawaited(refresh()));
    } catch (_) {
      // Pure Dart unit tests may instantiate controllers without WidgetsBinding.
    }
  }

  void _attachAuthListener() {
    if (!SupabaseEnv.configured) return;
    try {
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
        if (data.event == AuthChangeEvent.signedOut) {
          unawaited(stopSharing(silent: true));
          return;
        }
        final token = data.session?.accessToken;
        if (token != null && token.isNotEmpty) {
          unawaited(_bridge.updateAuthToken(token));
        }
      });
    } catch (_) {
      // Tests may run without Supabase.initialize().
    }
  }

  void updateSession({required String? userId, required String? coupleId}) {
    if (_userId == userId && _coupleId == coupleId) return;
    final previousCouple = _coupleId;
    final previousUser = _userId;
    final wasSharing = state.isSharing;
    _userId = userId;
    _coupleId = coupleId;

    _roomSub?.cancel();
    _roomSub = null;
    if (wasSharing || previousCouple != null) {
      unawaited(_bridge.stopTracking(deleteRemote: true));
      if (wasSharing && previousCouple != null && previousUser != null) {
        unawaited(
          _backend
              .clearLiveLocation(coupleId: previousCouple, userId: previousUser)
              .catchError((Object _) {}),
        );
      }
    }

    state = LiveLocationState(interval: state.interval);
    if (_userId != null && _coupleId != null) {
      _subscribeRoom(_coupleId!);
      unawaited(refresh());
    }
  }

  void _subscribeRoom(String coupleId) {
    _roomSub?.cancel();
    _roomSub = _backend.watchLiveLocations(coupleId).listen(
      _applyRoomRows,
      onError: (Object _) {
        if (!mounted) return;
        state = state.copyWith(
          error: 'Belum bisa memuat lokasi pasangan saat ini.',
        );
      },
    );
  }

  void _applyRoomRows(List<LiveLocation> rows) {
    if (!mounted) return;
    final uid = _userId;
    final coupleId = _coupleId;
    if (uid == null || coupleId == null) return;
    LiveLocation? own;
    LiveLocation? partner;
    for (final row in rows) {
      if (row.coupleId != coupleId || !row.isSharing) continue;
      if (row.userId == uid) {
        own = row;
      } else {
        partner = row;
      }
    }
    state = state.copyWith(
      ownLocation: own ?? state.ownLocation,
      clearOwn: own == null && !state.isSharing,
      partnerLocation: partner,
      clearPartner: partner == null,
    );
  }

  void _handleBridgeEvent(LocationServiceEvent event) {
    if (!mounted) return;
    switch (event) {
      case LocationFixEvent(:final fix):
        final uid = _userId;
        final coupleId = _coupleId;
        if (uid == null || coupleId == null) return;
        final location = LiveLocation(
          coupleId: coupleId,
          userId: uid,
          latitude: fix.latitude,
          longitude: fix.longitude,
          accuracyMeters: fix.accuracyMeters,
          heading: fix.heading,
          speedMps: fix.speedMps,
          isSharing: true,
          updatedAt: fix.updatedAt,
        );
        state = state.copyWith(
          isSharing: true,
          ownLocation: location,
          clearError: true,
        );
        // Native Android service uploads directly to Supabase when configured;
        // mirror via the backend seam in non-Supabase/mock runs.
        if (!SupabaseEnv.configured) {
          unawaited(
            _backend.upsertLiveLocation(location).catchError((Object _) {}),
          );
        }
      case LocationStateEvent(:final running, :final reason):
        if (!running) {
          final uid = _userId;
          final coupleId = _coupleId;
          state = state.copyWith(
            isSharing: false,
            clearOwn: true,
            error: reason == 'auth_revoked'
                ? 'Sesi berakhir. Berbagi lokasi dihentikan.'
                : state.error,
          );
          if (reason == 'stopped' && uid != null && coupleId != null) {
            unawaited(
              _backend
                  .clearLiveLocation(coupleId: coupleId, userId: uid)
                  .catchError((Object _) {}),
            );
          }
        } else {
          state = state.copyWith(isSharing: true, clearError: true);
        }
      case LocationErrorEvent(:final message):
        state = state.copyWith(error: message);
    }
  }

  Future<void> refresh() async {
    final status = await _bridge.getStatus();
    if (!mounted) return;
    LiveLocation? own = state.ownLocation;
    final uid = _userId;
    final coupleId = _coupleId;
    if (status.running &&
        status.lastLocation != null &&
        uid != null &&
        coupleId != null) {
      final fix = status.lastLocation!;
      own = LiveLocation(
        coupleId: coupleId,
        userId: uid,
        latitude: fix.latitude,
        longitude: fix.longitude,
        accuracyMeters: fix.accuracyMeters,
        heading: fix.heading,
        speedMps: fix.speedMps,
        isSharing: true,
        updatedAt: fix.updatedAt,
      );
    }
    state = state.copyWith(
      permission: status,
      isSharing: status.running,
      ownLocation: own,
      clearOwn: !status.running && own == null,
    );
    if (coupleId != null) {
      try {
        _applyRoomRows(await _backend.fetchLiveLocations(coupleId));
      } catch (_) {
        // Keep last visible state when offline or temporarily unreachable.
      }
    }
  }

  Future<void> startSharing({bool requestBackground = true}) async {
    final uid = _userId;
    final coupleId = _coupleId;
    if (uid == null || coupleId == null) {
      state = state.copyWith(
        error: 'Selesaikan pairing untuk mulai berbagi lokasi.',
      );
      return;
    }
    state = state.copyWith(isBusy: true, clearError: true);
    try {
      var status = await _bridge.requestPermissions(
        requestBackground: false,
      );
      if (!mounted) return;
      if (!status.hasForegroundPermission) {
        state = state.copyWith(
          isBusy: false,
          permission: status,
          error: 'Izin lokasi diperlukan untuk membagikan posisimu.',
        );
        return;
      }
      if (!status.locationServicesEnabled) {
        state = state.copyWith(
          isBusy: false,
          permission: status,
          error: 'Aktifkan GPS atau layanan lokasi perangkat terlebih dahulu.',
        );
        return;
      }
      if (requestBackground && !status.hasBackgroundPermission) {
        status = await _bridge.requestPermissions(requestBackground: true);
        if (!mounted) return;
      }

      final accessToken = _readAccessToken();
      final result = await _bridge.startTracking(
        supabaseUrl: SupabaseEnv.url,
        apiKey: SupabaseEnv.key,
        accessToken: accessToken,
        coupleId: coupleId,
        userId: uid,
        intervalMs: state.interval.intervalMs,
        minDistanceMeters: state.interval.minDistanceMeters,
      );
      if (!mounted) return;
      if (!result.ok) {
        state = state.copyWith(
          isBusy: false,
          permission: status,
          error: result.message ?? 'Gagal memulai berbagi lokasi.',
        );
        return;
      }
      state = state.copyWith(
        isBusy: false,
        isSharing: true,
        permission: LocationPermissionStatus(
          supported: status.supported,
          running: true,
          hasForegroundPermission: status.hasForegroundPermission,
          hasBackgroundPermission: status.hasBackgroundPermission,
          hasNotificationPermission: status.hasNotificationPermission,
          locationServicesEnabled: status.locationServicesEnabled,
          lastLocation: status.lastLocation,
        ),
        clearError: true,
      );
    } finally {
      if (mounted && state.isBusy) {
        state = state.copyWith(isBusy: false);
      }
    }
  }

  Future<void> requestBackgroundPermission() async {
    final status = await _bridge.requestPermissions(requestBackground: true);
    if (!mounted) return;
    state = state.copyWith(permission: status);
  }

  Future<void> openAppSettings() => _bridge.openAppSettings();

  Future<void> stopSharing({bool silent = false}) async {
    final uid = _userId;
    final coupleId = _coupleId;
    if (!silent) {
      state = state.copyWith(isBusy: true, clearError: true);
    }
    try {
      await _bridge.stopTracking(deleteRemote: true);
      if (uid != null && coupleId != null) {
        try {
          await _backend.clearLiveLocation(coupleId: coupleId, userId: uid);
        } catch (_) {
          // Best-effort remote deletion; native service also sends DELETE.
        }
      }
    } finally {
      if (mounted) {
        state = state.copyWith(
          isSharing: false,
          isBusy: false,
          clearOwn: true,
          clearError: silent ? false : true,
        );
      }
    }
  }

  Future<void> setInterval(LocationUpdateInterval interval) async {
    if (state.interval == interval) return;
    state = state.copyWith(interval: interval, clearError: true);
    if (state.isSharing && _userId != null && _coupleId != null) {
      final result = await _bridge.startTracking(
        supabaseUrl: SupabaseEnv.url,
        apiKey: SupabaseEnv.key,
        accessToken: _readAccessToken(),
        coupleId: _coupleId!,
        userId: _userId!,
        intervalMs: interval.intervalMs,
        minDistanceMeters: interval.minDistanceMeters,
      );
      if (!mounted) return;
      if (!result.ok) {
        state = state.copyWith(
          error: result.message ?? 'Gagal memperbarui interval lokasi.',
        );
      }
    }
  }

  Future<bool> openPartnerInMaps(String label) async {
    final partner = state.partnerLocation;
    if (partner == null) return false;
    return _bridge.openInMaps(
      latitude: partner.latitude,
      longitude: partner.longitude,
      label: label,
    );
  }

  Future<bool> openOwnInMaps() async {
    final own = state.ownLocation;
    if (own == null) return false;
    return _bridge.openInMaps(
      latitude: own.latitude,
      longitude: own.longitude,
      label: 'Lokasimu',
    );
  }

  String _readAccessToken() {
    if (!SupabaseEnv.configured) return '';
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  void dispose() {
    _bridgeSub?.cancel();
    _roomSub?.cancel();
    _authSub?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }
}

final locationBridgeProvider = Provider<LiveLocationBridge>(
  (ref) => MethodChannelLiveLocationBridge(),
);

final StateNotifierProvider<LiveLocationController, LiveLocationState>
liveLocationProvider =
    StateNotifierProvider<LiveLocationController, LiveLocationState>((ref) {
      final session = ref.read(sessionProvider);
      final controller = LiveLocationController(
        backend: ref.read(backendProvider),
        bridge: ref.read(locationBridgeProvider),
        userId: session.user?.id,
        coupleId: session.isPaired ? session.couple?.id : null,
      );
      ref.listen(
        sessionProvider.select(
          (s) => (s.user?.id, s.isPaired ? s.couple?.id : null),
        ),
        (_, next) =>
            controller.updateSession(userId: next.$1, coupleId: next.$2),
      );
      return controller;
    });

final liveLocationEnabledProvider = Provider<bool>(
  (ref) => ref.watch(featureFlagsProvider).liveLocation,
);
