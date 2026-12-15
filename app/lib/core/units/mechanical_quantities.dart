/// Mass, force and pressure — the quantities that must never be confused.
///
/// The task requires "appropriate distinctions between mass, force, pressure
/// and other physical quantities". The way this codebase honours that is by
/// making the confusion *unrepresentable*: there is no generic "Number"
/// quantity. A bearing dynamic load rating is a [Force]; a tensile strength
/// is a [Pressure]; a crate weight is a [Mass]. Passing one where the other
/// belongs is a type error, not a unit-conversion bug.
///
/// Canonical units (SI base/coherent):
///   * mass     → kilogram
///   * force    → newton
///   * pressure → pascal (N/m²)
///
/// Exact conversions: 1 lbf = 4.4482216152605 N (definition),
/// 1 lb  = 0.45359237 kg (definition), 1 bar = 100 000 Pa (exact),
/// 1 psi = 6894.757293168361 Pa (derived from lbf/in² with the exact factors).
///
/// Pure Dart.
library;

import 'unit_result.dart';

// ── Mass ────────────────────────────────────────────────────────────────────

/// Mass in kilograms (canonical). Weight-vs-mass is not modelled here: a
/// scale reading is a mass, and any force derived from it belongs to a later
/// phase's calculation with its own explicit formula.
class Mass {
  const Mass._(this.kilograms);

  final double kilograms;

  factory Mass.kilograms(double value) => Mass._(value);
  factory Mass.grams(double value) => Mass._(value / 1000.0);

  /// Pounds (avoirdupois). Exact: × 0.45359237.
  factory Mass.pounds(double value) => Mass._(value * 0.45359237);

  /// Ounces (avoirdupois). Exact: × 0.028349523125 (= lb/16).
  factory Mass.ounces(double value) => Mass._(value * 0.028349523125);

  factory Mass.inUnit(double value, MassUnit unit) => switch (unit) {
        MassUnit.kilogram => Mass.kilograms(value),
        MassUnit.gram => Mass.grams(value),
        MassUnit.pound => Mass.pounds(value),
        MassUnit.ounce => Mass.ounces(value),
      };

  double get inKilograms => kilograms;
  double get inGrams => kilograms * 1000.0;
  double get inPounds => kilograms / 0.45359237;
  double get inOunces => inPounds * 16.0;

  double inUnit(MassUnit unit) => switch (unit) {
        MassUnit.kilogram => inKilograms,
        MassUnit.gram => inGrams,
        MassUnit.pound => inPounds,
        MassUnit.ounce => inOunces,
      };

  bool get isFinite => kilograms.isFinite;
  bool get isNegative => kilograms < 0;

  @override
  bool operator ==(Object other) => other is Mass && other.kilograms == kilograms;

  @override
  int get hashCode => kilograms.hashCode;

  @override
  String toString() => 'Mass($kilograms kg)';
}

enum MassUnit {
  kilogram('kg', 'Kilograms'),
  gram('g', 'Grams'),
  pound('lb', 'Pounds'),
  ounce('oz', 'Ounces');

  const MassUnit(this.symbol, this.label);

  final String symbol;
  final String label;
}

UnitResult<MassUnit> parseMassUnit(String raw) {
  final String symbol = raw.trim().toLowerCase();
  if (symbol.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'no unit given');
  }
  return switch (symbol) {
    'kg' || 'kgs' || 'kilogram' || 'kilograms' => const UnitOk(MassUnit.kilogram),
    'g' || 'gs' || 'gram' || 'grams' => const UnitOk(MassUnit.gram),
    'lb' || 'lbs' || 'pound' || 'pounds' => const UnitOk(MassUnit.pound),
    'oz' || 'ounce' || 'ounces' => const UnitOk(MassUnit.ounce),
    _ => const UnitErr(UnitErrorCode.unknownUnit, detail: 'unrecognised mass unit: $raw'),
  };
}

// ── Force ───────────────────────────────────────────────────────────────────

/// Force in newtons (canonical). Bearing basic dynamic load ratings `C` are
/// forces (kN); anything that would let a caller pass a mass here does not
/// exist — the type *is* the distinction.
class Force {
  const Force._(this.newtons);

  final double newtons;

  factory Force.newtons(double value) => Force._(value);
  factory Force.kilonewtons(double value) => Force._(value * 1000.0);

  /// Pounds-force. Exact: × 4.4482216152605 (lbf defined via lb & gₙ).
  factory Force.poundsForce(double value) =>
      Force._(value * 4.4482216152605);

  factory Force.inUnit(double value, ForceUnit unit) => switch (unit) {
        ForceUnit.newton => Force.newtons(value),
        ForceUnit.kilonewton => Force.kilonewtons(value),
        ForceUnit.poundForce => Force.poundsForce(value),
      };

