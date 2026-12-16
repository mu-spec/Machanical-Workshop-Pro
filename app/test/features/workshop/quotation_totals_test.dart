/// The documented 8-step quotation calculation order, fractional
/// quantities, markup ≠ margin, and the never-sum-mismatched-currencies
/// rule. Every expectation is hand-computed from the design notes —
/// independent of the implementation it guards. Not executed in the
/// authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/workshop/domain/quotation_totals.dart';
import 'package:mwp_workshop/features/workshop/domain/money.dart';

QuotationLineInput _line({
  required String id,
  String currency = 'USD',
  int quantityMicros = 1000000,
  int unitPriceMinor = 0,
  int? unitCostMinor,
  int discountRatePpm = 0,
}) =>
    QuotationLineInput(
      id: id,
      currency: currency,
      quantityMicros: quantityMicros,
      unitPriceMinor: unitPriceMinor,
      unitCostMinor: unitCostMinor,
      discountRatePpm: discountRatePpm,
    );

void main() {
  group('calculation order (line discount → subtotal → quote discount → tax → overhead)', () {
    test('hand-computed fixture runs exactly through the documented steps', () {
      // Line A: 2 × $10.00 = $20.00, no discount, no cost.
      // Line B: 1.5 × $10.00 = $15.00, 10% line discount → $13.50.
      //   cost 5.00/unit × 1.5 = $7.50 (estimated).
      // Subtotal = 2000 + 1350 = 3350.
      // Quote discount 5% of 3350 = 167.5 → half-away → 168.
      // Taxable = 3350 − 168 = 3182.
      // Tax 10% of 3182 = 318.2 → 318.
      // Overhead 250. Total = 3182 + 318 + 250 = 3750.
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'a', unitPriceMinor: 1000, quantityMicros: 2000000),
          _line(
            id: 'b',
            unitPriceMinor: 1000,
            quantityMicros: 1500000,
            discountRatePpm: 100000,
            unitCostMinor: 500,
          ),
        ],
        config: const QuotationConfig(
          currency: 'USD',
          taxRatePpm: 100000,
          discountRatePpm: 50000,
          overheadMinor: 250,
        ),
      );

      expect(t.subtotalMinor, 3350);
      expect(t.quoteDiscountMinor, 168);
      expect(t.taxableMinor, 3182);
      expect(t.taxMinor, 318);
      expect(t.overheadMinor, 250);
      expect(t.totalMinor, 3750);
      expect(t.lineCount, 2);
    });

    test('cost side is separate and excludes uncosted lines', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'a', unitPriceMinor: 1000, unitCostMinor: 400),
          _line(id: 'b', unitPriceMinor: 1000), // no cost — not zero-cost
        ],
        config: const QuotationConfig(currency: 'USD'),
      );
      expect(t.estimatedCostMinor, 400);
      expect(t.costedLineCount, 1);
      expect(t.lineCount, 2);
      // Margin denominator = revenue, markup denominator = cost.
      expect(t.marginPpm, 600000); // (1000−400)/1000
      expect(t.computedMarkupPpm, 1500000); // (1000−400)/400
    });

    test('margin is null when revenue is not positive', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'a', unitPriceMinor: 0, unitCostMinor: 100),
        ],
        config: const QuotationConfig(currency: 'USD'),
      );
      expect(t.totalMinor, 0);
      expect(t.marginPpm, isNull);
      // Markup still computable from cost.
      expect(t.computedMarkupPpm, -1000000); // profit −100 / cost 100
    });

    test('stored markup is a separate input — markup ≠ margin', () {
      // 50% markup on cost 1000 → profit 500 → revenue 1500 →
      // margin = 500/1500 = 333,333.33… ppm → 333333 (half away).
      final int? margin = markupToMarginPpm(500000);
      expect(margin, 333333);
      expect(margin, isNot(500000));
    });
  });

  group('currency mismatches', () {
    test('a foreign-currency line is reported and never summed', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'usd-1', unitPriceMinor: 1000),
          _line(id: 'eur-1', currency: 'EUR', unitPriceMinor: 99900),
        ],
        config: const QuotationConfig(currency: 'USD'),
      );
      expect(t.subtotalMinor, 1000, reason: 'EUR line must not be added');
      expect(t.hasCurrencyMismatch, isTrue);
      expect(t.currencyMismatches, <String>['eur-1']);
      expect(t.totalMinor, 1000);
    });

    test('case-insensitive currency codes still match', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'a', currency: 'usd', unitPriceMinor: 500),
        ],
        config: const QuotationConfig(currency: 'USD'),
      );
      expect(t.hasCurrencyMismatch, isFalse);
      expect(t.subtotalMinor, 500);
    });
  });

  group('zero and negative edge cases', () {
    test('an empty line list produces zero totals, not an error', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[],
        config: const QuotationConfig(currency: 'USD'),
      );
      expect(t.totalMinor, 0);
      expect(t.marginPpm, isNull);
      expect(t.hasCurrencyMismatch, isFalse);
    });

    test('overhead lands after tax and is never discounted', () {
      final QuotationTotals t = computeQuotationTotals(
        lines: <QuotationLineInput>[
          _line(id: 'a', unitPriceMinor: 1000),
        ],
        config: const QuotationConfig(
          currency: 'USD',
          taxRatePpm: 100000,
          discountRatePpm: 0,
          overheadMinor: 999,
        ),
      );
      expect(t.taxMinor, 100); // 10% of 1000
      expect(t.totalMinor, 1000 + 100 + 999);
    });
  });
}
