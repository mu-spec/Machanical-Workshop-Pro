import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/length.dart';
import 'package:mwp_workshop/core/units/measurement_value.dart';
import 'package:mwp_workshop/core/units/unit_result.dart';

void main() {
  group('MeasurementValue.ofLength', () {
    test('stores the triple: si, entered, unit', () {
      final UnitResult<MeasurementValue> result = MeasurementValue.ofLength(
        valueEntered: 20,
        unit: LengthUnit.millimetre,
      );
      final MeasurementValue value = result.valueOrNull!;
      expect(value.valueEntered, 20);
      expect(value.unitEntered, 'mm');
      expect(value.valueSi, closeTo(0.02, 1e-15));
    });

    test('imperial entry keeps the typed value verbatim', () {
      final MeasurementValue value = MeasurementValue.ofLength(
        valueEntered: 1,
        unit: LengthUnit.inch,
      ).valueOrNull!;
      expect(value.valueEntered, 1, reason: 'the typed number is preserved');
      expect(value.unitEntered, 'in');
      expect(value.valueSi, 0.0254, reason: 'exact SI conversion');
    });

    test('NaN entry is refused — never stored', () {
      expect(
        MeasurementValue.ofLength(valueEntered: double.nan, unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.notFinite,
      );
      expect(
        MeasurementValue.ofLength(
                valueEntered: double.infinity, unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.notFinite,
      );
    });

    test('asLength rebuilds the canonical quantity', () {
      final MeasurementValue value = MeasurementValue.ofLength(
        valueEntered: 47,
        unit: LengthUnit.millimetre,
      ).valueOrNull!;
      expect(value.asLength, Length.millimetres(47));
    });
  });

  group('display', () {
    test('shows entered value + entered unit, not the SI value', () {
      final MeasurementValue value = MeasurementValue.ofLength(
        valueEntered: 20,
        unit: LengthUnit.millimetre,
      ).valueOrNull!;
      expect(value.display(), '20 mm');
      expect(value.display(), isNot(contains('0.02')));
    });

    test('imperial display keeps inches', () {
      final MeasurementValue value = MeasurementValue.ofLength(
        valueEntered: 1,
        unit: LengthUnit.inch,
      ).valueOrNull!;
      expect(value.display(), '1 in');
    });

    test('explicit decimals override the per-unit default', () {
      final MeasurementValue value = MeasurementValue.ofLength(
        valueEntered: 0.05,
        unit: LengthUnit.millimetre,
      ).valueOrNull!;
      expect(value.display(decimals: 3), '0.05 mm');
    });
  });

  group('defaults', () {
    test('mm shows two decimals worth of precision by default', () {
      expect(defaultDecimalsForSymbol('mm'), 2);
      expect(defaultDecimalsForSymbol('in'), 4);
      expect(defaultDecimalsForSymbol('unknown-symbol'), 2);
    });
  });
}
