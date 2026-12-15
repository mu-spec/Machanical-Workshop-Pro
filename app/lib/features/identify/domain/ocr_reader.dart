/// The OCR port — architecture §8, with the honest default.
///
/// **Blocker B-OCR-1 (this build):** no on-device text recognizer is
/// integrated. The task forbids fake recognition, and an implementation-only
/// environment cannot establish the dependency impact, model availability,
/// licensing review and Android permission behaviour that adopting a
/// recognizer (ML Kit-class dependency + capture path) requires — a new
/// dependency must be justified and security-reviewed *before* adoption, and
/// none of that can be verified without the build/test cycle this workflow
/// excludes. So:
///
///   * the port exists exactly as the architecture prescribes, so the flow,
///     the screens and the tests are real;
///   * the default adapter is [UnavailableOcrReader] — it returns
///     [OcrUnavailable] with the specific reason, never a guessed string;
///   * the working path is manual entry + confirmation (m29), which is fully
///     implemented: the user types or corrects the marking, confirms, then
///     searches — with the confirmation step the task requires before any
///     lookup;
///   * a future reviewed reader overrides `ocrReaderProvider`; no screen,
///     route or test changes.
///
/// Camera permission states are modelled here so a future reader cannot
/// invent its own: capture is user-initiated, permissions requested only
/// when a real reader needs them, denial is a first-class result.
library;

/// What a recognition attempt produced.
sealed class OcrOutcome {
  const OcrOutcome();
}

/// Recognized text from the image region. `confidence` is deliberately NOT
/// exposed as a UI percentage: OCR confidence is not verification (m29), and
/// a number would invite exactly the false trust the task forbids.
class OcrText extends OcrOutcome {
  const OcrText(this.text);

  /// The raw recognized string — the user must confirm or correct it before
  /// it is used for any search.
  final String text;
}

/// The reader cannot run in this build / on this device.
class OcrUnavailable extends OcrOutcome {
  const OcrUnavailable(this.reason);

  /// Specific, honest reason shown verbatim in the UI.
  final String reason;
}

/// The user cancelled capture, or picked no image. Not an error.
class OcrCancelled extends OcrOutcome {
  const OcrCancelled();
}

/// Capture was attempted but the permission was denied. Distinct from
/// unavailable so the UI can offer the settings path instead of an apology.
class OcrPermissionDenied extends OcrOutcome {
  const OcrPermissionDenied();
}

/// The port every reader implements.
abstract class OcrReader {
  /// Recognizes text in a user-captured or user-selected image.
  ///
  /// [imagePath] is the file produced by the system-mediated capture or
  /// picker flow. Implementations must never fetch anything over the network
  /// (Phases 01–07 have no INTERNET permission).
  Future<OcrOutcome> recognizeText({required String imagePath});
}

/// The production default: honest unavailability with the blocker text.
class UnavailableOcrReader implements OcrReader {
  const UnavailableOcrReader();

  static const String blockerReason =
      'On-device text recognition is not integrated in this build: the '
      'recognizer dependency, its model availability and its permission '
      'behaviour could not be established and security-reviewed within this '
      'release\'s constraints, and recognition is never simulated. Type or '
      'correct the marking below — the manual path searches the same '
      'catalogue.';

  @override
  Future<OcrOutcome> recognizeText({required String imagePath}) async {
    return const OcrUnavailable(blockerReason);
  }
}
