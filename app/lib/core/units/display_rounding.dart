/// Controlled display rounding — the *only* place a number is rounded.
///
/// Rule (task §4, architecture §5.3): calculations keep full internal
/// double precision; rounding happens at the formatting boundary, with an
/// explicit decimal count, half-up away from zero. No silent truncation, no
/// `toStringAsFixed` of a value the user never sees the precision of.
///
/// Half-up (not banker's rounding) because workshop readings are read the way
/// a caliper is read: 0.125 mm at two decimals is 0.13, not 0.12.
///
/// Pure Dart.
library;

import 'dart:math' as math;

/// Rounds [value] to [decimals] places, half-up away from zero.
///
/// Non-finite input is returned unchanged: formatting must never turn `NaN`
/// into `0` or `∞` into a number — the caller decides how to render an
/// unknown (usually a dash), and this function refuses to invent one.
double roundHalfUp(double value, int decimals) {
  if (!value.isFinite) return value;
  assert(decimals >= 0, 'decimals must be non-negative');
  final double factor = math.pow(10, decimals).toDouble();
  // `value * factor` may still be ±∞ for absurd inputs; guard before floor.
  final double scaled = value * factor;
  if (!scaled.isFinite) return value;
  final double rounded = scaled >= 0
      ? (scaled + 0.5).floorToDouble()
      : (scaled - 0.5).ceilToDouble();
  return rounded / factor;
}

/// Formats [value] for display: [decimals] places, half-up, trailing zeros
/// trimmed, `-0` normalised to `0`.
///
/// Examples (decimalSeparator `.`, default):
///   * 20.0 at 2 → `20`
///   * 0.05 at 2 → `0.05`
///   * 14.0 at 4 → `14`
///   * 46.99999 at 2 → `47`   (rounding, never truncation)
///   * NaN at 2 → `NaN`       (caller maps this to an honest empty state)
String formatDecimal(double value, {int decimals = 2, String decimalSeparator = '.'}) {
  if (value.isNaN) return 'NaN';
  if (value.isInfinite) return value.isPositive ? '∞' : '-∞';
  final double rounded = roundHalfUp(value, decimals);
  // toStringAsFixed can still emit `-0.0`; normalise before trimming.
  String fixed = rounded.toStringAsFixed(decimals);
  if (fixed.startsWith('-')) {
    final String magnitude = fixed.substring(1);
    if (double.parse(magnitude) == 0) fixed = magnitude;
  }
  // Trim trailing zeros and a dangling separator: 20.000 → 20, 0.50 → 0.5.
  if (fixed.contains('.')) {
    fixed = fixed.replaceAll(RegExp(r'0+$'), '');
    fixed = fixed.replaceAll(RegExp(r'\.$'), '');
  }
  if (fixed == '-0') fixed = '0';
  if (decimalSeparator != '.') {
    fixed = fixed.replaceAll('.', decimalSeparator);
  }
  return fixed;
}

/// Formats a ± tolerance the way drawings show it: `±0.05 mm`.
String formatTolerance(double halfWidth, String unitSymbol,
        {int decimals = 2, String decimalSeparator = '.'}) =>
    '±${formatDecimal(halfWidth, decimals: decimals, decimalSeparator: decimalSeparator)} $unitSymbol';
