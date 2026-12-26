import 'dart:async';

import 'package:duodle/core/data/models.dart';
import 'package:duodle/core/location/live_location_controller.dart';
import 'package:duodle/core/location/location_bridge.dart';
import 'package:duodle/core/session/session_controller.dart';
import 'package:duodle/features/home/place_card.dart';
import 'package:duodle/features/location/live_location_screen.dart';
import 'package:duodle/shared/widgets/paper_toggle.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/mock_backend.dart';

class _FakeBridge implements LiveLocationBridge {
  final _events = StreamController<LocationServiceEvent>.broadcast();

  bool running = false;
  bool hasForeground = true;
  bool hasBackground = true;
  bool hasNotification = true;
  bool gpsEnabled = true;

  int startCalls = 0;
  int stopCalls = 0;
  int openMapsCalls = 0;
  String? lastOpenedLabel;
  double? lastOpenedLat;
  double? lastOpenedLng;

  @override
  Stream<LocationServiceEvent> get events => _events.stream;

  void emit(LocationServiceEvent event) => _events.add(event);

  @override
  Future<LocationPermissionStatus> getStatus() async =>
      LocationPermissionStatus(
        supported: true,
        running: running,
        hasForegroundPermission: hasForeground,
        hasBackgroundPermission: hasBackground,
        hasNotificationPermission: hasNotification,
        locationServicesEnabled: gpsEnabled,
      );

  @override
  Future<LocationPermissionStatus> requestPermissions({
    bool requestBackground = false,
  }) => getStatus();

  @override
  Future<void> openAppSettings() async {}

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
    startCalls++;
    running = true;
    return const StartTrackingResult(ok: true);
  }

  @override
  Future<void> updateAuthToken(String? accessToken) async {}

  @override
  Future<void> stopTracking({bool deleteRemote = true}) async {
    stopCalls++;
    running = false;
  }

  @override
  Future<bool> openInMaps({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    openMapsCalls++;
    lastOpenedLat = latitude;
    lastOpenedLng = longitude;
    lastOpenedLabel = label;
    return true;
  }

  Future<void> dispose() => _events.close();
}

class _FixedSession extends SessionController {
  _FixedSession(super.backend, super.refresh, SessionState initial) {
    state = initial;
  }
}

