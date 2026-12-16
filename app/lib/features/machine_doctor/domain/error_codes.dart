/// Verified error-code finder (Phase 07) — honest by construction.
///
/// A manufacturer error code means what *that* manufacturer documented for
/// *that* model series. Without licensed, verifiable manual data in this
/// repository, any table of codes would be invented — the exact failure the
/// phase brief forbids. So this build ships:
///
///   * the record shape ([VerifiedErrorCode]) with every field the review
///     requires, so a verified record drops in without touching screens;
///   * [kVerifiedErrorCodes] — **empty in this build**;
///   * [lookupErrorCodes], which returns [ErrorCodeUnavailable] with the
///     specific limitation instead of guessing, and would return matches
///     only on exact manufacturer + model-series agreement (codes are never
///     assumed portable across brands).
///
/// The limitation is surfaced verbatim on the finder screen and recorded in
/// the Phase 07 ledger. This is not a placeholder that pretends: there are
/// zero supported records, and the UI says so.
library;

/// One verified, manufacturer-specific error-code record.
class VerifiedErrorCode {
  const VerifiedErrorCode({
    required this.manufacturer,
    required this.modelSeries,
    required this.code,
    required this.meaning,
    required this.manual,
    this.manualRevision,
    required this.section,
    required this.safeGuidance,
    required this.limitations,
  });

  final String manufacturer;
  final String modelSeries;
  final String code;
  final String meaning;
  final String manual;
  final String? manualRevision;
  final String section;
  final String safeGuidance;
  final String limitations;
}

/// The shipped catalogue. Empty until reviewed manufacturer data exists —
/// never padded with plausible-looking codes.
const List<VerifiedErrorCode> kVerifiedErrorCodes = <VerifiedErrorCode>[];

/// Result of a lookup.
sealed class ErrorCodeLookupResult {
  const ErrorCodeLookupResult();
}

class ErrorCodeMatches extends ErrorCodeLookupResult {
  const ErrorCodeMatches(this.records);

  final List<VerifiedErrorCode> records;
}

/// The honest state: no verified records ship with this build.
class ErrorCodeUnavailable extends ErrorCodeLookupResult {
  const ErrorCodeUnavailable(this.reason);

  final String reason;
}

/// The exact, verbatim limitation shown to the user.
const String kErrorCodeUnavailableReason =
    'No verified manufacturer error-code records ship with this build. '
    'Error codes are only meaningful with the exact manual and model '
    'series they were documented for, and inventing a table would be '
    'dangerous — so this finder shows nothing rather than guessing. '
    'Check the machine\'s own manual, or record the code in the service '
    'log for a qualified technician.';

/// Exact-match lookup: manufacturer AND model series must agree with the
/// query (codes are never assumed to be portable between brands or models).
ErrorCodeLookupResult lookupErrorCodes({
  required String manufacturer,
  required String modelSeries,
  required String code,
}) {
  if (kVerifiedErrorCodes.isEmpty) {
    return const ErrorCodeUnavailable(kErrorCodeUnavailableReason);
  }
  final List<VerifiedErrorCode> matches = kVerifiedErrorCodes
      .where((VerifiedErrorCode r) =>
          r.manufacturer.toLowerCase() == manufacturer.trim().toLowerCase() &&
          r.modelSeries.toLowerCase() == modelSeries.trim().toLowerCase() &&
          r.code.trim().toUpperCase() == code.trim().toUpperCase())
      .toList(growable: false);
  if (matches.isEmpty) {
    return const ErrorCodeUnavailable(
      'No verified record matches that manufacturer, model series and '
      'code. Codes are not portable between brands — do not assume a '
      'meaning from a similar code elsewhere.',
    );
  }
  return ErrorCodeMatches(matches);
}
