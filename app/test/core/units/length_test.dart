import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/length.dart';
import 'package:mwp_workshop/core/units/unit_result.dart';

void main() {
  group('Length exact conversions', () {
    test('1 inch is exactly 25.4 mm (task requirement)', () {
      final Length oneInch = Length.inches(1);
      expect(oneInch.inMillimetres, closeTo(25.4, 1e-12));
      // Both sides of the comparison are the same IEEE-754 product, so the
      // stronger exact assertion holds too.
      expect(oneInch.inMillimetres, 25.4);
    });

    test('inches(1) and millimetres(25.4) are equal Lengths', () {
      expect(Length.inches(1), Length.millimetres(25.4));
    });

    test('mm ↔ m round trip preserves value', () {
      final Length nominal = Length.millimetres(47);
      expect(Length.metres(nominal.metres).inMillimetres, 47.0);
    });

    test('thou is one thousandth of an inch', () {
      expect(Length.thou(1000).inInches, closeTo(1, 1e-12));
      expect(Length.inches(1).inThou, closeTo(1000, 1e-9));
    });

    test('centimetre factory and extractor are inverse', () {
      expect(Length.centimetres(12.5).inCentimetres, 12.5);
    });
  });

  group('Length arithmetic and ordering', () {
    test('addition and subtraction operate in canonical space', () {
      final Length sum = Length.millimetres(20) + Length.inches(1);
      expect(sum.inMillimetres, closeTo(45.4, 1e-12));
      expect(Length.millimetres(47) - Length.millimetres(20),
          Length.millimetres(27));
    });

    test('abs difference drives tolerant comparison', () {
      final Length delta = (Length.millimetres(47.03) -
              Length.millimetres(47))
          .abs();
      expect(delta.inMillimetres, closeTo(0.03, 1e-12));
    });

    test('compareTo orders smallest first', () {
      expect(Length.millimetres(14).compareTo(Length.millimetres(47)), -1);
    });
  });

  group('LengthUnit parsing', () {
    test('accepts the workshop symbols case-insensitively', () {
      expect(parseLengthUnit('mm').valueOrNull, LengthUnit.millimetre);
      expect(parseLengthUnit('MM').valueOrNull, LengthUnit.millimetre);
      expect(parseLengthUnit('In').valueOrNull, LengthUnit.inch);
      expect(parseLengthUnit('"').valueOrNull, LengthUnit.inch);
      expect(parseLengthUnit('thou').valueOrNull, LengthUnit.thou);
    });

    test('unknown unit is unknownUnit, never a silent default', () {
      final UnitResult<LengthUnit> result = parseLengthUnit('furlong');
      expect(result.errorOrNull, UnitErrorCode.unknownUnit);
    });

    test('empty input is empty, distinct from unknown', () {
      expect(parseLengthUnit('  ').errorOrNull, UnitErrorCode.empty);
    });
  });

  group('LengthTolerance', () {
    test('inclusive band admits the boundary value', () {
      final LengthTolerance t = LengthTolerance.plusMinus(Length.millimetres(0.05));
      expect(
        t.contains(
          nominal: Length.millimetres(47),
          actual: Length.millimetres(47.05),
        ),
        isTrue,
      );
      expect(
        t.contains(
          nominal: Length.millimetres(47),
          actual: Length.millimetres(46.95),
        ),
        isTrue,
      );
      expect(
        t.contains(
          nominal: Length.millimetres(47),
          actual: Length.millimetres(47.06),
        ),
        isFalse,
      );
    });

    test('zero-width and non-finite tolerance do not widen the band', () {
      final LengthTolerance exact =
          LengthTolerance.plusMinus(Length.millimetres(0));
      expect(exact.contains(nominal: Length.metres(1),
          actual: Length.metres(1.0000000001)), isFalse);
      final LengthTolerance invalid =
          LengthTolerance.plusMinus(Length.metres(double.infinity));
      expect(invalid.contains(nominal: Length.metres(1),
          actual: Length.metres(1)), isFalse);
    });

    test('NaN never counts as a match', () {
      final LengthTolerance t =
          LengthTolerance.plusMinus(Length.millimetres(0.05));
      expect(
        t.contains(
          nominal: Length.metres(double.nan),
          actual: Length.millimetres(47),
        ),
        isFalse,
      );
    });

    test('negative half-width is refused at construction', () {
      final UnitResult<LengthTolerance> result =
          LengthTolerance.tryCreate(Length.millimetres(-0.05));
      expect(result.errorOrNull, UnitErrorCode.negative);
    });

    test('non-finite half-width is refused', () {
      final UnitResult<LengthTolerance> result =
          LengthTolerance.tryCreate(Length.metres(double.infinity));
      expect(result.errorOrNull, UnitErrorCode.notFinite);
    });

    test('constructor normalises a negative input to its magnitude', () {
      final LengthTolerance t =
          LengthTolerance.plusMinus(Length.millimetres(-0.1));
      expect(t.halfWidth.inMillimetres, closeTo(0.1, 1e-12));
    });
  });

  group('inUnit round trip', () {
    for (final LengthUnit unit in LengthUnit.values) {
      test('inUnit(${unit.symbol}) round-trips a sample value', () {
        const double sample = 12.34;
        final Length length = Length.inUnit(sample, unit);
        expect(length.inUnit(unit), closeTo(sample, 1e-9));
      });
    }
  });
}