void main() {
  group('LiveLocation model', () {
    test('fromMap and toUpsertMap round-trip fields accurately', () {
      final now = DateTime.utc(2026, 12, 26, 4, 0, 0);
      final loc = LiveLocation(
        coupleId: 'couple-1',
        userId: 'user-1',
        latitude: -6.175392,
        longitude: 106.827153,
        accuracyMeters: 12.5,
        heading: 180.0,
        speedMps: 1.8,
        isSharing: true,
        updatedAt: now,
      );
      final restored = LiveLocation.fromMap(loc.toUpsertMap());
      expect(restored.coupleId, 'couple-1');
      expect(restored.userId, 'user-1');
      expect(restored.latitude, closeTo(-6.175392, 1e-6));
      expect(restored.longitude, closeTo(106.827153, 1e-6));
      expect(restored.accuracyMeters, closeTo(12.5, 1e-6));
      expect(restored.heading, closeTo(180.0, 1e-6));
      expect(restored.speedMps, closeTo(1.8, 1e-6));
      expect(restored.isSharing, isTrue);
    });

    test('computes Haversine distance, bearing, compass label, and formatting', () {
      final now = DateTime.utc(2026, 12, 26, 4, 0, 0);
      final monas = LiveLocation(
        coupleId: 'c1',
        userId: 'u1',
        latitude: -6.175392,
        longitude: 106.827153,
        updatedAt: now,
      );
      final bundaranHi = LiveLocation(
        coupleId: 'c1',
        userId: 'u2',
        latitude: -6.195000,
        longitude: 106.823000,
        updatedAt: now,
      );
      final dist = monas.distanceMetersTo(bundaranHi);
      expect(dist, inInclusiveRange(2100, 2350));
      expect(monas.compassLabelTo(bundaranHi), 'Selatan');
      expect(LiveLocation.formatDistanceMeters(42.4), '42 m');
      expect(LiveLocation.formatDistanceMeters(1460), '1,5 km');
    });
  });

  group('LiveLocationController', () {
    test('defaults off, streams partner updates, stops cleanly on toggle/logout/unpair', () async {
      final backend = MockBackend();
      final bridge = _FakeBridge();
      addTearDown(bridge.dispose);

      final user = await backend.register(
        email: 'loc-a@duodle.test',
        password: 'sample-only',
        displayName: 'Ayu',
      );
      final partner = await backend.register(
        email: 'loc-b@duodle.test',
        password: 'sample-only',
        displayName: 'Raka',
      );
      final invite = await backend.createInvite(user);
      await backend.acceptInvite(
        acceptor: partner,
        code: invite.code,
      );
      final couple = backend.coupleOf(user.id)!;

      final controller = LiveLocationController(
        backend: backend,
        bridge: bridge,
        userId: user.id,
        coupleId: couple.id,
      );
      addTearDown(controller.dispose);

      expect(controller.state.isSharing, isFalse);

      await controller.startSharing();
      expect(controller.state.isSharing, isTrue);
      expect(bridge.startCalls, 1);

      bridge.emit(
        LocationFixEvent(
          LocationFixPayload(
            latitude: -6.175392,
            longitude: 106.827153,
            accuracyMeters: 8.0,
            updatedAt: DateTime.now(),
          ),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.ownLocation, isNotNull);
      expect((await backend.fetchLiveLocations(couple.id)).length, 1);

      await backend.upsertLiveLocation(
        LiveLocation(
          coupleId: couple.id,
          userId: partner.id,
          latitude: -6.195000,
          longitude: 106.823000,
          accuracyMeters: 15.0,
          updatedAt: DateTime.now(),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.partnerLocation?.userId, partner.id);
      expect(controller.state.distanceMeters, isNotNull);

      // Native notification stop button event.
      bridge.emit(
        const LocationStateEvent(running: false, reason: 'stopped'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.isSharing, isFalse);
      expect(controller.state.ownLocation, isNull);
      expect(
        (await backend.fetchLiveLocations(couple.id))
            .where((l) => l.userId == user.id),
        isEmpty,
      );

      // Restart and simulate auth revocation from native service.
      await controller.startSharing();
      bridge.emit(
        const LocationStateEvent(running: false, reason: 'auth_revoked'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.isSharing, isFalse);
      expect(controller.state.error, contains('Sesi berakhir'));

      // Logout hook stops sharing and clears row.
      await controller.startSharing();
      final session = SessionController(
        backend,
        SessionRefresh(),
        onBeforeSessionEnd: () => controller.stopSharing(silent: true),
      );
      await session.logout();
      expect(controller.state.isSharing, isFalse);
      expect(bridge.stopCalls, greaterThanOrEqualTo(1));

      // Unpair purges live locations.
      await controller.startSharing();
      final session2 = SessionController(
        backend,
        SessionRefresh(),
        onBeforeSessionEnd: () => controller.stopSharing(silent: true),
      );
      session2.state = SessionState(
        user: user,
        couple: couple,
        phase: SessionPhase.authenticated,
      );
      await session2.unpair();
      expect(controller.state.isSharing, isFalse);
      expect(await backend.fetchLiveLocations(couple.id), isEmpty);

      session.dispose();
      session2.dispose();
    });
  });

  group('LiveLocationScreen & PlaceCard widgets', () {
    testWidgets('toggles sharing, shows partner distance, and opens Maps', (
      tester,
    ) async {
      final backend = MockBackend();
      final bridge = _FakeBridge();
      addTearDown(bridge.dispose);

      late UserProfile user;
      late UserProfile partner;
      late Couple couple;
      await tester.runAsync(() async {
        user = await backend.register(
          email: 'ui-loc-a@duodle.test',
          password: 'sample-only',
          displayName: 'Kamu',
        );
        partner = await backend.register(
          email: 'ui-loc-b@duodle.test',
          password: 'sample-only',
          displayName: 'Raka',
        );
        final invite = await backend.createInvite(user);
        await backend.acceptInvite(
          acceptor: partner,
          code: invite.code,
        );
        couple = backend.coupleOf(user.id)!;
        await backend.upsertLiveLocation(
          LiveLocation(
            coupleId: couple.id,
            userId: partner.id,
            latitude: -6.195000,
            longitude: 106.823000,
            accuracyMeters: 10.0,
            updatedAt: DateTime.now(),
          ),
        );
      });

      final sessionState = SessionState(
        user: user,
        couple: couple,
        phase: SessionPhase.authenticated,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(backend),
            locationBridgeProvider.overrideWithValue(bridge),
            sessionProvider.overrideWith(
              (ref) => _FixedSession(backend, SessionRefresh(), sessionState),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('id'),
            supportedLocales: [Locale('id')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: LiveLocationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Berbagi nonaktif'), findsOneWidget);
      await tester.tap(find.byType(PaperToggle));
      await tester.pumpAndSettle();
      expect(bridge.startCalls, 1);
      expect(find.text('Aktif di latar belakang'), findsOneWidget);

      bridge.emit(
        LocationFixEvent(
          LocationFixPayload(
            latitude: -6.175392,
            longitude: 106.827153,
            accuracyMeters: 8.0,
            updatedAt: DateTime.now(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('2,2 km'), findsWidgets);

      final mapsButton = find.text('Buka di Maps');
      await tester.scrollUntilVisible(
        mapsButton,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(mapsButton);
      await tester.pumpAndSettle();
      expect(bridge.openMapsCalls, 1);
      expect(bridge.lastOpenedLabel, 'Raka');
      expect(bridge.lastOpenedLat, closeTo(-6.195, 1e-4));

      // Verify PlaceCard renders live partner distance too.
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(backend),
            locationBridgeProvider.overrideWithValue(bridge),
            sessionProvider.overrideWith(
              (ref) => _FixedSession(backend, SessionRefresh(), sessionState),
            ),
          ],
          child: const MaterialApp(
            locale: Locale('id'),
            supportedLocales: [Locale('id')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(body: PlaceCard()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Raka'), findsOneWidget);
      expect(find.text('Buka di Maps'), findsOneWidget);
    });
  });
}
