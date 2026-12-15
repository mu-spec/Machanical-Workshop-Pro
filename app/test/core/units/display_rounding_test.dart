import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/core/units/display_rounding.dart';

void main() {
  group('roundHalfUp', () {
    test('rounds half away from zero at the boundary', () {
      expect(roundHalfUp(0.125, 2), 0.13);
      expect(roundHalfUp(-0.125, 2), -0.13);
      expect(roundHalfUp(0.124, 2), 0.12);
    });

    test('never truncates', () {
      expect(roundHalfUp(46.999, 2), 47.0);
      expect(roundHalfUp(1.999, 0), 2.0);
    });

    test('non-finite input passes through unchanged', () {
      expect(roundHalfUp(double.nan, 2).isNaN, isTrue);
      expect(roundHalfUp(double.infinity, 2), double.infinity);
    });
  });

  group('formatDecimal', () {
    test('trims trailing zeros and dangling separators', () {
      expect(formatDecimal(20.0), '20');
      expect(formatDecimal(0.5, decimals: 4), '0.5');
      expect(formatDecimal(47.0, decimals: 4), '47');
    });

    test('keeps significant decimals', () {
      expect(formatDecimal(0.05), '0.05');
      expect(formatDecimal(14.001, decimals: 3), '14.001');
    });

    test('rounds before printing (46.999 → 47 at 2 dp)', () {
      expect(formatDecimal(46.999, decimals: 2), '47');
    });

    test('normalises negative zero', () {
      expect(formatDecimal(-0.001, decimals: 2), '0');
    });

    test('locale separator substitution', () {
      expect(formatDecimal(0.05, decimalSeparator: ','), '0,05');
      expect(formatDecimal(47.5, decimals: 1, decimalSeparator: ','), '47,5');
    });

    test('NaN renders as NaN for the caller to map, never as 0', () {
      expect(formatDecimal(double.nan), 'NaN');
    });

    test('infinities render as symbols, never as numbers', () {
      expect(formatDecimal(double.infinity), '∞');
      expect(formatDecimal(double.negativeInfinity), '-∞');
    });
  });

  group('formatTolerance', () {
    test('renders the drawing convention ±value unit', () {
      expect(formatTolerance(0.05, 'mm'), '±0.05 mm');
      expect(formatTolerance(0.1, 'in', decimals: 3), '±0.1 in');
    });
  });
}
