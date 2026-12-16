/// Quotation arithmetic: the single, documented calculation order used by the
/// builder, the preview, the PDF and the tests. Pure functions over integers —
/// no DB, no widgets — so the same code answers "what does this quote total?"
/// everywhere and the fixtures can pin every rounding step.
///
/// **Order (each rounding is half away from zero, at that step only):**
///
/// 1. `lineGross    = round(qtyMicros × unitPriceMinor / 1e6)`
/// 2. `lineDiscount = round(lineGross × lineDiscountPpm / 1e6)`
/// 3. `lineNet      = lineGross − lineDiscount`
/// 4. `subtotal     = Σ lineNet`
/// 5. `quoteDiscount = round(subtotal × quoteDiscountPpm / 1e6)`
/// 6. `taxable      = subtotal − quoteDiscount`
/// 7. `tax          = round(taxable × taxRatePpm / 1e6)`
/// 8. `total        = taxable + tax + overheadMinor`
///
/// The cost side never mixes with prices: `estimatedCost = Σ round(qty ×
/// unitCost / 1e6)` (no price discounts applied to cost), `grossProfit =
/// total − estimatedCost`, `marginPpm = grossProfit / total` (revenue
/// denominator) and `markupPpm = grossProfit / estimatedCost` (cost
/// denominator). Markup ≠ margin by construction; zero denominators yield
/// null, never a fabricated percentage.
///
/// Lines whose currency differs from the quote's currency are *validation
/// errors* — they are excluded from every sum here and reported by
/// [QuotationTotals.currencyMismatches]. Nothing is ever converted silently.
library;

import 'money.dart';

/// One input line. All fields are integers in exact scales (see money.dart).
class QuotationLineInput {
  const QuotationLineInput({
    required this.id,
    required this.currency,
    required this.quantityMicros,
    required this.unitPriceMinor,
    this.unitCostMinor,
    this.discountRatePpm = 0,
  });

  final String id;
  final String currency;
  final int quantityMicros;
  final int unitPriceMinor;

  /// Estimated cost per unit in minor units; null = cost unknown (excluded
  /// from cost totals rather than assumed to be zero).
  final int? unitCostMinor;
  final int discountRatePpm;
}

/// Quote-level configuration.
class QuotationConfig {
  const QuotationConfig({
    required this.currency,
    this.taxRatePpm = 0,
    this.discountRatePpm = 0,
    this.overheadMinor = 0,
  });

  final String currency;
  final int taxRatePpm;
  final int discountRatePpm;

  /// Fixed overhead added after tax, in minor units (m53's "Overhead —
  /// currency" field is a money amount, not a rate).
  final int overheadMinor;
}

/// Result of the full calculation. Every field is exact.
class QuotationTotals {
  const QuotationTotals({
    required this.currency,
    required this.subtotalMinor,
    required this.quoteDiscountMinor,
    required this.taxableMinor,
    required this.taxMinor,
    required this.overheadMinor,
    required this.totalMinor,
    required this.estimatedCostMinor,
    required this.lineCount,
    required this.costedLineCount,
    required this.currencyMismatches,
  });

  final String currency;
  final int subtotalMinor;
  final int quoteDiscountMinor;
  final int taxableMinor;
  final int taxMinor;
  final int overheadMinor;
  final int totalMinor;

  /// Sum over lines that carry a cost; lines without cost are not counted as
  /// zero — [costedLineCount] says how many contributed.
  final int estimatedCostMinor;
  final int lineCount;
  final int costedLineCount;
  final List<String> currencyMismatches;

  int? get grossProfitMinor => totalMinor - estimatedCostMinor;

  /// Profit / revenue. Null when revenue ≤ 0.
  int? get marginPpm {
    if (totalMinor <= 0) return null;
    final BigInt profit = BigInt.from(grossProfitMinor!);
    final BigInt result =
        divRoundAway(profit * BigInt.from(1000000), BigInt.from(totalMinor));
    return result.toInt();
  }

  /// Profit / cost. Null when no line has a cost or cost ≤ 0.
  int? get computedMarkupPpm {
    if (estimatedCostMinor <= 0) return null;
    final BigInt profit = BigInt.from(grossProfitMinor!);
    final BigInt result = divRoundAway(
      profit * BigInt.from(1000000),
      BigInt.from(estimatedCostMinor),
    );
    return result.toInt();
  }

  /// True when at least one line's currency differs from [currency].
  bool get hasCurrencyMismatch => currencyMismatches.isNotEmpty;
}

