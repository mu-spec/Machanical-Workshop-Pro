/// The calculation runner — entered text in, validated canonical values out.
///
/// One place where every calculator's inputs are parsed, unit-converted and
/// bounds-checked before the pure engine sees them, and where canonical
/// results are converted back for display. The engines themselves never see a
/// string; the UI never does arithmetic.
///
/// Rules enforced here (task §4):
///   * entered text is parsed with [parseDecimal] (both decimal separators,
///     thousands grouping refused, NaN/∞ refused);
///   * units are exact [UnitDef] conversions — no rounding anywhere;
///   * bounds are checked in the **entered** unit, as the user typed them;
///   * cross-field checks run after per-field checks and report the spec's
///     own message;
///   * nothing is clamped, defaulted or rewritten — a rejected field keeps
///     its typed text (the UI holds it, this layer only reports).
///
/// Pure Dart.
library;

import '../../../core/units/calculation_units.dart';
import '../../../core/units/decimal_input.dart';
import '../../../core/units/display_rounding.dart';
import '../../../core/units/unit_result.dart';
import '../../../core/units/validation.dart';
import '../domain/calculators/calculator_spec.dart';

/// One input exactly as the user entered it: the raw text plus the unit they
/// had selected. This is what history and presets store, and what reopening
/// puts back into the fields.
class EnteredFieldValue {
  const EnteredFieldValue({required this.raw, required this.unit});

  final String raw;
  final String unit;

  Map<String, Object?> toJson() => <String, Object?>{'raw': raw, 'unit': unit};

  static EnteredFieldValue? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final Object? raw = json['raw'];
    final Object? unit = json['unit'];
    if (raw is! String || unit is! String) return null;
    return EnteredFieldValue(raw: raw, unit: unit);
  }
}

/// One result, ready for display: the canonical value, the display unit the
/// user chose, the converted number, and the formatted string.
class DisplayedResult {
  const DisplayedResult({
    required this.canonical,
    required this.unit,
    required this.valueInUnit,
    required this.formatted,
  });

  final double canonical;
  final String unit;
  final double valueInUnit;

  /// Formatted with [formatDecimal] — the single rounding site.
  final String formatted;

  Map<String, Object?> toJson() => <String, Object?>{
        'value': canonical,
        'unit': unit,
      };
}

/// The full outcome of one Calculate press.
class CalcRun {
  const CalcRun({
    required this.issues,
    this.outcome,
    this.canonicalInputs = const <String, double>{},
    this.displayed = const <String, DisplayedResult>{},
  });

  /// Empty when the run is valid.
  final List<ValidationIssue> issues;

  final CalcOutcome? outcome;

  /// Canonical SI inputs that reached the engine (valid runs only).
  final Map<String, double> canonicalInputs;

  /// Per-output display values (valid runs only).
  final Map<String, DisplayedResult> displayed;

  bool get isValid => issues.isEmpty && outcome != null;
}

