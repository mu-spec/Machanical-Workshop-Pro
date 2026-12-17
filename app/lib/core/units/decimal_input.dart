/// Locale-aware numeric entry: parse what the user actually types.
///
/// Workshops type with either decimal convention — `0.05` under en-* locales,
/// `0,05` under many European ones — often on the same device after a
/// keyboard change. This parser accepts **both** separators and never guesses
/// a value the text does not contain:
///
///   * one separator only → decimal point, whichever character it is;
///   * two separators → ambiguous (`1.234.567` is thousands, `1,234,567`
///     too) → [UnitErrorCode.notANumber]; thousands grouping is rejected
///     outright rather than stripped, because stripping `1,234` as
///     `1234` vs `1.234` is exactly the kind of silent fabrication this app
///     forbids — the field stays visibly invalid until the user fixes it;
///   * leading `+`/`-`, exponent form, surrounding whitespace accepted
///     (exponents are legitimate for scientific values but still validated
///     for finiteness by the caller);
///   * empty/whitespace → [UnitErrorCode.empty] (distinct from notANumber —
///     the fix is "type something", not "fix your typing").
///
/// Pure Dart; the presentation layer passes a locale-derived separator hint
/// only for *display* — parsing is separator-agnostic by design.
library;

import 'unit_result.dart';

/// Parses user-typed decimal text into a `double`.
///
/// Never returns NaN for text that produced one: `NaN`/`Infinity` literals
/// are rejected as [UnitErrorCode.notANumber] so a non-finite value cannot
/// travel further into validation.
UnitResult<double> parseDecimal(String raw, {String? localeDecimalSeparator}) {
  final String text = raw.trim();
  if (text.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'nothing typed');
  }

  int dotCount = 0;
  int commaCount = 0;
  for (final int code in text.codeUnits) {
    if (code == 0x2E) dotCount++; // '.'
    if (code == 0x2C) commaCount++; // ','
  }

  String normalised;
  if (dotCount == 0 && commaCount == 0) {
    normalised = text;
  } else if (dotCount + commaCount == 1) {
    // Exactly one separator of either kind: it is the decimal point.
    normalised = text.replaceAll(',', '.');
  } else {
    // Multiple separators: either thousands grouping or a typo. Both are
    // refused — see the library doc for why guessing is worse than failing.
    return UnitErr(UnitErrorCode.notANumber,
        detail: 'multiple decimal separators in "$raw"');
  }

  // Strip a single leading sign; `+` is accepted, `-` is validated downstream
  // (a negative diameter is a *domain* error, not a parse error).
  final String candidate = normalised.trim();
  if (candidate.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'nothing typed');
  }

  // Literal spellings are not numeric entry; overflow of a numeric exponent
  // remains a distinct notFinite error.
  if (RegExp(r'^[+-]?(nan|infinity|inf)$', caseSensitive: false)
      .hasMatch(candidate)) {
    return UnitErr(UnitErrorCode.notANumber, detail: 'cannot read "$raw"');
  }
  final double? value = double.tryParse(candidate);
  if (value == null) {
    return UnitErr(UnitErrorCode.notANumber, detail: 'cannot read "$raw"');
  }
  if (value.isNaN || value.isInfinite) {
    return const UnitErr(UnitErrorCode.notFinite,
        detail: 'parsed a non-finite value');
  }

  // If the caller offered a locale separator and the raw text used the other
  // one, that is fine — but a value that only parses after *dropping*
  // characters would be suspicious; nothing here drops characters.
  assert(localeDecimalSeparator == null || localeDecimalSeparator == '.' ||
      localeDecimalSeparator == ',');
  return UnitOk(value);
}

/// Formats a value for a text field the user will edit again: fixed decimals
/// with the locale's separator, no thousands grouping (grouping is rejected
/// on parse, so it must never be produced on display — the round trip has to
/// stay stable).
String formatForEditing(double value,
    {int decimals = 2, String localeDecimalSeparator = '.'}) {
  if (!value.isFinite) return '';
  String fixed = value.toStringAsFixed(decimals);
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '');
    fixed = fixed.replaceAll(RegExp(r'\.$'), '');
  }
  if (fixed == '-0') fixed = '0';
  if (localeDecimalSeparator != '.') {
    fixed = fixed.replaceAll('.', localeDecimalSeparator);
  }
  return fixed;
}