/// Computes the totals exactly as documented above.
///
/// Lines with a currency mismatch are reported and skipped — the totals are
/// then incomplete by design, and [QuotationTotals.hasCurrencyMismatch] lets
/// every caller refuse to present them as final (the builder blocks issuing,
/// the PDF writer refuses to render).
QuotationTotals computeQuotationTotals({
  required List<QuotationLineInput> lines,
  required QuotationConfig config,
}) {
  final String currency = config.currency.toUpperCase();
  int subtotal = 0;
  int cost = 0;
  int costedLines = 0;
  final List<String> mismatches = <String>[];

  for (final QuotationLineInput line in lines) {
    if (line.currency.toUpperCase() != currency) {
      mismatches.add(line.id);
      continue;
    }
    final int lineGross = line.scaleGross();
    final int lineDiscount =
        Money(lineGross, currency).percentOf(line.discountRatePpm).minor;
    subtotal += lineGross - lineDiscount;

    final int? unitCost = line.unitCostMinor;
    if (unitCost != null) {
      final int lineCost =
          Money(unitCost, currency).scaleByMicros(line.quantityMicros).minor;
      cost += lineCost;
      costedLines += 1;
    }
  }

  final int quoteDiscount =
      Money(subtotal, currency).percentOf(config.discountRatePpm).minor;
  final int taxable = subtotal - quoteDiscount;
  final int tax = Money(taxable, currency).percentOf(config.taxRatePpm).minor;
  final int total = taxable + tax + config.overheadMinor;

  return QuotationTotals(
    currency: currency,
    subtotalMinor: subtotal,
    quoteDiscountMinor: quoteDiscount,
    taxableMinor: taxable,
    taxMinor: tax,
    overheadMinor: config.overheadMinor,
    totalMinor: total,
    estimatedCostMinor: cost,
    lineCount: lines.length,
    costedLineCount: costedLines,
    currencyMismatches: mismatches,
  );
}

extension on QuotationLineInput {
  /// Step 1 of the documented order.
  int scaleGross() =>
      Money(unitPriceMinor, currency).scaleByMicros(quantityMicros).minor;
}

/// Formats a ppm rate as a user-facing percentage string exactly
/// ("15 %", "6.5 %", "0.25 %", "0 %") — integer/string math only, never a
/// double. One ppm is 0.0001 %, so at most four decimals of a percent show.
String formatPpm(int ppm) {
  final String sign = ppm < 0 ? '-' : '';
  final int abs = ppm < 0 ? -ppm : ppm;
  final int whole = abs ~/ 10000;
  final int rem = abs % 10000;
  final String grouped = whole.toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  if (rem == 0) return '$sign$grouped %';
  final String frac = rem.toString().padLeft(4, '0').replaceFirst(RegExp(r'0+$'), '');
  return '$sign$grouped.$frac %';
}

/// Parses a user-typed percentage ("15", "6.5", "0.25") into ppm exactly.
/// More than 3 decimal places of a percent (1 ppm granularity) is rejected —
/// silently truncating a typed rate would change the total.
int parsePercentToPpm(String text) {
  final String trimmed = text.trim().replaceFirst(RegExp(r'%$'), '').trim();
  if (trimmed.isEmpty) throw const MoneyException('Rate is empty.');
  return _percentStringToPpm(trimmed);
}

/// `"15"` → 150 000, `"6.5"` → 65 000, `"0.25"` → 2 500. Four decimal
/// places of a percent is the 1-ppm grid; finer input is rejected rather than
/// truncated. String/BigInt math only.
int _percentStringToPpm(String trimmed) {
  final RegExpMatch? match =
      RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?$').firstMatch(trimmed);
  if (match == null) {
    throw MoneyException('"$trimmed" is not a valid percentage.');
  }
  final String sign = match.group(1) == '-' ? '-' : '';
  final String whole = match.group(2)!;
  final String frac = match.group(3) ?? '';
  if (whole.isEmpty && frac.isEmpty) {
    throw MoneyException('"$trimmed" is not a valid percentage.');
  }
  if (frac.length > 4) {
    throw MoneyException('"$trimmed" has more than 4 decimal places.');
  }
  // value × 10 000: shift the combined digit string by (4 - frac.length).
  final String combined = (whole.isEmpty ? '0' : whole) + frac;
  final BigInt scale = BigInt.from(10).pow(4 - frac.length);
  final BigInt ppm = BigInt.parse(combined) * scale;
  final BigInt signed = sign == '-' ? -ppm : ppm;
  if (signed.bitLength > 62) {
    throw MoneyException('"$trimmed" is out of range.');
  }
  return signed.toInt();
}
