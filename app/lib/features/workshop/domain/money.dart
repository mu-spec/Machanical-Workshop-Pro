/// Exact money arithmetic for quotations, invoices and reports (Phase 06).
///
/// Authoritative amounts never touch binary floating point. Money is an
/// integer count of the currency's minor unit (cents, fils, yen …); quantities
/// are integer micro-units (1e-6 of the unit); rates are integer parts per
/// million (ppm, so 15 % = 150 000). Every conversion between these scales
/// rounds **half away from zero** at that step, and only that step — the
/// documented quotation order in `quotation_totals.dart` says where each
/// rounding happens, and the fixtures pin it.
///
/// Products of two large integers can exceed int64 (a quantity of 1e12 micros
/// times a price of 1e9 minor units is 1e21), so multiplication goes through
/// [BigInt] and the result is range-checked back to int.
///
/// Currency precision comes from an explicit table, not an assumption that
/// everything has two decimals. Currencies missing from the table fall back to
/// 2 dp and are reported as unverified by [currencyPrecisionIsVerified] — the
/// UI shows that state rather than pretending the table is complete.
library;

/// Thrown when money operations are used incorrectly — mismatched currencies,
/// malformed strings, out-of-range values. Never caught silently on an
/// authoritative path; the caller decides the user-facing message.
class MoneyException implements Exception {
  const MoneyException(this.message);

  final String message;

  @override
  String toString() => 'MoneyException: $message';
}

/// Integer division rounding **half away from zero**, BigInt domain.
///
/// The one rounding primitive every money path shares: `divRoundAway(5, 2) ==
/// 3`, `divRoundAway(-5, 2) == -3`, `divRoundAway(4, 2) == 2`.
BigInt divRoundAway(BigInt a, BigInt b) {
  final BigInt q = a ~/ b;
  final BigInt r = a - q * b;
  final BigInt twice = r.abs() * BigInt.two;
  if (twice >= b.abs()) {
    return a.isNegative == b.isNegative ? q + BigInt.one : q - BigInt.one;
  }
  return q;
}

/// Minor-unit counts per currency, by ISO 4217 alphabetic code.
///
/// The list is deliberately short and explicit: 0-dp currencies (no minor
/// unit), 3-dp currencies (Bahraini dinar, Kuwaiti dinar, Omani rial, …) and
/// the common 2-dp majority. Anything not listed returns 2 with
/// [currencyPrecisionIsVerified] = false so a caller can say "assumed 2
/// decimals — check this currency" instead of silently trusting it.
const Map<String, int> kCurrencyMinorUnits = <String, int>{
  // Zero decimal places.
  'JPY': 0,
  'KRW': 0,
  'VND': 0,
  'CLP': 0,
  'ISK': 0,
  'UGX': 0,
  'RWF': 0,
  'GNF': 0,
  'PYG': 0,
  'XAF': 0,
  'XOF': 0,
  'XPF': 0,
  // Three decimal places.
  'BHD': 3,
  'KWD': 3,
  'OMR': 3,
  'JOD': 3,
  'TND': 3,
  'IQD': 3,
  'LYD': 3,
  // Two decimal places — the verified majority.
  'USD': 2,
  'EUR': 2,
  'GBP': 2,
  'PKR': 2,
  'INR': 2,
  'CNY': 2,
  'TRY': 2,
  'AED': 2,
  'SAR': 2,
  'EGP': 2,
  'ZAR': 2,
  'AUD': 2,
  'CAD': 2,
  'CHF': 2,
  'SEK': 2,
  'NOK': 2,
  'DKK': 2,
  'PLN': 2,
  'RUB': 2,
  'BRL': 2,
  'MXN': 2,
  'MYR': 2,
  'SGD': 2,
  'HKD': 2,
  'NZD': 2,
};

/// Whether [currency]'s precision came from the verified table above.
bool currencyPrecisionIsVerified(String currency) {
  return kCurrencyMinorUnits.containsKey(currency.toUpperCase());
}

