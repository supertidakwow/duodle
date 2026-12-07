import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';

/// Session-scoped shared place (mock until the backend persists it).
final _placeProvider = StateProvider<String?>((ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.couple?.id)));
  return 'Kopi Sudirman';
});

/// DS-04 "Tempat bersama" card: place disc + name, sharer caption,
/// Buka di Maps / Simpan pills and the privacy footnote.
class PlaceCard extends ConsumerWidget {
  const PlaceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final place = ref.watch(_placeProvider);
    final partner = session.couple?.partnerName ?? 'Raka';

    return Material(
      color: DuodleTheme.surface,
      borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(DuodleTheme.l),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DuodleTheme.cardRadius),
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
                  decoration: const BoxDecoration(
                    color: DuodleTheme.peach,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.place_outlined,
                    size: 20,
                    color: DuodleTheme.primary,
                  ),
                ),
                const SizedBox(width: DuodleTheme.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place ?? 'Tempat yang ingin kalian kunjungi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DuodleTheme.listTitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Dibagikan $partner · 3 Des',
                        style: DuodleTheme.listSubtitle,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.m),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DuodleTheme.ink,
                    side: const BorderSide(color: DuodleTheme.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.map_outlined,
                      size: 15, color: DuodleTheme.primary),
                  label: const Text('Buka di Maps'),
                ),
                const SizedBox(width: DuodleTheme.s),
                OutlinedButton.icon(
                  onPressed: () {},
                  style: OutlinedButton.styleFrom(
                    foregroundColor: DuodleTheme.ink,
                    side: const BorderSide(color: DuodleTheme.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.favorite_border,
                      size: 15, color: DuodleTheme.primary),
                  label: const Text('Simpan'),
                ),
              ],
            ),
            const SizedBox(height: DuodleTheme.s),
            Text(
              'Lokasi hanya tampil karena dibagikan.',
              style: DuodleTheme.listSubtitle,
            ),
          ],
        ),
      ),
    );
  }
}
