import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/memories.dart';
import '../../app/theme/app_theme.dart' as theme;
import '../../core/session/session_controller.dart';
import 'memories_provider.dart';

/// DS-09/DS-10/DS-11/DS-12 (F08-F10, P1): Memories tab wired to the
/// session-backed album. Timeline, calendar and bucket list live here.
class MemoriesScreen extends ConsumerWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final couple = session.couple;
    final album = ref.watch(albumProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kenangan')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (couple?.relationshipStartDate != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ruang ${session.user?.displayName ?? ''} & ${couple?.partnerName ?? ''}',
                    style: theme.script.copyWith(fontSize: 26),
                  ),
                ),
              ),
            Expanded(child: Memories(album)),
          ],
        ),
      ),
    );
  }
}
