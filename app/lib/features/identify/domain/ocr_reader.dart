/// The OCR port — architecture §8, with the honest default.
///
/// **Blocker B-OCR-1 — closed in Phase 07:** the reviewed on-device
/// reader (`google_mlkit_text_recognition`, bundled model, offline) is
/// the production adapter, overridden in `main()`; `image_picker` feeds
/// it a real photo (Identify capture and the mnameplate confirmation).
/// What stays true from the original boundary:
///
///   * the default adapter is still [UnavailableOcrReader] — the unit
///     test default and any scope built without the override, returning
///     [OcrUnavailable] with the specific reason, never a guessed string;
///   * recognition output is raw text the user confirms or corrects
///     before any search (m29) — never auto-saved, never a confidence
///     percentage in the UI;
///   * a recognition failure is an honest [OcrUnavailable], not an empty
///     success.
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