/// Validates, converts and computes [spec] for the entered values.
///
/// [entered] maps input key → raw text; [units] maps input key → unit symbol
/// (select inputs ignore it); [selects] maps select key → chosen option;
/// [outputUnits] maps output key → preferred display unit (falls back to the
/// first unit in the output spec).
CalcRun runCalculation(
  CalculatorSpec spec, {
  required Map<String, String> entered,
  Map<String, String> units = const <String, String>{},
  Map<String, String> selects = const <String, String>{},
  Map<String, String> outputUnits = const <String, String>{},
}) {
  final List<ValidationIssue> issues = <ValidationIssue>[];
  final Map<String, double> canonical = <String, double>{};
  final Map<String, String> resolvedSelects = <String, String>{};

  for (final CalcInputSpec input in spec.inputs) {
    if (input.selectOptions != null) {
      final String chosen =
          selects[input.key] ?? input.selectOptions!.first;
      if (!input.selectOptions!.contains(chosen)) {
        issues.add(ValidationIssue(
          field: input.key,
          code: ValidationCode.outOfRange,
          message: '"$chosen" is not one of the options for ${input.label}.',
        ));
        continue;
      }
      resolvedSelects[input.key] = chosen;
      continue;
    }

    final String? raw = entered[input.key];
    if (raw == null || raw.trim().isEmpty) {
      if (input.required) {
        issues.add(ValidationIssue(
          field: input.key,
          code: ValidationCode.missing,
          message: '${input.label} is required.',
        ));
      }
      continue;
    }

    final UnitResult<double> parsed = parseDecimal(raw);
    final UnitErrorCode? parseError = parsed.errorOrNull;
    if (parseError != null) {
      issues.add(ValidationIssue(
        field: input.key,
        code: switch (parseError) {
          UnitErrorCode.empty => ValidationCode.missing,
          UnitErrorCode.notFinite => ValidationCode.notFinite,
          _ => ValidationCode.outOfRange,
        },
        message: switch (parseError) {
          UnitErrorCode.empty => '${input.label} is required.',
          UnitErrorCode.notFinite =>
            '${input.label} must be a finite number (the text "$raw" is not).',
          UnitErrorCode.notANumber =>
            '"$raw" is not a number — check ${input.label} and try again.',
          _ => '"$raw" cannot be read as a number for ${input.label}.',
        },
      ));
      continue;
    }

    final double value = parsed.valueOrNull!;

    // Bounds in the entered unit, exactly as typed.
    final double? min = input.minValue;
    final double? max = input.maxValue;
    if (min != null && value < min) {
      final bool negativeCase = min == 0;
      issues.add(ValidationIssue(
        field: input.key,
        code: negativeCase ? ValidationCode.negative : ValidationCode.outOfRange,
        message: negativeCase
            ? '${input.label} cannot be negative (entered $raw).'
            : '${input.label} must be at least $min (entered $raw).',
      ));
      continue;
    }
    if (max != null && value > max) {
      issues.add(ValidationIssue(
        field: input.key,
        code: ValidationCode.outOfRange,
        message: '${input.label} must be at most $max (entered $raw).',
      ));
      continue;
    }

    // Exact unit conversion to canonical SI.
    final String unitSymbol = units[input.key] ?? input.units.first;
    final UnitDef unit;
    try {
      unit = unitFor(input.dimension, unitSymbol);
    } on ArgumentError {
      issues.add(ValidationIssue(
        field: input.key,
        code: ValidationCode.outOfRange,
        message: 'Unknown unit "$unitSymbol" for ${input.label}.',
      ));
      continue;
    }
    final double canonicalValue = unit.toCanonical(value);
    if (!canonicalValue.isFinite) {
      issues.add(ValidationIssue(
        field: input.key,
        code: ValidationCode.notFinite,
        message: '${input.label} converted to a non-finite value — check the unit.',
      ));
      continue;
    }
    canonical[input.key] = canonicalValue;
  }

  // Cross-field checks, only when per-field checks passed: a check that
  // reads a missing field must not fire before the field's own message.
  if (issues.isEmpty) {
    for (final CrossFieldCheck check in spec.crossFieldChecks) {
      if (!check.ok(canonical, resolvedSelects)) {
        issues.add(ValidationIssue(
          field: spec.id,
          code: ValidationCode.implausible,
          message: check.message,
        ));
      }
    }
  }

  if (issues.isNotEmpty) {
    return CalcRun(issues: issues);
  }

  final CalcOutcome outcome = spec.compute(canonical, resolvedSelects);

  final Map<String, DisplayedResult> displayed = <String, DisplayedResult>{};
  for (final CalcOutputSpec output in spec.outputs) {
    final double? canonicalValue = outcome.values[output.key];
    if (canonicalValue == null) continue;
    final String symbol = outputUnits[output.key] ?? output.units.first;
    final UnitDef unit = unitFor(output.dimension, symbol);
    final double inUnit = unit.fromCanonical(canonicalValue);
    displayed[output.key] = DisplayedResult(
      canonical: canonicalValue,
      unit: symbol,
      valueInUnit: inUnit,
      formatted: formatDecimal(inUnit),
    );
  }

  return CalcRun(
    issues: const <ValidationIssue>[],
    outcome: outcome,
    canonicalInputs: canonical,
    displayed: displayed,
  );
}

/// Round-trips an entered value through canonical and back: the property the
/// acceptance gate calls "unit round-trip". Returns the value re-expressed in
/// [unit]; the caller compares it to the original within formatting
/// precision.
double roundTripValue(
  String dimension,
  String unit,
  double entered,
) {
  final UnitDef def = unitFor(dimension, unit);
  return def.fromCanonical(def.toCanonical(entered));
}
