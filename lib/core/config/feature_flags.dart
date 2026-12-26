import 'package:flutter_riverpod/flutter_riverpod.dart';

/// NAV-07: feature flags guard UI, routes and (in production) server
/// NAV-07: feature flags guard UI, routes and (in production) server endpoints.
class FeatureFlags {
  const FeatureFlags({
    this.places = true,
    this.liveLocation = true,
    this.homeWidget = false,
    this.sharedCanvas = false,
    this.dataExport = false,
    this.emailVerification = false,
  });

  /// F18 — Tempat bersama / Lokasi langsung (alias flag).
  final bool places;

  /// F18 — Lokasi langsung real-time opt-in (default off per user).
  final bool liveLocation;

  /// F13 — Android home screen widget (stretch).
  final bool homeWidget;

  /// F12 — Realtime shared canvas (stretch).
  final bool sharedCanvas;

  /// SC-42 — Unduh data (P2, held until the policy is settled).
  final bool dataExport;

  /// FR-01 — email verification step (SC-03V) when enabled server-side.
  final bool emailVerification;
}

final featureFlagsProvider = Provider<FeatureFlags>(
  (ref) => const FeatureFlags(),
);
