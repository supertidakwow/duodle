import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/location/live_location_controller.dart';
import '../core/media/b2_upload.dart';
import '../shared/widgets/notice_strip.dart';
import 'router.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode_provider.dart';

/// Root widget: Warm Doodle Scrapbook theme, Material 3, localized to
/// Indonesian (default per PRD-Design section 6.2).
class DuodleApp extends ConsumerWidget {
  const DuodleApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(uploadQueueProvider);
    ref.watch(liveLocationProvider);
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Duodle',
      builder: (_, child) => _ThemeSync(child: NoticeStrip(child: child!)),
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      locale: const Locale('id'),
      supportedLocales: const [Locale('id'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}

/// Keeps the global [AppColors] palette synchronized with the active
/// [Theme.of(context).brightness] and marks mounted descendants dirty on change
/// without unmounting GoRouter's Navigator or losing scroll state.
class _ThemeSync extends StatefulWidget {
  const _ThemeSync({required this.child});

  final Widget child;

  @override
  State<_ThemeSync> createState() => _ThemeSyncState();
}

class _ThemeSyncState extends State<_ThemeSync> {
  Brightness? _applied;

  void _sync(Brightness brightness) {
    AppColors.apply(brightness);
    if (_applied != null && _applied != brightness) {
      void mark(Element element) {
        element.markNeedsBuild();
        element.visitChildren(mark);
      }

      if (mounted) {
        (context as Element).visitChildren(mark);
      }
    }
    _applied = brightness;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(Theme.of(context).brightness);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    _sync(brightness);
    final isDark = brightness == Brightness.dark;
    final overlay = (isDark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(statusBarColor: Colors.transparent);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: widget.child,
    );
  }
}
