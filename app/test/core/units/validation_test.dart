import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/length.dart';
import 'package:mwp_workshop/core/units/unit_result.dart';
import 'package:mwp_workshop/core/units/validation.dart';

void main() {
  group('validateEnteredLength', () {
    test('accepts a normal positive dimension and returns canonical length',
        () {
      final UnitResult<Length> result = validateEnteredLength(
        field: 'bore',
        entered: 20,
        unit: LengthUnit.millimetre,
      );
      expect(result.valueOrNull, Length.millimetres(20));
    });

    test('rejects negative dimensions as negative', () {
      expect(
        validateEnteredLength(
                field: 'width', entered: -1, unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.negative,
      );
    });

    test('rejects zero as nonPositive unless allowZero', () {
      expect(
        validateEnteredLength(
                field: 'width', entered: 0, unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.nonPositive,
      );
      expect(
        validateEnteredLength(
          field: 'clearance',
          entered: 0,
          unit: LengthUnit.millimetre,
          allowZero: true,
        ).valueOrNull,
        Length.millimetres(0),
      );
    });

    test('rejects NaN and infinity as notFinite', () {
      expect(
        validateEnteredLength(
                field: 'bore',
                entered: double.nan,
                unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.notFinite,
      );
      expect(
        validateEnteredLength(
                field: 'bore',
                entered: double.infinity,
                unit: LengthUnit.millimetre)
            .errorOrNull,
        UnitErrorCode.notFinite,
      );
    });

    test('negative values allowed only when the field says so', () {
      final UnitResult<Length> tolerance = validateEnteredLength(
        field: 'tolerance',
        entered: -0.05,
        unit: LengthUnit.millimetre,
        allowNegative: true,
      );
      expect(tolerance.valueOrNull, Length.millimetres(-0.05));
    });
  });

  group('validateOuterExceedsBore', () {
    test('coherent pair yields no issue', () {
      expect(
        validateOuterExceedsBore(
          boreField: 'bore',
          bore: Length.millimetres(20),
          outerField: 'outer',
          outer: Length.millimetres(47),
        ),
        isNull,
      );
    });

    test('outer == bore is implausible', () {
      final ValidationIssue? issue = validateOuterExceedsBore(
        boreField: 'bore',
        bore: Length.millimetres(20),
        outerField: 'outer',
        outer: Length.millimetres(20),
      );
      expect(issue, isNotNull);
      expect(issue!.code, ValidationCode.implausible);
      expect(issue.field, 'outer');
    });

    test('outer < bore is implausible', () {
      final ValidationIssue? issue = validateOuterExceedsBore(
        boreField: 'bore',
        bore: Length.millimetres(47),
        outerField: 'outer',
        outer: Length.millimetres(20),
      );
      expect(issue?.code, ValidationCode.implausible);
    });

    test('missing side is left to the per-field checks', () {
      expect(
        validateOuterExceedsBore(
          boreField: 'bore',
          bore: null,
          outerField: 'outer',
          outer: Length.millimetres(47),
        ),
        isNull,
      );
    });
  });

  group('validatePlausibleLength', () {
    test('ordinary workshop sizes pass', () {
      expect(validatePlausibleLength('bore', Length.millimetres(20)), isNull);
      expect(validatePlausibleLength('bore', Length.millimetres(0.05)), isNull);
      expect(validatePlausibleLength('bore', Length.metres(5)), isNull);
    });

    test('below one micrometre is outOfRange', () {
      final ValidationIssue? issue =
          validatePlausibleLength('bore', Length.millimetres(0.0001));
      expect(issue?.code, ValidationCode.outOfRange);
    });

    test('above ten metres is outOfRange', () {
      final ValidationIssue? issue =
          validatePlausibleLength('bore', Length.metres(11));
      expect(issue?.code, ValidationCode.outOfRange);
    });

    test('null and non-finite are left to other checks (no double report)',
        () {
      expect(validatePlausibleLength('bore', null), isNull);
      expect(
        validatePlausibleLength('bore', Length.metres(double.nan)),
        isNull,
      );
    });
  });

  group('ValidationIssue equality', () {
    test('same field + code are equal regardless of message', () {
      const ValidationIssue a = ValidationIssue(
        field: 'bore',
        code: ValidationCode.missing,
        message: 'first wording',
      );
      const ValidationIssue b = ValidationIssue(
        field: 'bore',
        code: ValidationCode.missing,
        message: 'different wording',
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });
  });
}
