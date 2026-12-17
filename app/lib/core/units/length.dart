/// Length: the canonical-quantity core of the units layer.
///
/// **Canonical storage is the metre** (`architecture.md` §5: `value_si REAL`,
/// "canonical SI (metres …)"). Every conversion that enters or leaves this
/// class uses an *exact* definition where one exists:
///
///   * 1 mm  = 0.001 m            (exact, SI prefix)
///   * 1 in  = 0.0254 m           (exact, international inch since 1959)
///   * 1 thou = 0.0000254 m       (exact, 1/1000 inch)
///
/// There is no floating-point "approximately 25.4" anywhere: `Length.inches(1)`
/// and `Length.millimetres(25.4)` differ only by IEEE-754 rounding of the two
/// exact products, which is why equality comparisons on raw doubles are not
/// used for matching — matchers compare with explicit tolerances (see the
/// bearing matcher).
///
/// Pure Dart on purpose: this file must be testable and importable without a
/// Flutter engine, because it is the numerical truth layer.
library;

import 'unit_result.dart';

/// A non-negative-or-any real length in metres, held as a `double`.
///
/// The constructor is private: [Length] values are only ever created through
/// the named constructors, so a "value in mm stored in the metres field" bug
/// cannot be written by hand. The arithmetic forms are `const` constructors
/// (the factors are compile-time constants) so presets and range bounds can
/// live in const lists; [Length.inUnit] stays a factory because it switches
/// on its argument.
class Length {
  const Length._(this.metres);

  /// Canonical SI metres. Never expose this to the UI directly — convert to
  /// the display unit first (rounding happens only at that boundary).
  final double metres;

  // ── Named constructors ───────────────────────────────────────────────────

  /// Metres (canonical).
  const Length.metres(double value) : this._(value);

  /// Millimetres — the workshop's natural entry unit. Exact: × 0.001.
  const Length.millimetres(double value) : this._(value * 0.001);

  /// Centimetres. Exact: × 0.01.
  const Length.centimetres(double value) : this._(value * 0.01);

  /// Kilometres. Exact: × 1000.
  const Length.kilometres(double value) : this._(value * 1000.0);

  /// Inches. **Exact by definition: × 0.0254.** The task's conversion
  /// requirement (1 in = 25.4 mm) is satisfied by this single constant —
  /// `inches(1).inMillimetres == 25.4` holds to IEEE-754 double precision
  /// because both sides are the same product (1 × 0.0254 × 1000).
  const Length.inches(double value) : this._(value * 0.0254);

  /// Thou / mil (1/1000 inch). Exact: × 0.0000254.
  const Length.thou(double value) : this._(value * 0.0000254);

  /// A length in [unit] expressed in [value] of that unit — the entry path
  /// used by forms that carry their own unit selector.
  factory Length.inUnit(double value, LengthUnit unit) => switch (unit) {
        LengthUnit.millimetre => Length.millimetres(value),
        LengthUnit.centimetre => Length.centimetres(value),
        LengthUnit.metre => Length.metres(value),
        LengthUnit.inch => Length.inches(value),
        LengthUnit.thou => Length.thou(value),
      };

  // ── Extraction ────────────────────────────────────────────────────────────

  /// Millimetres (× 1000).
  double get inMillimetres => metres * 1000.0;

  /// Centimetres (÷ 100).
  double get inCentimetres => metres * 100.0;

  /// Inches (÷ 0.0254 — the same exact constant as the factory).
  double get inInches => metres / 0.0254;

  /// Thou (÷ 0.0000254).
  double get inThou => metres / 0.0000254;

  /// The value in [unit]; the inverse of [Length.inUnit].
  double inUnit(LengthUnit unit) => switch (unit) {
        LengthUnit.millimetre => inMillimetres,
        LengthUnit.centimetre => inCentimetres,
        LengthUnit.metre => metres,
        LengthUnit.inch => inInches,
        LengthUnit.thou => inThou,
      };

  // ── Properties ────────────────────────────────────────────────────────────

  bool get isFinite => metres.isFinite;
  bool get isNaN => metres.isNaN;
  bool get isNegative => metres < 0;
  bool get isZero => metres == 0;

  // ── Arithmetic ────────────────────────────────────────────────────────────

  Length operator +(Length other) => Length._(metres + other.metres);
  Length operator -(Length other) => Length._(metres - other.metres);
  Length operator *(double factor) => Length._(metres * factor);
  Length operator /(double divisor) => Length._(metres / divisor);