  double get inNewtons => newtons;
  double get inKilonewtons => newtons / 1000.0;
  double get inPoundsForce => newtons / 4.4482216152605;

  double inUnit(ForceUnit unit) => switch (unit) {
        ForceUnit.newton => inNewtons,
        ForceUnit.kilonewton => inKilonewtons,
        ForceUnit.poundForce => inPoundsForce,
      };

  bool get isFinite => newtons.isFinite;
  bool get isNegative => newtons < 0;

  @override
  bool operator ==(Object other) => other is Force && other.newtons == newtons;

  @override
  int get hashCode => newtons.hashCode;

  @override
  String toString() => 'Force($newtons N)';
}

enum ForceUnit {
  newton('N', 'Newtons'),
  kilonewton('kN', 'Kilonewtons'),
  poundForce('lbf', 'Pounds-force');

  const ForceUnit(this.symbol, this.label);

  final String symbol;
  final String label;
}

UnitResult<ForceUnit> parseForceUnit(String raw) {
  final String symbol = raw.trim().toLowerCase();
  if (symbol.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'no unit given');
  }
  return switch (symbol) {
    'n' || 'newton' || 'newtons' => const UnitOk(ForceUnit.newton),
    'kn' || 'kilonewton' || 'kilonewtons' => const UnitOk(ForceUnit.kilonewton),
    'lbf' || 'pound-force' || 'pounds-force' => const UnitOk(ForceUnit.poundForce),
    _ => const UnitErr(UnitErrorCode.unknownUnit, detail: 'unrecognised force unit: $raw'),
  };
}

// ── Pressure ────────────────────────────────────────────────────────────────

/// Pressure in pascals (canonical). Yield/tensile strengths (MPa), tyre and
/// hydraulic pressures (bar, psi) are pressures — never forces, never masses.
class Pressure {
  const Pressure._(this.pascals);

  final double pascals;

  factory Pressure.pascals(double value) => Pressure._(value);
  factory Pressure.kilopascals(double value) => Pressure._(value * 1000.0);
  factory Pressure.megapascals(double value) => Pressure._(value * 1e6);

  /// Bar. Exact: × 100 000.
  factory Pressure.bar(double value) => Pressure._(value * 100000.0);

  /// PSI, derived from the exact lbf and inch definitions:
  /// 4.4482216152605 / (0.0254²) = 6894.757293168361…
  factory Pressure.psi(double value) =>
      Pressure._(value * 6894.757293168361);

  factory Pressure.inUnit(double value, PressureUnit unit) => switch (unit) {
        PressureUnit.pascal => Pressure.pascals(value),
        PressureUnit.kilopascal => Pressure.kilopascals(value),
        PressureUnit.megapascal => Pressure.megapascals(value),
        PressureUnit.bar => Pressure.bar(value),
        PressureUnit.psi => Pressure.psi(value),
      };

  double get inPascals => pascals;
  double get inKilopascals => pascals / 1000.0;
  double get inMegapascals => pascals / 1e6;
  double get inBar => pascals / 100000.0;
  double get inPsi => pascals / 6894.757293168361;

  double inUnit(PressureUnit unit) => switch (unit) {
        PressureUnit.pascal => inPascals,
        PressureUnit.kilopascal => inKilopascals,
        PressureUnit.megapascal => inMegapascals,
        PressureUnit.bar => inBar,
        PressureUnit.psi => inPsi,
      };

  bool get isFinite => pascals.isFinite;
  bool get isNegative => pascals < 0;

  @override
  bool operator ==(Object other) =>
      other is Pressure && other.pascals == pascals;

  @override
  int get hashCode => pascals.hashCode;

  @override
  String toString() => 'Pressure($pascals Pa)';
}

enum PressureUnit {
  pascal('Pa', 'Pascals'),
  kilopascal('kPa', 'Kilopascals'),
  megapascal('MPa', 'Megapascals'),
  bar('bar', 'Bar'),
  psi('psi', 'PSI');

  const PressureUnit(this.symbol, this.label);

  final String symbol;
  final String label;
}

UnitResult<PressureUnit> parsePressureUnit(String raw) {
  final String symbol = raw.trim().toLowerCase();
  if (symbol.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'no unit given');
  }
  return switch (symbol) {
    'pa' || 'pascal' || 'pascals' => const UnitOk(PressureUnit.pascal),
    'kpa' || 'kilopascal' || 'kilopascals' => const UnitOk(PressureUnit.kilopascal),
    'mpa' || 'megapascal' || 'megapascals' => const UnitOk(PressureUnit.megapascal),
    'bar' || 'bars' => const UnitOk(PressureUnit.bar),
    'psi' || 'lbf/in2' => const UnitOk(PressureUnit.psi),
    _ => const UnitErr(UnitErrorCode.unknownUnit, detail: 'unrecognised pressure unit: $raw'),
  };
}
