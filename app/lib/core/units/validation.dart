/// Field-level validation for measurement entry — the honest error list.
///
/// Every [ValidationCode] is a distinct user fix, and every message states
/// the problem without ever implying the app "corrected" anything. Nothing
/// here silently clamps, defaults or discards: a rejected field keeps the
/// typed text so the user can edit it (task: "preserve entered values and
/// units").
///
/// The domain-specific plausibility rules (bore < OD, non-negative width,
/// physically impossible sizes) are expressed as small composable functions
/// so each matcher can assemble exactly the checks its family needs — and so
/// each check is unit-testable in isolation.
///
/// Pure Dart.
library;

import 'length.dart';
import 'unit_result.dart';

/// Which validation rule failed.
enum ValidationCode {
  /// Nothing typed (distinct from malformed — see `decimal_input.dart`).
  missing,

  /// Parsed but NaN/∞.
  notFinite,

  /// Negative where the quantity cannot be negative.
  negative,

  /// Zero where zero is physically meaningless (a width of 0 mm).
  nonPositive,

  /// Outside this field's accepted domain (e.g. tolerance above 25 % of
  /// nominal — likely a unit mistake).
  outOfRange,

  /// Two fields contradict each other (outer diameter ≤ bore).
  implausible,
}

/// One failed rule on one named field.
class ValidationIssue {
  const ValidationIssue({
    required this.field,
    required this.code,
    required this.message,
  });

  /// Stable field key (`bore`, `outerDiameter`, `pitch`, …) — tests and the
  /// UI's inline-error mapping switch on this, not on message text.
  final String field;

  final ValidationCode code;

  /// Honest, user-facing sentence. Never claims a value was accepted.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ValidationIssue &&
      other.field == field &&
      other.code == code;

  @override
  int get hashCode => Object.hash(field, code);

  @override
  String toString() => 'ValidationIssue($field: $code — $message)';
}

/// Validates one *parsed* length field.
///
/// The parse stage (`parseDecimal`) has already produced a finite double or
/// an [UnitErrorCode.empty]/[UnitErrorCode.notANumber] error — missing input
/// never reaches this function. Here the domain rules apply: mechanical
/// dimensions are non-negative and non-zero unless [allowNegative] or
/// [allowZero] says otherwise (a signed tolerance field allows negatives;
/// a clearance field allows zero).
///
/// Returns the canonical [Length] on success.
UnitResult<Length> validateEnteredLength({
  required String field,
  required double entered,
  required LengthUnit unit,
  bool allowNegative = false,
  bool allowZero = false,
}) {
  if (entered.isNaN || entered.isInfinite) {
    return UnitErr(UnitErrorCode.notFinite, detail: field);
  }
  if (!allowNegative && entered < 0) {
    return UnitErr(UnitErrorCode.negative, detail: field);
  }
  if (!allowZero && entered == 0) {
    return UnitErr(UnitErrorCode.nonPositive, detail: field);
  }
  final Length length = Length.inUnit(entered, unit);
  if (!length.isFinite) {
    return UnitErr(UnitErrorCode.notFinite, detail: field);
  }
  return UnitOk(length);
}

/// Outer-diameter-must-exceed-bore, the one cross-field rule every
/// OD/bore family shares (bearings, seals, bushes).
///
/// Returns `null` when the pair is coherent, otherwise the issue to show.
ValidationIssue? validateOuterExceedsBore({
  required String boreField,
  required Length? bore,
  required String outerField,
  required Length? outer,
}) {
  if (bore == null || outer == null) return null; // missing handled per-field
  if (!bore.isFinite || !outer.isFinite) return null; // per-field checks cover it
  if (outer.metres <= bore.metres) {
    return ValidationIssue(
      field: outerField,
      code: ValidationCode.implausible,
      message: 'Outer diameter must be larger than the inner diameter.',
    );
  }
  return null;
}

/// Plausibility band for a length search: reject values that cannot be real
/// workshop measurements (below one micron, above 10 m) — usually a unit
/// mistake (metres typed into a millimetre field).
///
/// Returns `null` when plausible, otherwise an [outOfRange] issue.
ValidationIssue? validatePlausibleLength(String field, Length? length) {
  if (length == null || !length.isFinite) return null;
  const Length minimum = Length.millimetres(0.001); // 1 µm
  const Length maximum = Length.metres(10);
  if (length.metres < minimum.metres || length.metres > maximum.metres) {
    return ValidationIssue(
      field: field,
      code: ValidationCode.outOfRange,
      message: 'Value is outside the plausible measurement range '
          '(0.001 mm – 10 000 mm). Check the unit you selected.',
    );
  }
  return null;
}
