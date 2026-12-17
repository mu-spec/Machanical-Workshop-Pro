/// OCR honesty: the Phase 07 adapter never invents recognition. In the
/// test environment the ML Kit channel does not exist, so a read attempt
/// must surface as OcrUnavailable with a specific reason — never OcrText,
/// never an empty "success".
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/features/identify/domain/ocr_reader.dart';
import 'package:mwp_workshop/features/machine_doctor/infrastructure/ml_kit_ocr_reader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('ML Kit adapter outcome mapping', () {
    test('a failing recognizer reports unavailable, not text', () async {
      const MlKitOcrReader reader = MlKitOcrReader();
      final OcrOutcome outcome = await reader.recognizeText(
        imagePath: '/nonexistent/nameplate.jpg',
      );
      expect(outcome, isA<OcrUnavailable>());
      final OcrUnavailable unavailable = outcome as OcrUnavailable;
      expect(unavailable.reason, isNotEmpty);
      expect(unavailable.reason, contains('Type or correct'));
    });

    test('the honest default still exists for scopes without the override',
        () async {
      const UnavailableOcrReader fallback = UnavailableOcrReader();
      final OcrOutcome outcome =
          await fallback.recognizeText(imagePath: 'x.jpg');
      expect(outcome, isA<OcrUnavailable>());
      expect(
        (outcome as OcrUnavailable).reason,
        UnavailableOcrReader.blockerReason,
      );
    });
  });
}
