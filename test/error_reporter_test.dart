import 'package:duodle/core/diagnostics/error_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    ErrorReporter.errorSink = null;
    ErrorReporter.eventSink = null;
  });

  test('recordError forwards details to errorSink', () {
    String? gotArea;
    Object? gotError;
    StackTrace? gotStack;
    Map<String, Object?>? gotContext;

    ErrorReporter.errorSink = (area, error, stack, context) {
      gotArea = area;
      gotError = error;
      gotStack = stack;
      gotContext = context;
    };

    final err = StateError('boom');
    final stack = StackTrace.current;
    ErrorReporter.recordError('pairing.create', err, stack, {'step': 'rpc'});

    expect(gotArea, 'pairing.create');
    expect(gotError, same(err));
    expect(gotStack, same(stack));
    expect(gotContext, {'step': 'rpc'});
  });

  test('trackEvent forwards name and params to eventSink', () {
    String? gotName;
    Map<String, Object?>? gotParams;

    ErrorReporter.eventSink = (name, params) {
      gotName = name;
      gotParams = params;
    };

    ErrorReporter.trackEvent('pairing_create_rejected', {
      'code': 'RATE_LIMITED',
    });

    expect(gotName, 'pairing_create_rejected');
    expect(gotParams, {'code': 'RATE_LIMITED'});
  });

  test('throwing sinks never propagate to callers', () {
    ErrorReporter.errorSink = (_, _, _, _) => throw StateError('sink down');
    ErrorReporter.eventSink = (_, _) => throw StateError('sink down');

    expect(
      () => ErrorReporter.recordError('test', ArgumentError('bad')),
      returnsNormally,
    );
    expect(() => ErrorReporter.trackEvent('evt'), returnsNormally);
  });
}