/// Minor units for [currency]: table value, else 2 (unverified fallback).
int minorUnitsFor(String currency) {
  final String code = currency.toUpperCase();
  final int? exact = kCurrencyMinorUnits[code];
  if (exact != null) return exact;
  return 2;
}

/// A currency amount in exact minor units.
///
/// Two [Money] values only combine when their currencies match — there is no
/// silent conversion anywhere in the app. Adding mismatched currencies throws
/// [MoneyException]; the quotation builder surfaces that as a line validation
/// error instead of ever summing across currencies.
class Money implements Comparable<Money> {
  const Money(this.minor, this.currency);

  /// Zero in [currency].
  factory Money.zero(String currency) => Money(0, currency);

  final int minor;
  final String currency;

  String get code => currency.toUpperCase();

  bool get isZero => minor == 0;
  bool get isNegative => minor < 0;

  /// Parses an exact decimal string ("12.34", "-5", ".5") into minor units for
  /// [currency]. String-driven on purpose: `double.parse` would route the
  /// authoritative value through binary floating point. Throws on malformed
  /// input or on more decimals than the currency has ("12.345" for USD) —
  /// silently rounding a typed amount down would be a lie.
  static Money parse(String text, String currency) {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const MoneyException('Amount is empty.');
    }
    final String code = currency.toUpperCase();
    final int dp = minorUnitsFor(code);
    final RegExpMatch? match = RegExp(
      r'^([+-]?)(\d*)(?:\.(\d*))?$',
    ).firstMatch(trimmed);
    if (match == null) {
      throw MoneyException('"$text" is not a valid amount.');
    }
    final String sign = match.group(1) == '-' ? '-' : '';
    final String whole = match.group(2)!;
    final String frac = match.group(3) ?? '';
    if (whole.isEmpty && frac.isEmpty) {
      throw MoneyException('"$text" is not a valid amount.');
    }
    if (frac.length > dp) {
      throw MoneyException(
        '"$text" has more than $dp decimal place(s) for $code.',
      );
    }
    final String padded = frac.padRight(dp, '0');
    final String digits = (whole.isEmpty ? '0' : whole) + padded;
    final BigInt units = BigInt.parse(digits);
    final BigInt signed = sign == '-' ? -units : units;
    if (signed.bitLength > 62) {
      throw MoneyException('"$text" is out of range for $code.');
    }
    return Money(signed.toInt(), code);
  }

  /// Formats exactly (grouped thousands, fixed [minorUnitsFor] decimals).
  String format() {
    final int dp = minorUnitsFor(code);
    final String sign = minor < 0 ? '-' : '';
    final int abs = minor < 0 ? -minor : minor;
    final String digits = abs.toString().padLeft(dp + 1, '0');
    final String whole = digits.substring(0, digits.length - dp);
    final String grouped = whole.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    if (dp == 0) return '$sign$grouped';
    final String frac = digits.substring(digits.length - dp);
    return '$sign$grouped.$frac';
  }

  Money _sameCurrency(Money other) {
    if (code != other.code) {
      throw MoneyException(
        'Currency mismatch: $code and ${other.code} cannot be combined.',
      );
    }
    return other;
  }

  Money operator +(Money other) {
    _sameCurrency(other);
    return Money(_checked(minor + other.minor), code);
  }

  Money operator -(Money other) {
    _sameCurrency(other);
    return Money(_checked(minor - other.minor), code);
  }

  Money operator -() => Money(_checked(-minor), code);

  /// Scales by a fractional quantity in micro-units, rounding half away from
  /// zero. Uses [BigInt] so large qty × price products cannot overflow.
  Money scaleByMicros(int quantityMicros) {
    final BigInt product =
        BigInt.from(minor) * BigInt.from(quantityMicros);
    final BigInt result = divRoundAway(product, BigInt.from(1000000));
    return Money(_bigToInt(result), code);
  }

  /// Percentage of this amount: [ppm] parts per million, rounded half away
  /// from zero (15 % of $10.00 at 150 000 ppm = $1.50 exactly).
  Money percentOf(int ppm) {
    final BigInt product = BigInt.from(minor) * BigInt.from(ppm);
    final BigInt result = divRoundAway(product, BigInt.from(1000000));
    return Money(_bigToInt(result), code);
  }

  static int _checked(int value) {
    // int64 overflow on add/sub of two in-range values is impossible in Dart
    // (it throws naturally), but keep the guard for clarity on parse paths.
    if (value > 9223372036854775807 || value < -9223372036854775808) {
      throw const MoneyException('Amount out of range.');
    }
    return value;
  }

  static int _bigToInt(BigInt value) {
    if (value.bitLength > 62) {
      throw const MoneyException('Amount out of range.');
    }
    return value.toInt();
  }

  @override
  int compareTo(Money other) {
    _sameCurrency(other);
    return minor.compareTo(other.minor);
  }

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.code == code;

  @override
  int get hashCode => Object.hash(minor, code);

  @override
  String toString() => '${format()} $code';
}

