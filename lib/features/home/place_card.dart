import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../../core/data/models.dart';
import '../../core/location/live_location_controller.dart';
import '../../core/network/connection.dart';
import '../../core/session/session_controller.dart';
import '../../shared/format.dart';

/// DS-04 "Lokasi langsung" summary card (SC-10 → SC-38):
/// displays opt-in live sharing state, partner freshness/distance,
/// and quick actions to open `/us/location` or external Maps.
class PlaceCard extends ConsumerWidget {
  const PlaceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final locState = ref.watch(liveLocationProvider);
    final offline = ref.watch(connectionProvider).unavailable;
    final partnerName = session.couple?.partnerName ?? 'Pasanganmu';
    final partner = locState.partnerLocation;
    final distance = locState.distanceMeters;

    final String title;
    final String subtitle;
    final bool active = partner != null || locState.isSharing;
    if (partner != null) {
      title = distance != null
          ? '$partnerName · ${LiveLocation.formatDistanceMeters(distance)}'
          : partnerName;
      final prefix = offline ? 'Disimpan' : 'Diperbarui';
      subtitle = '$prefix ${timeLabel(partner.updatedAt)}';
    } else if (locState.isSharing) {
      title = 'Berbagi lokasi aktif';
      subtitle = 'Berjalan di latar belakang · ketuk untuk atur';
    } else {
      title = 'Lokasi langsung nonaktif';
      subtitle = 'Ketuk untuk mulai berbagi';
    }

    final radius = BorderRadius.circular(DuodleTheme.cardRadius);
    return Material(
      color: DuodleTheme.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: () => context.push('/us/location'),
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.all(DuodleTheme.l),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: DuodleTheme.line, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: active ? DuodleTheme.sage : DuodleTheme.peach,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      active
                          ? Icons.location_on_outlined
                          : Icons.place_outlined,
                      size: 20,
                      color: active
                          ? DuodleTheme.forestDark
                          : DuodleTheme.primary,
                    ),
                  ),
                  const SizedBox(width: DuodleTheme.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DuodleTheme.listTitle,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: DuodleTheme.listSubtitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: DuodleTheme.m),
              Wrap(
                spacing: DuodleTheme.s,
                runSpacing: DuodleTheme.s,
                children: [
                  if (partner != null)
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(liveLocationProvider.notifier)
                          .openPartnerInMaps(partnerName),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: DuodleTheme.ink,
                        side: const BorderSide(color: DuodleTheme.line),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      icon: const Icon(
                        Icons.map_outlined,
                        size: 16,
                        color: DuodleTheme.primary,
                      ),
                      label: const Text('Buka di Maps'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/us/location'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: DuodleTheme.ink,
                      side: const BorderSide(color: DuodleTheme.line),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    icon: const Icon(
                      Icons.my_location_rounded,
                      size: 16,
                      color: DuodleTheme.primary,
                    ),
                    label: Text(active ? 'Buka' : 'Atur lokasi'),
                  ),
                ],
              ),
              const SizedBox(height: DuodleTheme.s),
              Text(
                'Lokasi hanya dibagikan saat kamu mengaktifkannya.',
                style: DuodleTheme.listSubtitle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
