import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/paper_widgets.dart';
import '../../app/theme/app_theme.dart';
import '../../core/session/session_controller.dart';

final _placeProvider = StateProvider<String?>((ref) {
  ref.watch(sessionProvider.select((s) => (s.user?.id, s.couple?.id)));
  return null;
});

class PlaceCard extends ConsumerWidget {
  const PlaceCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(_placeProvider);
    return Paper(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.place_outlined, color: clay),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  place ?? 'Tempat yang ingin kalian kunjungi',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          smallGap,
          const Text(
            'Catatan tempat · tersimpan selama sesi ini',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          smallGap,
          OutlinedButton(
            onPressed: () async {
              final value = await editText(
                context,
                'Tempat bersama',
                initial: place ?? '',
              );
              if (value != null && context.mounted) {
                ref.read(_placeProvider.notifier).state = value;
              }
            },
            child: Text(place == null ? 'Tambah tempat' : 'Ubah tempat'),
          ),
        ],
      ),
    );
  }
}
