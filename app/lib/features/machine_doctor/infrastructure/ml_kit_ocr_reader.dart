/// The Phase 07 on-device reader: ML Kit text recognition over a
/// user-captured photo (PRD: machine data read from a nameplate photo).
///
/// Honesty rules kept from the port (architecture §8): the raw string is
/// returned for the user to confirm or correct — never a guessed marking,
/// never a confidence percentage in the UI, never a network call (the app
/// has no INTERNET permission). A recognition failure is [OcrUnavailable]
/// with the specific reason, not an empty "success".
library;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'package:mwp_workshop/features/identify/domain/ocr_reader.dart';

class MlKitOcrReader implements OcrReader {
  const MlKitOcrReader();

  @override
  Future<OcrOutcome> recognizeText({required String imagePath}) async {
    final TextRecognizer recognizer =
        TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final RecognizedText recognized = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      // An empty result is a real result: nothing was legible. The user
      // confirms or types the marking — the flow never invents text.
      return OcrText(recognized.text);
    } on Object catch (e) {
      return OcrUnavailable(
        'The on-device recognizer could not read this photo '
        '(${e.runtimeType}). Type or correct the marking below — the manual '
        'path searches the same catalogue.',
      );
    } finally {
      await recognizer.close();
    }
  }
}