  /// Absolute difference — the quantity matchers actually compare.
  Length abs() => Length._(metres.abs());

  /// Three-way ordering for sorts (smallest first).
  int compareTo(Length other) => metres.compareTo(other.metres);

  @override
  bool operator ==(Object other) =>
      other is Length && other.metres == metres;

  @override
  int get hashCode => metres.hashCode;

  @override
  String toString() => 'Length(${inMillimetres} mm)';
}

/// The units a length can be *entered or displayed* in.
///
/// Not an enum of "systems": a metric user typing a tolerance still sees mm,
/// and an imperial user may toggle in/lb. The persisted `UnitSystem`
/// preference decides which member a form defaults to; this enum itself has
/// no opinion about preferences.
enum LengthUnit {
  millimetre('mm', 'Millimetres'),
  centimetre('cm', 'Centimetres'),
  metre('m', 'Metres'),
  inch('in', 'Inches'),
  thou('thou', 'Thou (0.001 in)');

  const LengthUnit(this.symbol, this.label);

  /// Display symbol as the approved forms show it (`mm`, `in`…).
  final String symbol;

  /// Human label for pickers.
  final String label;
}

/// Parses a unit symbol case-insensitively (`'MM'`, `'In'`, `'IN'` all work —
/// workshop users type fast and capitals are common on caliper screens).
///
/// Also accepts a few honest aliases people actually type: `"` for inch,
/// `mm.` and `″`. Unknown symbols are [UnitErrorCode.unknownUnit], never a
/// silent default: guessing `mm` for a typo would fabricate a dimension.
UnitResult<LengthUnit> parseLengthUnit(String raw) {
  final String symbol = raw.trim().toLowerCase();
  if (symbol.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'no unit given');
  }
  return switch (symbol) {
    'mm' || 'millimeter' || 'millimetre' || 'mm.' => const UnitOk(LengthUnit.millimetre),
    'cm' || 'centimeter' || 'centimetre' => const UnitOk(LengthUnit.centimetre),
    'm' || 'meter' || 'metre' => const UnitOk(LengthUnit.metre),
    'in' || 'inch' || 'inches' || '"' || '″' || 'in.' => const UnitOk(LengthUnit.inch),
    'thou' || 'mil' || 'mils' || '0.001in' => const UnitOk(LengthUnit.thou),
    _ => UnitErr(UnitErrorCode.unknownUnit, detail: 'unrecognised unit: $raw'),
  };
}

/// A ± tolerance band around a nominal length.
///
/// Stored as a *half-width*: `±0.05 mm` is a [LengthTolerance] whose
/// [halfWidth] is 0.05 mm. The band is inclusive on both ends, matching how a
/// workshop reads a drawing (0.050 is inside the band).
class LengthTolerance {
  const LengthTolerance._(this.halfWidth);

  /// The ± value. Always non-negative; [LengthTolerance.tryCreate] refuses
  /// negatives so a signed typo cannot invert a band.
  final Length halfWidth;

  /// `± [value]` — the only constructor forms use.
  factory LengthTolerance.plusMinus(Length value) =>
      LengthTolerance._(value.abs());

  /// Validates the half-width: must be finite and non-negative.
  static UnitResult<LengthTolerance> tryCreate(Length value) {
    if (!value.isFinite) {
      return const UnitErr(UnitErrorCode.notFinite);
    }
    if (value.isNegative) {
      return const UnitErr(UnitErrorCode.negative,
          detail: 'tolerance half-width must not be negative');
    }
    return UnitOk(LengthTolerance.plusMinus(value));
  }

  /// Whether [actual] lies within ±[halfWidth] of [nominal] (inclusive).
  ///
  /// NaN inputs are **outside** the band: an unknown dimension must never
  /// count as a match.
  bool contains({required Length nominal, required Length actual}) {
    if (!nominal.isFinite || !actual.isFinite || !halfWidth.isFinite) {
      return false;
    }
    // Compare against the inclusive endpoints, avoiding cancellation in
    // (actual - nominal), which can round an exact boundary outside.
    return actual.metres >= nominal.metres - halfWidth.metres &&
        actual.metres <= nominal.metres + halfWidth.metres;
  }

  @override
  bool operator ==(Object other) =>
      other is LengthTolerance && other.halfWidth == halfWidth;

  @override
  int get hashCode => halfWidth.hashCode;

  @override
  String toString() => '±${halfWidth.inMillimetres} mm';
}
