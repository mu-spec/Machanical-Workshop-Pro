import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/decimal_input.dart';
import 'package:mwp_workshop/core/units/unit_result.dart';

void main() {
  group('parseDecimal — ordinary entry', () {
    test('parses a plain decimal point', () {
      expect(parseDecimal('0.05').valueOrNull, 0.05);
      expect(parseDecimal('47').valueOrNull, 47.0);
    });

    test('parses a comma decimal separator (locale entry)', () {
      expect(parseDecimal('0,05').valueOrNull, 0.05);
      expect(parseDecimal('47,5').valueOrNull, 47.5);
    });

    test('accepts surrounding whitespace and a leading plus', () {
      expect(parseDecimal('  14  ').valueOrNull, 14.0);
      expect(parseDecimal('+14').valueOrNull, 14.0);
    });

    test('accepts a leading minus (domain rules decide later)', () {
      expect(parseDecimal('-3').valueOrNull, -3.0);
    });

    test('accepts exponent form but keeps it finite-checked', () {
      expect(parseDecimal('1e3').valueOrNull, 1000.0);
      expect(parseDecimal('1e999').errorOrNull, UnitErrorCode.notFinite);
    });
  });

  group('parseDecimal — honest failures', () {
    test('empty is empty, not notANumber', () {
      expect(parseDecimal('').errorOrNull, UnitErrorCode.empty);
      expect(parseDecimal('   ').errorOrNull, UnitErrorCode.empty);
    });

    test('letters are notANumber', () {
      expect(parseDecimal('abc').errorOrNull, UnitErrorCode.notANumber);
      expect(parseDecimal('20mm').errorOrNull, UnitErrorCode.notANumber);
    });

    test('two separators are ambiguous and rejected', () {
      // Thousands grouping must never be guessed: 1,234 could be 1234 or
      // 1.234 depending on locale, and guessing fabricates a dimension.
      expect(parseDecimal('1,234').errorOrNull, UnitErrorCode.notANumber);
      expect(parseDecimal('1.234.567').errorOrNull, UnitErrorCode.notANumber);
      expect(parseDecimal('1,234.5').errorOrNull, UnitErrorCode.notANumber);
    });

    test('NaN and Infinity literals are rejected, never propagated', () {
      expect(parseDecimal('NaN').errorOrNull, UnitErrorCode.notANumber);
      expect(parseDecimal('Infinity').errorOrNull, UnitErrorCode.notANumber);
      expect(parseDecimal('-inf').errorOrNull, UnitErrorCode.notANumber);
    });

    test('detail strings stay developer-facing, code is the UI switch', () {
      final UnitResult<double> result = parseDecimal('20mm');
      expect(result.errorOrNull, UnitErrorCode.notANumber);
      expect((result as UnitErr<double>).detail, isNotEmpty);
    });
  });

  group('formatForEditing', () {
    test('round-trips through parseDecimal', () {
      const double value = 0.05;
      expect(parseDecimal(formatForEditing(value)).valueOrNull, value);
    });

    test('uses the locale separator on display', () {
      expect(formatForEditing(47.5, localeDecimalSeparator: ','), '47,5');
    });

    test('trims trailing zeros so 20.000 edits back as 20', () {
      expect(formatForEditing(20.0, decimals: 3), '20');
    });

    test('non-finite formats to empty (never a fake number)', () {
      expect(formatForEditing(double.nan), '');
      expect(formatForEditing(double.infinity), '');
    });
  });
}
