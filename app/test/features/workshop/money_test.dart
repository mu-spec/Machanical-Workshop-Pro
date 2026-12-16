/// Phase 06 money engine: exact integer minor units, per-currency
/// precision, half-away-from-zero rounding through BigInt, and the
/// mismatched-currency refusal. Not executed in the authoring workspace
/// (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/workshop/domain/money.dart';

void main() {
  group('divRoundAway', () {
    test('rounds halves away from zero, both signs', () {
      expect(divRoundAway(BigInt.from(5), BigInt.from(2)), BigInt.from(3));
      expect(divRoundAway(BigInt.from(-5), BigInt.from(2)), BigInt.from(-3));
      expect(divRoundAway(BigInt.from(4), BigInt.from(2)), BigInt.from(2));
      expect(divRoundAway(BigInt.from(1), BigInt.from(3)), BigInt.from(0));
      expect(divRoundAway(BigInt.from(2), BigInt.from(3)), BigInt.from(1));
    });
  });

  group('Money.parse', () {
    test('parses exact decimals without floating point', () {
      expect(Money.parse('12.34', 'USD').minor, 1234);
      expect(Money.parse('-5', 'USD').minor, -500);
      expect(Money.parse('.5', 'USD').minor, 50);
      expect(Money.parse('0', 'USD').minor, 0);
    });

    test('refuses more decimals than the currency has', () {
      expect(
        () => Money.parse('12.345', 'USD'),
        throwsA(isA<MoneyException>()),
      );
      // JPY has zero minor units — even one decimal is refused.
      expect(
        () => Money.parse('100.5', 'JPY'),
        throwsA(isA<MoneyException>()),
      );
      // KWD has three.
      expect(Money.parse('1.234', 'KWD').minor, 1234);
      expect(
        () => Money.parse('1.2345', 'KWD'),
        throwsA(isA<MoneyException>()),
      );
    });

    test('refuses empty and malformed input', () {
      expect(() => Money.parse('', 'USD'), throwsA(isA<MoneyException>()));
      expect(() => Money.parse('abc', 'USD'), throwsA(isA<MoneyException>()));
      expect(() => Money.parse('1.2.3', 'USD'),
          throwsA(isA<MoneyException>()));
    });
  });

  group('Money.format', () {
    test('per-currency precision and grouping', () {
      expect(Money(1234, 'USD').format(), '12.34');
      expect(Money(1234567, 'USD').format(), '12,345.67');
      expect(Money(1234, 'JPY').format(), '1,234');
      expect(Money(1234, 'KWD').format(), '1.234');
      expect(Money(-50, 'USD').format(), '-0.50');
    });
  });

  group('arithmetic', () {
    test('mismatched currencies never combine', () {
      expect(
        () => Money(100, 'USD') + Money(100, 'EUR'),
        throwsA(isA<MoneyException>()),
      );
      expect(
        () => Money(100, 'USD') - Money(100, 'EUR'),
        throwsA(isA<MoneyException>()),
      );
    });

    test('scaleByMicros is exact and rounds half away from zero', () {
      // 3 × $12.50 = $37.50
      expect(Money(1250, 'USD').scaleByMicros(3000000).minor, 3750);
      // 0.5 × $10.00 = $5.00
      expect(Money(1000, 'USD').scaleByMicros(500000).minor, 500);
      // 1.005 × $1.00 = $1.005 → rounds to $1.01 at USD precision? No —
      // scaleByMicros works in minor units: 100 × 1005000 / 1e6 = 100.5
      // → half away from zero → 101.
      expect(Money(100, 'USD').scaleByMicros(1005000).minor, 101);
      // Negative quantity rounds away too.
      expect(Money(100, 'USD').scaleByMicros(-1005000).minor, -101);
    });

    test('large products do not overflow (BigInt path)', () {
      final Money big = Money(9223372036854775807 ~/ 1000, 'USD');
      final Money scaled = big.scaleByMicros(2000000);
      expect(scaled.minor, greaterThan(big.minor));
    });

    test('percentOf applies ppm exactly', () {
      // 15% of $10.00 = $1.50
      expect(Money(1000, 'USD').percentOf(150000).minor, 150);
      // 7.25% of $200.00 = $14.50
      expect(Money(20000, 'USD').percentOf(72500).minor, 1450);
      // Half-away: 50% of $0.01 = $0.005 → $0.01
      expect(Money(1, 'USD').percentOf(500000).minor, 1);
    });
  });

  group('quantity formatting', () {
    test('micros format exactly with trailing-zero trimming', () {
      expect(formatQuantityMicros(1000000), '1');
      expect(formatQuantityMicros(1500000), '1.5');
      expect(formatQuantityMicros(125000), '0.125');
      expect(formatQuantityMicros(0), '0');
      expect(formatQuantityMicros(-2000000), '-2');
    });
  });
}
