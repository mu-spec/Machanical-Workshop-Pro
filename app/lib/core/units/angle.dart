/// Angle — thread angles (55° BSP, 60° metric/UN/NPT), taper angles.
///
/// **Canonical unit: the degree.** This is the one deliberate exception to
/// "canonical SI": the SI coherent unit is the radian, but every mechanical
/// drawing, thread standard and workshop conversation states angles in
/// degrees, and `60.0` stored as `π/3` would trade a readable, exactly
/// comparable value for one nobody ever types. The degree is an SI-accepted
/// unit; the conversion to radians is exact in both directions to double
/// precision for the angles that matter here (30, 45, 55, 60, 90).
///
/// Pure Dart, like the rest of `core/units`.
library;

import 'dart:math' as math;

import 'unit_result.dart';

/// A plane angle held in degrees.
class Angle {
  const Angle._(this.degrees);

  /// Degrees (canonical for this quantity).
  final double degrees;

  /// Degrees (canonical).
  factory Angle.degrees(double value) => Angle._(value);

  /// Radians → degrees (× 180/π).
  factory Angle.radians(double value) => Angle._(value * 180.0 / math.pi);

  double get inRadians => degrees * math.pi / 180.0;

  bool get isFinite => degrees.isFinite;
  bool get isNegative => degrees < 0;

  /// Absolute difference, for tolerant comparison.
  Angle abs() => Angle._(degrees.abs());

  int compareTo(Angle other) => degrees.compareTo(other.degrees);

  @override
  bool operator ==(Object other) => other is Angle && other.degrees == degrees;

  @override
  int get hashCode => degrees.hashCode;

  @override
  String toString() => 'Angle($degrees°)';
}

/// The units an angle can be entered or displayed in.
enum AngleUnit {
  degree('°', 'Degrees'),
  radian('rad', 'Radians');

  const AngleUnit(this.symbol, this.label);

  final String symbol;
  final String label;
}

/// Parses an angle unit symbol; unknown symbols are [UnitErrorCode.unknownUnit].
UnitResult<AngleUnit> parseAngleUnit(String raw) {
  final String symbol = raw.trim().toLowerCase();
  if (symbol.isEmpty) {
    return const UnitErr(UnitErrorCode.empty, detail: 'no unit given');
  }
  return switch (symbol) {
    '°' || 'deg' || 'degrees' || 'd' => const UnitOk(AngleUnit.degree),
    'rad' || 'radian' || 'radians' => const UnitOk(AngleUnit.radian),
    _ => const UnitErr(UnitErrorCode.unknownUnit, detail: 'unrecognised angle unit: $raw'),
  };
}
