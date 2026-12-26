import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/widgets/notice_strip.dart';
import '../core/location/live_location_controller.dart';
import '../core/media/b2_upload.dart';
import 'router.dart';
import 'theme/app_theme.dart';

/// Root widget: Warm Doodle Scrapbook theme, Material 3, localized to
/// Indonesian (default per PRD-Design section 6.2).
class DuodleApp extends ConsumerWidget {
  const DuodleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(uploadQueueProvider);
    ref.watch(liveLocationProvider);
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Duodle',
      builder: (_, child) => NoticeStrip(child: child!),
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}
