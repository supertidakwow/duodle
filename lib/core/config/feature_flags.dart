import 'package:flutter_riverpod/flutter_riverpod.dart';

/// NAV-07: feature flags guard UI, routes and (in production) server
/// endpoints. Disabled features must not expose CTAs ("Tidak ada CTA yang
/// mengarah ke fitur belum aktif"). Defaults follow PRD v0.3: F12/F13/F18
/// and data export are stretch/P2 and ship OFF.
class FeatureFlags {
  const FeatureFlags({
    this.places = false,
    this.homeWidget = false,
    this.sharedCanvas = false,
    this.dataExport = false,
    this.emailVerification = false,
  });

  /// F18 — Tempat bersama (P2, flag off).
  final bool places;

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
