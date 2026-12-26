import 'package:duodle/core/data/errors.dart';
import 'package:duodle/core/data/supabase_backend.dart';
import 'package:duodle/core/notifications/push_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PushService.routeForPayload (NAV-04)', () {
    const validUuid = '12345678-1234-4abc-8def-1234567890ab';

    test('maps allowlisted types with valid UUIDs and without IDs', () {
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': validUuid}),
        '/letters/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'letter'}), '/letters');
      expect(
        PushService.routeForPayload({'type': 'memory', 'id': validUuid}),
        '/memories/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'memory'}), '/memories');
      expect(
        PushService.routeForPayload({'type': 'doodle', 'id': validUuid}),
        '/doodles/$validUuid',
      );
      expect(PushService.routeForPayload({'type': 'doodle'}), '/doodles');
      expect(PushService.routeForPayload({'type': 'mood'}), '/home');
      expect(
        PushService.routeForPayload({'type': 'calendar'}),
        '/memories/calendar',
      );
      expect(
        PushService.routeForPayload({'type': 'bucket_item'}),
        '/us/bucket-list',
      );
      expect(PushService.routeForPayload({'type': 'location'}), '/us/location');
    });

    test('rejects unknown types, non-string IDs, and malformed/malicious IDs', () {
      expect(PushService.routeForPayload({'type': 'unknown'}), isNull);
      expect(PushService.routeForPayload({'type': '../settings'}), isNull);
      expect(
        PushService.routeForPayload({'type': 'https://evil.example'}),
        isNull,
      );
      expect(PushService.routeForPayload({}), isNull);
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': '../settings'}),
        isNull,
      );
      expect(
        PushService.routeForPayload({
          'type': 'memory',
          'id': 'https://evil.example',
        }),
        isNull,
      );
      expect(
        PushService.routeForPayload({'type': 'doodle', 'id': 12345}),
        isNull,
      );
      expect(
        PushService.routeForPayload({'type': 'letter', 'id': ''}),
        '/letters',
      );
    });
  });

  group('SupabaseBackend.mapAccountDeletionError', () {
    test('maps REAUTH_REQUIRED and 401/403 to AuthException', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 403,
          code: 'REAUTH_REQUIRED',
        ),
        isA<AuthException>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 401),
        isA<AuthException>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 403),
        isA<AuthException>(),
      );
    });

    test('maps UPLOAD_RECONCILIATION_REQUIRED to ConflictException', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 409,
          code: 'UPLOAD_RECONCILIATION_REQUIRED',
        ),
        isA<ConflictException>(),
      );
    });

    test('maps generic 500/503 errors to StateError', () {
      expect(
        SupabaseBackend.mapAccountDeletionError(
          status: 500,
          code: 'INTERNAL_ERROR',
        ),
        isA<StateError>(),
      );
      expect(
        SupabaseBackend.mapAccountDeletionError(status: 503),
        isA<StateError>(),
      );
    });
  });
}
