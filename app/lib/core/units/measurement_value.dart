/// The measurement contract from `architecture.md` §5.3, as a Dart type:
///
/// > Every business table that stores a measurement carries three columns:
/// > `value_si REAL` (canonical), `value_entered REAL`, `unit_entered TEXT`.
///
/// [MeasurementValue] is the in-memory twin of those three columns. A form
/// produces one when the user commits an entry; the repository writes all
/// three; a detail screen reads them back and renders `value_entered`
/// + `unit_entered` — never `value_si`, because 0.02 metres is not what the
/// mechanic typed or expects to read.
///
/// The pair is also what makes "units change → raw data does not": switching
/// the display preference converts at render time only. Nothing rewrites
/// `value_entered`/`unit_entered` for an existing record.
///
/// Pure Dart.
library;

import 'length.dart';
import 'display_rounding.dart';
import 'unit_result.dart';

/// One measurement as entered, plus its canonical form.
class MeasurementValue {
  const MeasurementValue({
    required this.valueSi,
    required this.valueEntered,
    required this.unitEntered,
  });

  /// Canonical SI (metres for length — see [Length]).
  final double valueSi;

  /// Exactly what the user typed (or the last committed edit).
  final double valueEntered;

  /// The unit symbol as entered/displayed (`mm`, `in`, …). Stored verbatim;
  /// the domain enum is the only thing that *produces* legal symbols, and the
  /// schema's CHECK-style validation happens at the repository boundary.
  final String unitEntered;

  /// Builds the triple from an entered value + unit, converting to SI with
  /// the unit's exact factor.
  ///
  /// Returns [UnitErrorCode.notFinite] for NaN/∞ — a non-finite measurement
  /// must never reach storage (`value_si` would poison every later
  /// comparison).
  static UnitResult<MeasurementValue> ofLength({
    required double valueEntered,
    required LengthUnit unit,
  }) {
    if (!valueEntered.isFinite) {
      return const UnitErr(UnitErrorCode.notFinite);
    }
    final Length length = Length.inUnit(valueEntered, unit);
    if (!length.isFinite) {
      return const UnitErr(UnitErrorCode.notFinite,
          detail: 'conversion produced a non-finite SI value');
    }
    return UnitOk(MeasurementValue(
      valueSi: length.metres,
      valueEntered: valueEntered,
      unitEntered: unit.symbol,
    ));
  }

  /// Rebuilds a [Length] from the canonical column.
  Length get asLength => Length.metres(valueSi);

  /// The displayed form: the entered value in the entered unit, rounded only
  /// where the display boundary is (see `display_rounding.dart`).
  String display({int? decimals}) {
    final int places = decimals ?? defaultDecimalsForSymbol(unitEntered);
    return '${formatDecimal(valueEntered, decimals: places)} $unitEntered';
  }

  @override
  bool operator ==(Object other) =>
      other is MeasurementValue &&
      other.valueSi == valueSi &&
      other.valueEntered == valueEntered &&
      other.unitEntered == unitEntered;

  @override
  int get hashCode => Object.hash(valueSi, valueEntered, unitEntered);

  @override
  String toString() => 'MeasurementValue($valueEntered $unitEntered, si=$valueSi)';
}

/// Sensible workshop decimals per unit symbol — used when a caller does not
/// state precision explicitly. `0.05 mm` tolerance work needs two decimals in
/// mm; inch work needs four to show thou-level values. Trailing zeros are
/// trimmed by [formatDecimal], so a whole millimetre still reads `20`.
int defaultDecimalsForSymbol(String unitSymbol) => switch (unitSymbol) {
      'mm' || 'millimeter' || 'millimetre' => 2,
      'cm' || 'centimeter' || 'centimetre' => 3,
      'm' || 'meter' || 'metre' => 4,
      'in' || 'inch' || 'inches' || '"' => 4,
      'thou' || 'mil' || 'mils' => 1,
      '°' || 'deg' || 'degrees' => 2,
      'N' || 'kN' || 'lbf' => 2,
      'kg' || 'g' || 'lb' || 'oz' => 3,
      'Pa' || 'kPa' || 'MPa' || 'bar' || 'psi' => 3,
      _ => 2,
    };
