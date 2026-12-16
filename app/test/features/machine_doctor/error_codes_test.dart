/// The error-code finder stays honestly unavailable: no verified records,
/// no fabricated tables.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/machine_doctor/domain/error_codes.dart';

void main() {
  group('error codes', () {
    test('no verified records ship in this build', () {
      expect(kVerifiedErrorCodes, isEmpty);
    });

    test('lookup returns the unavailable state with the exact reason', () {
      final ErrorCodeLookupResult result = lookupErrorCodes(
        manufacturer: 'Acme',
        modelSeries: 'X100',
        code: 'E42',
      );
      expect(result, isA<ErrorCodeUnavailable>());
      final ErrorCodeUnavailable unavailable =
          result as ErrorCodeUnavailable;
      expect(unavailable.reason, kErrorCodeUnavailableReason);
      expect(unavailable.reason, contains('inventing a table'));
    });

    test('the finder does not pretend partial matches exist', () {
      final ErrorCodeLookupResult result = lookupErrorCodes(
        manufacturer: '',
        modelSeries: '',
        code: '',
      );
      expect(result, isA<ErrorCodeUnavailable>());
    });
  });
}