/// Parses an exact decimal quantity string ("2.5") into micro-units (1e-6).
/// String-driven like [Money.parse]; throws on malformed input.
int parseQuantityMicros(String text) {
  final String trimmed = text.trim();
  if (trimmed.isEmpty) {
    throw const MoneyException('Quantity is empty.');
  }
  final RegExpMatch? match =
      RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?$').firstMatch(trimmed);
  if (match == null) {
    throw MoneyException('"$text" is not a valid quantity.');
  }
  final String sign = match.group(1) == '-' ? '-' : '';
  final String whole = match.group(2)!;
  final String frac = match.group(3) ?? '';
  if (whole.isEmpty && frac.isEmpty) {
    throw MoneyException('"$text" is not a valid quantity.');
  }
  if (frac.length > 6) {
    throw MoneyException('"$text" has more than 6 decimal places.');
  }
  final String padded = frac.padRight(6, '0');
  final String digits = (whole.isEmpty ? '0' : whole) + padded;
  final BigInt units = BigInt.parse(digits);
  final BigInt signed = sign == '-' ? -units : units;
  if (signed.bitLength > 62) {
    throw MoneyException('"$text" is out of range.');
  }
  return signed.toInt();
}

/// Formats micro-units back to an exact decimal string (no trailing zeros
/// beyond six places trimmed, never a float).
String formatQuantityMicros(int quantityMicros) {
  final String sign = quantityMicros < 0 ? '-' : '';
  final int abs = quantityMicros < 0 ? -quantityMicros : quantityMicros;
  final String digits = abs.toString().padLeft(7, '0');
  final String whole = digits.substring(0, digits.length - 6);
  final String frac = digits.substring(digits.length - 6);
  final String trimmedFrac = frac.replaceFirst(RegExp(r'0+$'), '');
  if (trimmedFrac.isEmpty) return '$sign$whole';
  return '$sign$whole.$trimmedFrac';
}

/// Percent-from-cost → percent-of-revenue conversion (markup → margin), both
/// in ppm. Returns null when the denominator is zero or negative — a zero cost
/// has no markup, and inventing a percentage would be a fabricated number.
///
/// markup = profit / cost; margin = profit / revenue = markup / (1 + markup).
int? markupToMarginPpm(int markupPpm) {
  if (markupPpm <= -1000000) return null; // revenue would be ≤ 0
  final BigInt numerator = BigInt.from(markupPpm) * BigInt.from(1000000);
  final BigInt denominator = BigInt.from(1000000) + BigInt.from(markupPpm);
  final BigInt result = Money.divRoundAway(numerator, denominator);
  return result.toInt();
}

/// Profit from a cost and a markup (both ppm), i.e. `cost × markup`, rounded
/// half away from zero. Returns null for non-positive cost (no denominator).
int? profitFromMarkup(int costMinor, int markupPpm) {
  if (costMinor <= 0) return null;
  final BigInt product = BigInt.from(costMinor) * BigInt.from(markupPpm);
  final BigInt result = Money.divRoundAway(product, BigInt.from(1000000));
  if (result.bitLength > 62) {
    throw const MoneyException('Amount out of range.');
  }
  return result.toInt();
}
