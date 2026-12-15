/// The result type every units entry point returns.
///
/// Numerical truth never throws across a layer boundary (`architecture.md`
/// §4): a malformed number is an *expected* outcome of parsing user input,
/// not an exceptional one. Callers switch on the result and render an honest
/// message; nothing in this package uses `throw` for validation-class
/// problems.
///
/// This is deliberately its own small type rather than a dependency on a
/// generic `Result<T, E>`: the units layer has exactly one error vocabulary
/// ([UnitErrorCode]) and keeping it closed makes every caller's error handling
/// exhaustive by construction.
library;

/// Why a units operation did not produce a value.
///
/// Every variant maps to one honest sentence in the UI. None of them may say
/// "invalid" when the real problem is "missing" — those are different user
/// fixes (type something vs. check your units).
enum UnitErrorCode {
  /// The field is empty. Not a format error: the user simply has not typed.
  empty,

  /// Not a number this parser accepts (letters, symbols, two separators…).
  notANumber,

  /// The text parsed but is not finite (`1e999`, an overflowed literal).
  notFinite,

  /// A negative value where the quantity cannot be negative (a diameter).
  negative,

  /// A zero value where zero is physically meaningless (a width).
  nonPositive,

  /// Parsed fine, outside the accepted domain for this field.
  outOfRange,

  /// The unit symbol is not one this build knows.
  unknownUnit,
}

/// The success/failure pair returned by every parse and validation entry.
sealed class UnitResult<T> {
  const UnitResult();

  /// The value on success, `null` on failure.
  T? get valueOrNull => switch (this) {
        UnitOk<T>(:final value) => value,
        UnitErr<T>() => null,
      };

  /// The error on failure, `null` on success.
  UnitErrorCode? get errorOrNull => switch (this) {
        UnitOk<T>() => null,
        UnitErr<T>(:final code) => code,
      };

  /// Maps the success value, leaving an error untouched.
  UnitResult<R> map<R>(R Function(T value) transform) => switch (this) {
        UnitOk<T>(:final value) => UnitOk<R>(transform(value)),
        UnitErr<T>(:final code, :final detail) => UnitErr<R>(code, detail: detail),
      };
}

/// A produced value.
final class UnitOk<T> extends UnitResult<T> {
  const UnitOk(this.value);

  final T value;
}

/// A refused value, with a developer-facing [detail] for logs and tests.
///
/// [detail] never reaches the UI as-is; the UI switches on [code] and shows
/// its own wording, so a technical string cannot leak a false claim.
final class UnitErr<T> extends UnitResult<T> {
  const UnitErr(this.code, {this.detail = ''});

  final UnitErrorCode code;
  final String detail;
}
