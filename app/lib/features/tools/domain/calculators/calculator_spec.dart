/// The shared calculator contract.
///
/// A [CalculatorSpec] is a *pure* description of one calculator — its inputs,
/// its outputs, its formula, its assumptions, its sources and its independent
/// fixture. Nothing in this file reads a clock, an asset, a database or a
/// locale. The full mechanism — entered-unit conversion, bounds, unit
/// display — lives in the presentation layer and in `core/units`.
///
/// ## Why the spec carries a fixture
///
/// The acceptance gate requires an independent check per calculator. The
/// fixture lives in the spec itself so that the registry cannot silently
/// ship a calculator that has not been verified against a known-good case.
/// Every spec carries at least one fixture; the tests iterate the registry
/// and assert every fixture against the spec's own compute path.
///
/// ## Verification status
///
/// Every calculator in the registry is labelled [kVerificationSourceReviewed].
/// The registry never claims `technically-signed-off`: that status belongs
/// to a named reviewer acting on a documented citation, exactly like the
/// catalogue (Phase 02) and cannot be claimed from here.
library;

/// A numeric (or discrete) input to a calculator.
class CalcInputSpec {
  const CalcInputSpec({
    required this.key,
    required this.label,
    required this.dimension,
    required this.units,
    this.minValue,
    this.maxValue,
    this.required = true,
    this.selectOptions,
    this.hint,
    this.exampleValue,
    this.exampleUnit,
  });

  /// Stable key used by [CalculatorSpec.compute] in both the input map and
  /// in the saved-calculation record.
  final String key;

  final String label;

  /// Dimension id — see `calculation_units.dart` (e.g. 'length', 'torque').
  final String dimension;

  /// Selectable units, in display order (metric first).
  final List<String> units;

  /// Inclusive lower bound in *entered* units. Null means no lower bound.
  final double? minValue;

  /// Inclusive upper bound in *entered* units. Null means no upper bound.
  final double? maxValue;

  /// Whether a missing value is refused. Optional inputs are absent from the
  /// canonical map entirely; required inputs must be present.
  final bool required;

  /// Discrete options (e.g. ['open', 'crossed']). When set, the input is not
  /// numeric and no unit/bounds logic applies.
  final List<String>? selectOptions;

  /// Honest one-line hint shown under the field.
  final String? hint;

  /// A worked example. Never a default value — tapping "Use example" loads
  /// these; the fields stay empty otherwise.
  final double? exampleValue;
  final String? exampleUnit;
}

/// One result of a calculation.
class CalcOutputSpec {
  const CalcOutputSpec({
    required this.key,
    required this.label,
    required this.dimension,
    required this.units,
    this.primary = false,
    this.precisionHint,
  });

  final String key;
  final String label;
  final String dimension;
  final List<String> units;

  /// Whether this result is the calculator's headline — it gets a larger
  /// display treatment. Zero or more results are primary.
  final bool primary;

  /// Optional explicit decimal hint (e.g. '4'). Null → auto.
  final String? precisionHint;
}

/// An independent reference check for one calculator.
class CalcFixture {
  const CalcFixture({
    required this.name,
    required this.inputs,
    required this.expectedValues,
    required this.tolerance,
    required this.note,
    this.selects = const <String, String>{},
  });

  final String name;

  /// Inputs already converted to canonical SI (doubles).
  final Map<String, double> inputs;

  /// Select values (e.g. which mode) for mode-driven calculators.
  final Map<String, String> selects;

  /// Expected canonical outputs. Every key present is asserted against the
  /// engine result; keys absent are not asserted (a mode-driven calculator
  /// does not fill every output in every mode).
  final Map<String, double> expectedValues;

  /// Relative tolerance (fraction of the expected value).
  final double tolerance;

  /// Honest note about the fixture — its source, not a marketing claim.
  final String note;
}

/// The outcome of a compute call.
class CalcOutcome {
  const CalcOutcome({
    required this.values,
    this.warnings = const <String>[],
    this.notes = const <String>[],
  });

  /// Canonical SI result values (never the entered units).
  final Map<String, double> values;

  /// Honest, user-facing warnings that are true of this calculation (e.g.
  /// "idealised: no slip, no efficiency loss"), not decoration.
  final List<String> warnings;

  /// Neutral interpretations of the result (e.g. the inferred fit type).
  final List<String> notes;
}

/// A check that spans several inputs, which a single field bound cannot
/// express (e.g. "centre distance must exceed half the sum of the
/// diameters"). The UI evaluates every check after per-field validation and
/// shows the message when the predicate is false.
class CrossFieldCheck {
  const CrossFieldCheck({required this.message, required this.ok});

  final String message;
  final bool Function(Map<String, double> canonical, Map<String, String> selects) ok;
}

/// One calculator, fully specified.
class CalculatorSpec {
  CalculatorSpec({
    required this.id,
    required this.version,
    required this.title,
    required this.category,
    required this.description,
    required this.formulaText,
    required this.assumptions,
    required this.limitations,
    required this.sources,
    required this.diagram,
    required this.inputs,
    required this.outputs,
    required this.fixtures,
    required this.compute,
    this.crossFieldChecks = const <CrossFieldCheck>[],
  });

  /// Stable id — used in the registry, the history, and the URL.
  final String id;

  /// Formula version — recorded in saved calculations so a changed formula
  /// is distinguishable from an unchanged one (task §7).
  final String version;

  final String title;
  final String category;
  final String description;

  /// The equation as a line of honest text, shown in the result details.
  final String formulaText;

  final List<String> assumptions;
  final List<String> limitations;
  final List<String> sources;

  /// Key for the contextual diagram painter (see presentation).
  final String diagram;

  final List<CalcInputSpec> inputs;
  final List<CalcOutputSpec> outputs;
  final List<CalcFixture> fixtures;
  final List<CrossFieldCheck> crossFieldChecks;

  /// The pure engine. Receives canonical inputs (missing/optional inputs
  /// absent) and any select values, and returns canonical outputs.
  ///
  /// Throws nothing on invalid input — validation happens in the UI against
  /// entered values before this is called; the engine asserts its domain.
  final CalcOutcome Function(Map<String, double> canonical, Map<String, String> selects) compute;

  CalcInputSpec inputByKey(String key) =>
      inputs.firstWhere((CalcInputSpec i) => i.key == key,
          orElse: () => throw ArgumentError('unknown input $key for $id'));

  CalcOutputSpec outputByKey(String key) =>
      outputs.firstWhere((CalcOutputSpec o) => o.key == key,
          orElse: () => throw ArgumentError('unknown output $key for $id'));

}

/// The verification status for a source-reviewed calculator.
const String kVerificationSourceReviewed = 'source-reviewed';
