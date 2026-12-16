/// QR identity: payload build/parse round trips, unknown schemes and
/// malformed contents — whitelist only, never a URL, never a command.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/qr_identity.dart';

void main() {
  group('qr identity', () {
    test('machine payload round-trips', () {
      final String payload = machineQrPayload('M-0001');
      expect(payload, 'workshop-machine:M-0001');
      final QrParseResult parsed = parseQrPayload(payload);
      expect(parsed, isA<QrMachineIdentity>());
      expect((parsed as QrMachineIdentity).assetId, 'M-0001');
    });

    test('stock payload round-trips', () {
      final String payload = stockQrPayload('st-1');
      expect(payload, 'workshop-stock:st-1');
      final QrParseResult parsed = parseQrPayload(payload);
      expect(parsed, isA<QrStockIdentity>());
      expect((parsed as QrStockIdentity).itemId, 'st-1');
    });

    test('URLs and foreign codes are invalid, never opened', () {
      for (final String raw in <String>[
        'https://example.com/x',
        'intent://scan/#Intent;end',
        'wifi:S:net',
        'just some text',
      ]) {
        final QrParseResult parsed = parseQrPayload(raw);
        expect(parsed, isA<QrInvalid>(), reason: raw);
      }
    });

    test('empty and malformed payloads are rejected with a reason', () {
      final QrParseResult empty = parseQrPayload('   ');
      expect(empty, isA<QrInvalid>());
      expect((empty as QrInvalid).reason, isNotEmpty);

      final QrParseResult noId = parseQrPayload('workshop-machine:');
      expect(noId, isA<QrInvalid>());

      final QrParseResult badId =
          parseQrPayload('workshop-machine:M/0001');
      expect(badId, isA<QrInvalid>());
    });

    test('trailing whitespace around the payload is tolerated', () {
      final QrParseResult parsed =
          parseQrPayload('  workshop-machine:M-9  \n');
      expect(parsed, isA<QrMachineIdentity>());
      expect((parsed as QrMachineIdentity).assetId, 'M-9');
    });
  });
}
