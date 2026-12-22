import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// NAV-03: surfaces pushed over the shell must return to their origin when they were opened from inside the app, and to a…
void popOrGo(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}
