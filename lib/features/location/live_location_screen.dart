import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/location/live_location_controller.dart';
import '../../core/network/connection.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';
import '../../shared/nav.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/notice_strip.dart';
import '../../shared/widgets/paper_card.dart';
import '../../shared/widgets/paper_toggle.dart';
import '../../shared/widgets/stationery.dart';

/// SC-38 / F18: opt-in real-time location sharing with a scrapbook radar card,
/// background Foreground Service controls, interval picker, and partner status.
class LiveLocationScreen extends ConsumerWidget {
  const LiveLocationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final user = session.user;
    final couple = session.couple;

    if (user == null || couple == null || !session.isPaired) {
      return Scaffold(
        backgroundColor: DuodleTheme.background,
        appBar: AppBar(
          backgroundColor: DuodleTheme.background,
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: () => popOrGo(context, '/home'),
            icon: Icon(Icons.arrow_back, color: DuodleTheme.ink),
          ),
          title: const Text('Lokasi langsung'),
        ),
        body: const EmptyState(
          icon: Icons.location_off_outlined,
          title: 'Ruang belum aktif',
          message: 'Selesaikan pairing untuk berbagi lokasi langsung.',
        ),
      );
    }

    final locState = ref.watch(liveLocationProvider);
    final controller = ref.read(liveLocationProvider.notifier);
    final offline = ref.watch(connectionProvider).unavailable;
    final partnerName = couple.partnerName ?? 'Pasanganmu';
    final distanceMeters = locState.distanceMeters;
    final compass = locState.compassToPartner;

    return Scaffold(
      backgroundColor: DuodleTheme.background,
      appBar: AppBar(
        backgroundColor: DuodleTheme.background,
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => popOrGo(context, '/home'),
          icon: Icon(Icons.arrow_back, color: DuodleTheme.ink),
        ),
        title: const Text('Lokasi langsung'),
        actions: [
          IconButton(
            tooltip: 'Segarkan lokasi',
            onPressed: () => controller.refresh(),
            icon: Icon(Icons.refresh_rounded, color: DuodleTheme.ink),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DuodleTheme.pageMargin,
            DuodleTheme.s,
            DuodleTheme.pageMargin,
            DuodleTheme.xxxl,
          ),
          children: [
            if (locState.error != null) ...[
              _ErrorBanner(
                message: locState.error!,
                showSettings:
                    locState.permission.supported &&
                    !locState.permission.hasForegroundPermission,
                onOpenSettings: controller.openAppSettings,
                onRetry: () => controller.refresh(),
              ),
              const SizedBox(height: DuodleTheme.l),
            ],

            // ── Scrapbook Relative Radar ────────────────────────────────────
            PaperCard(
              variant: PaperCardVariant.plain,
              padding: const EdgeInsets.all(DuodleTheme.l),
              child: Column(
                children: [
                  SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _ScrapbookRadarPainter(
                        ownLocation: locState.ownLocation,
                        partnerLocation: locState.partnerLocation,
                        distanceMeters: distanceMeters,
                      ),
                    ),
                  ),
                  const SizedBox(height: DuodleTheme.m),
                  Wrap(
                    spacing: DuodleTheme.s,
                    runSpacing: DuodleTheme.s,
                    alignment: WrapAlignment.center,
                    children: [
                      _LegendDot(
                        color: DuodleTheme.olive,
                        label: 'Kamu',
                      ),
                      _LegendDot(
                        color: DuodleTheme.primary,
                        label: partnerName,
                      ),
                    ],
                  ),
                  if (distanceMeters != null && compass != null) ...[
                    const SizedBox(height: DuodleTheme.m),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DuodleTheme.m,
                        vertical: DuodleTheme.s,
                      ),
                      decoration: BoxDecoration(
                        color: DuodleTheme.vanilla,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: DuodleTheme.line),
                      ),
                      child: Text(
                        '${LiveLocation.formatDistanceMeters(distanceMeters)} · $compass',
                        style: DuodleTheme.listTitle,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: DuodleTheme.xl),
            const StationeryLabel('Bagikan lokasimu'),
            const SizedBox(height: DuodleTheme.s),

            PaperCard(
              variant: PaperCardVariant.plain,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: locState.isSharing
                              ? DuodleTheme.sage
                              : DuodleTheme.vanilla,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          locState.isSharing
                              ? Icons.my_location_rounded
                              : Icons.location_searching_rounded,
                          size: 20,
                          color: locState.isSharing
                              ? DuodleTheme.forestDark
                              : DuodleTheme.muted,
                        ),
                      ),
                      const SizedBox(width: DuodleTheme.m),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              locState.isSharing
                                  ? 'Aktif di latar belakang'
                                  : 'Berbagi nonaktif',
                              style: DuodleTheme.title,
                            ),
                            Text(
                              'Opt-in. Notifikasi Android tampil selama aktif '
                              'dan koordinat lama tidak disimpan.',
                              style: DuodleTheme.listSubtitle,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: DuodleTheme.s),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: DuodleTheme.minTouchTarget,
                          minHeight: DuodleTheme.minTouchTarget,
                        ),
                        child: Center(
                          child: IgnorePointer(
                            ignoring: locState.isBusy,
                            child: Opacity(
                              opacity: locState.isBusy ? 0.5 : 1,
                              child: PaperToggle(
                                value: locState.isSharing,
                                onChanged: (enabled) {
                                  if (enabled) {
                                    controller.startSharing();
                                  } else {
                                    controller.stopSharing();
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (locState.isSharing) ...[
                    const SizedBox(height: DuodleTheme.m),
                    OutlinedButton.icon(
                      onPressed: locState.isBusy
                          ? null
                          : () => controller.stopSharing(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DuodleTheme.error,
                        side: BorderSide(color: DuodleTheme.error),
                      ),
                      icon: const Icon(Icons.stop_circle_outlined, size: 18),
                      label: const Text('Hentikan berbagi'),
                    ),
                  ],
                  if (locState.needsBackgroundPermission) ...[
                    const SizedBox(height: DuodleTheme.m),
                    Container(
                      padding: const EdgeInsets.all(DuodleTheme.m),
                      decoration: BoxDecoration(
                        color: DuodleTheme.butterCard,
                        borderRadius: BorderRadius.circular(
                          DuodleTheme.inputRadius,
                        ),
                        border: Border.all(color: DuodleTheme.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Izin lokasi latar belakang belum aktif',
                            style: DuodleTheme.listTitle,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Izinkan "Sepanjang waktu" agar pembaruan tetap '
                            'berjalan saat layar terkunci atau app diminimalkan.',
                            style: DuodleTheme.listSubtitle,
                          ),
                          const SizedBox(height: DuodleTheme.s),
                          Wrap(
                            spacing: DuodleTheme.s,
                            runSpacing: DuodleTheme.s,
                            children: [
                              FilledButton(
                                onPressed: controller.requestBackgroundPermission,
                                style: FilledButton.styleFrom(
                                  backgroundColor: DuodleTheme.primary,
                                  foregroundColor: DuodleTheme.onPrimary,
                                ),
                                child: const Text('Izinkan sepanjang waktu'),
                              ),
                              OutlinedButton(
                                onPressed: controller.openAppSettings,
                                child: const Text('Pengaturan Android'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: DuodleTheme.l),
                  Text('Interval pembaruan', style: DuodleTheme.listTitle),
                  const SizedBox(height: DuodleTheme.s),
                  Wrap(
                    spacing: DuodleTheme.s,
                    runSpacing: DuodleTheme.s,
                    children: [
                      for (final option in LocationUpdateInterval.values)
                        ChoiceChip(
                          label: Text(option.label),
                          selected: locState.interval == option,
                          onSelected: (_) => controller.setInterval(option),
                        ),
                    ],
                  ),
                  if (locState.ownLocation != null) ...[
                    const SizedBox(height: DuodleTheme.l),
                    Divider(color: DuodleTheme.line),
                    const SizedBox(height: DuodleTheme.s),
                    _CoordinateDetails(
                      location: locState.ownLocation!,
                      offline: offline,
                    ),
                    const SizedBox(height: DuodleTheme.s),
                    OutlinedButton.icon(
                      onPressed: () => controller.openOwnInMaps(),
                      icon: const Icon(Icons.map_outlined, size: 16),
                      label: const Text('Lihat di Maps'),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: DuodleTheme.xl),
            StationeryLabel('Lokasi $partnerName'),
            const SizedBox(height: DuodleTheme.s),

            PaperCard(
              variant: PaperCardVariant.plain,
              child: locState.partnerLocation == null
                  ? Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: DuodleTheme.vanilla,
                          child: Icon(
                            Icons.location_off_outlined,
                            color: DuodleTheme.muted,
                          ),
                        ),
                        const SizedBox(width: DuodleTheme.m),
                        Expanded(
                          child: Text(
                            '$partnerName belum membagikan lokasinya.',
                            style: DuodleTheme.body.copyWith(
                              color: DuodleTheme.muted,
                            ),
                          ),
                        ),
                      ],
                    )
                  : _PartnerLocationContent(
                      partnerName: partnerName,
                      location: locState.partnerLocation!,
                      distanceMeters: distanceMeters,
                      offline: offline,
                      onOpenMaps: () =>
                          controller.openPartnerInMaps(partnerName),
                      onCopy: () async {
                        final p = locState.partnerLocation!;
                        await Clipboard.setData(
                          ClipboardData(
                            text:
                                '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}',
                          ),
                        );
                        if (context.mounted) {
                          NoticeStrip.show(context, 'Koordinat disalin.');
                        }
                      },
                    ),
            ),
            const SizedBox(height: DuodleTheme.l),
            Text(
              'Hanya koordinat terbaru yang disimpan di server (tanpa riwayat '
              'perjalanan). Data langsung dihapus saat berbagi dihentikan, '
              'logout, atau ruang diakhiri.',
              style: DuodleTheme.caption,
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerLocationContent extends StatelessWidget {
  const _PartnerLocationContent({
    required this.partnerName,
    required this.location,
    required this.distanceMeters,
    required this.offline,
    required this.onOpenMaps,
    required this.onCopy,
  });

  final String partnerName;
  final LiveLocation location;
  final double? distanceMeters;
  final bool offline;
  final VoidCallback onOpenMaps;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final isStale = DateTime.now().difference(location.updatedAt).inMinutes >= 5;
    final badgeLabel = offline
        ? 'Offline'
        : isStale
        ? 'Lama'
        : 'Langsung';
    final badgeColor = offline || isStale
        ? DuodleTheme.butterCard
        : DuodleTheme.sage;
    final badgeTextColor = offline || isStale
        ? DuodleTheme.warning
        : DuodleTheme.forestDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: DuodleTheme.peach,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.place_outlined,
                size: 20,
                color: DuodleTheme.primary,
              ),
            ),
            const SizedBox(width: DuodleTheme.m),
            Expanded(
              child: Text(
                partnerName,
                style: DuodleTheme.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: DuodleTheme.s),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: DuodleTheme.s,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(DuodleTheme.chipRadius),
              ),
              child: Text(
                badgeLabel,
                style: DuodleTheme.listTitle.copyWith(
                  color: badgeTextColor,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: DuodleTheme.m),
        _CoordinateDetails(
          location: location,
          offline: offline,
          distanceMeters: distanceMeters,
        ),
        const SizedBox(height: DuodleTheme.m),
        Wrap(
          spacing: DuodleTheme.s,
          runSpacing: DuodleTheme.s,
          children: [
            FilledButton.icon(
              onPressed: onOpenMaps,
              style: FilledButton.styleFrom(
                backgroundColor: DuodleTheme.primary,
                foregroundColor: DuodleTheme.onPrimary,
              ),
              icon: const Icon(Icons.map_outlined, size: 16),
              label: const Text('Buka di Maps'),
            ),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Salin koordinat'),
            ),
          ],
        ),
      ],
    );
  }
}

class _CoordinateDetails extends StatelessWidget {
  const _CoordinateDetails({
    required this.location,
    required this.offline,
    this.distanceMeters,
  });

  final LiveLocation location;
  final bool offline;
  final double? distanceMeters;

  @override
  Widget build(BuildContext context) {
    final coord =
        '${location.latitude.toStringAsFixed(5)}, ${location.longitude.toStringAsFixed(5)}';
    final parts = <String>[
      '${offline ? 'Disimpan' : 'Diperbarui'} ${timeLabel(location.updatedAt)}',
      if (location.accuracyMeters != null)
        '±${location.accuracyMeters!.round()} m',
      if (location.speedMps != null && location.speedMps! > 0.5)
        '${(location.speedMps! * 3.6).toStringAsFixed(0)} km/j',
      if (distanceMeters != null)
        'Jarak ${LiveLocation.formatDistanceMeters(distanceMeters!)}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(coord, style: DuodleTheme.mono.copyWith(fontSize: 14)),
        const SizedBox(height: 4),
        Text(parts.join(' · '), style: DuodleTheme.listSubtitle),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({
    required this.message,
    required this.showSettings,
    required this.onOpenSettings,
    required this.onRetry,
  });

  final String message;
  final bool showSettings;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(DuodleTheme.m),
      decoration: BoxDecoration(
        color: DuodleTheme.blush,
        borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
        border: Border.all(color: DuodleTheme.error),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: DuodleTheme.error,
                size: 18,
              ),
              const SizedBox(width: DuodleTheme.s),
              Expanded(
                child: Text(
                  message,
                  style: DuodleTheme.listTitle.copyWith(
                    color: DuodleTheme.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: DuodleTheme.s),
          Wrap(
            spacing: DuodleTheme.s,
            runSpacing: DuodleTheme.s,
            children: [
              if (showSettings)
                OutlinedButton(
                  onPressed: onOpenSettings,
                  child: const Text('Buka pengaturan'),
                ),
              TextButton(
                onPressed: onRetry,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: DuodleTheme.ink, width: 1),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: DuodleTheme.listSubtitle),
      ],
    );
  }
}

class _ScrapbookRadarPainter extends CustomPainter {
  _ScrapbookRadarPainter({
    required this.ownLocation,
    required this.partnerLocation,
    required this.distanceMeters,
  }) : dark = AppColors.isDark;

  final LiveLocation? ownLocation;
  final LiveLocation? partnerLocation;
  final double? distanceMeters;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 18;

    final bgPaint = Paint()..color = DuodleTheme.creamCard;
    canvas.drawCircle(center, radius, bgPaint);

    final ringPaint = Paint()
      ..color = DuodleTheme.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    for (final factor in [0.35, 0.68, 1.0]) {
      canvas.drawCircle(center, radius * factor, ringPaint);
    }

    final axisPaint = Paint()
      ..color = DuodleTheme.line
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      axisPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      axisPaint,
    );

    _drawLabel(canvas, 'U', Offset(center.dx, center.dy - radius - 10));
    _drawLabel(canvas, 'S', Offset(center.dx, center.dy + radius + 10));
    _drawLabel(canvas, 'T', Offset(center.dx + radius + 10, center.dy));
    _drawLabel(canvas, 'B', Offset(center.dx - radius - 10, center.dy));

    final own = ownLocation;
    final partner = partnerLocation;
    if (own != null && partner != null) {
      final bearingRad = own.bearingDegreesTo(partner) * math.pi / 180;
      final normalizedDist = ((distanceMeters ?? 0) / 5000.0).clamp(0.18, 0.85);
      final partnerPoint = Offset(
        center.dx + math.sin(bearingRad) * radius * normalizedDist,
        center.dy - math.cos(bearingRad) * radius * normalizedDist,
      );
      final connector = Paint()
        ..color = DuodleTheme.primary
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke;
      canvas.drawLine(center, partnerPoint, connector);
      _drawPin(canvas, center, DuodleTheme.olive, 9);
      _drawPin(canvas, partnerPoint, DuodleTheme.primary, 10);
    } else if (own != null) {
      _drawPin(canvas, center, DuodleTheme.olive, 10);
    } else if (partner != null) {
      _drawPin(canvas, center, DuodleTheme.primary, 10);
    }
  }

  void _drawPin(Canvas canvas, Offset point, Color color, double r) {
    canvas.drawCircle(
      point,
      r + 4,
      Paint()..color = color.withAlpha(70),
    );
    canvas.drawCircle(point, r, Paint()..color = color);
    canvas.drawCircle(
      point,
      r,
      Paint()
        ..color = DuodleTheme.surface
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _drawLabel(Canvas canvas, String text, Offset center) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: DuodleTheme.fontBody,
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: DuodleTheme.muted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _ScrapbookRadarPainter oldDelegate) =>
      oldDelegate.dark != dark ||
      oldDelegate.ownLocation != ownLocation ||
      oldDelegate.partnerLocation != partnerLocation ||
      oldDelegate.distanceMeters != distanceMeters;
}
