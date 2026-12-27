import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

typedef ErrorSink = void Function(
  String area,
  Object error,
  StackTrace? stack,
  Map<String, Object?> context,
);

typedef EventSink = void Function(String name, Map<String, Object?> params);

/// Single-source runtime error logger and pluggable analytics sink.
/// Emits structured `[DUODLE_ERR]` / `[DUODLE_EVT]` lines visible in `adb logcat`
/// and forwards safe metadata (never letters, photos, or pairing codes) to an
/// optional external platform sink (Crashlytics, Sentry, PostHog, etc.).
abstract final class ErrorReporter {
  static ErrorSink? errorSink;
  static EventSink? eventSink;
  static bool _handlersInstalled = false;

  static void installGlobalHandlers() {
    if (_handlersInstalled) return;
    _handlersInstalled = true;

    final previousFlutterError = FlutterError.onError;
    FlutterError.onError = (details) {
      recordError('flutter', details.exception, details.stack);
      if (previousFlutterError != null) {
        previousFlutterError(details);
      } else {
        FlutterError.presentError(details);
      }
    };

    final previousPlatformError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      recordError('platform', error, stack);
      return previousPlatformError?.call(error, stack) ?? false;
    };
  }

  static void recordError(
    String area,
    Object error, [
    StackTrace? stack,
    Map<String, Object?> context = const {},
  ]) {
    if (kDebugMode) {
      final suffix = context.isEmpty ? '' : ' $context';
      debugPrint('[DUODLE_ERR][$area] ${error.runtimeType}: $error$suffix');
      if (stack != null) {
        final topFrames = stack.toString().split('\n').take(8).join('\n');
        if (topFrames.isNotEmpty) {
          debugPrint('[DUODLE_ERR][$area] stack:\n$topFrames');
        }
      }
      developer.log(
        '${error.runtimeType}: $error$suffix',
        name: 'duodle.$area',
        level: 1000,
        error: error,
        stackTrace: stack,
      );
    }
    try {
      errorSink?.call(area, error, stack, context);
    } catch (_) {
      // Never let a telemetry sink crash the app.
    }
  }

  static void trackEvent(
    String name, [
    Map<String, Object?> params = const {},
  ]) {
    if (kDebugMode) {
      final suffix = params.isEmpty ? '' : ' $params';
      debugPrint('[DUODLE_EVT] $name$suffix');
    }
    try {
      eventSink?.call(name, params);
    } catch (_) {
      // Never let an analytics sink crash the app.
    }
  }
}
