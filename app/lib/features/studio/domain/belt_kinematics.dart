/// Pulley and belt kinematics (Phase 09 §9).
///
/// Relationships follow the existing Phase 03 calculators C03/C04
/// (`c03_pulley_speed.dart`): with no slip the
/// speed factor is D(driver)/D(driven); open belts preserve direction,
/// crossed belts reverse it; centre distance must exceed half the sum
/// of the diameters. Belt paths are the genuine tangent construction
/// between the two pitch circles — external tangents for open, internal
/// for crossed.
///
/// Ideal no-slip assumptions are disclosed on-screen. Nothing here
/// computes belt tension, creep, service life, power capacity or
/// efficiency.
library;

import 'dart:math' as math;

import 'studio_types.dart';

/// Result of checking a belt arrangement.
class BeltCheck {
  const BeltCheck.ok({
    required this.centreM,
    required this.ratioMagnitude,
    required this.sameDirection,
  })  : ok = true,
        refusal = null;

  const BeltCheck.refused(this.refusal)
      : ok = false,
        centreM = 0,
        ratioMagnitude = 1,
        sameDirection = true;

  final bool ok;
  final String? refusal;
  final double centreM;
  final double ratioMagnitude;
  final bool sameDirection;
}

/// Validates a pulley pair for a belt of [arrangement].
/// [driverDiameterM] / [drivenDiameterM] are pitch/effective diameters.
BeltCheck checkBeltPair({
  required double driverDiameterM,
  required double drivenDiameterM,
  required double centreM,
  required BeltArrangement arrangement,
}) {
  if (!driverDiameterM.isFinite ||
      driverDiameterM <= 0 ||
      !drivenDiameterM.isFinite ||
      drivenDiameterM <= 0) {
    return const BeltCheck.refused(
        'Pulley diameters must be greater than zero.');
  }
  if (!centreM.isFinite || centreM <= 0) {
    return const BeltCheck.refused(
        'Centre distance must be greater than zero.');
  }
  final double minCentre = (driverDiameterM + drivenDiameterM) / 2.0;
  if (centreM <= minCentre) {
    return BeltCheck.refused(
        'Belt cannot reach: centre distance '
        '${(centreM * 1000).toStringAsFixed(1)} mm must exceed '
        '${(minCentre * 1000).toStringAsFixed(1)} mm.');
  }
  return BeltCheck.ok(
    centreM: centreM,
    ratioMagnitude: driverDiameterM / drivenDiameterM,
    sameDirection: arrangement == BeltArrangement.open,
  );
}

/// Exact tangent-plus-arc geometric belt length, in metres.
/// Requires a valid, non-overlapping pair as accepted by [checkBeltPair].
double beltLengthM({
  required double driverDiameterM,
  required double drivenDiameterM,
  required double centreM,
  required BeltArrangement arrangement,
}) {
  final double r1 = driverDiameterM / 2;
  final double r2 = drivenDiameterM / 2;
  final double offset = arrangement == BeltArrangement.open ? r1 - r2 : r1 + r2;
  if (centreM <= offset.abs()) return double.nan;
  final double alpha = math.asin(offset / centreM);
  final double straight = 2 * math.sqrt(centreM * centreM - offset * offset);
  return arrangement == BeltArrangement.open
      ? straight + math.pi * (r1 + r2) + 2 * alpha * (r1 - r2)
      : straight + (math.pi + 2 * alpha) * (r1 + r2);
}

/// One tangent line of the belt path: touch points on the driver and
/// driven pitch circles.
class BeltTangent {
  const BeltTangent({
    required this.driverX,
    required this.driverY,
    required this.drivenX,
    required this.drivenY,
  });

  final double driverX;
  final double driverY;
  final double drivenX;
  final double drivenY;
}

/// Genuine belt path: the two common tangents between the pitch
/// circles, plus the touch-point angles the painter needs to sweep the
/// arcs. Angles are absolute (world frame), measured on each circle.
class BeltPath {
  const BeltPath({
    required this.tangentA,
    required this.tangentB,
    required this.driverTouchAngles,
    required this.drivenTouchAngles,
  });

  final BeltTangent tangentA;
  final BeltTangent tangentB;

  /// Two touch angles on the driver circle (radians).
  final List<double> driverTouchAngles;

  /// Two touch angles on the driven circle, ordered to pair with
  /// [driverTouchAngles] (crossed belts pair crossed).
  final List<double> drivenTouchAngles;
}

/// Builds the belt path for the given arrangement.
/// Returns null when the geometry cannot support a belt (checked again
/// by [checkBeltPair]; this is the drawing-side guard).
BeltPath? beltPath({
  required double driverX,
  required double driverY,
  required double driverRadiusM,
  required double drivenX,
  required double drivenY,
  required double drivenRadiusM,
  required BeltArrangement arrangement,
}) {
  final double c = math.sqrt((drivenX - driverX) * (drivenX - driverX) +
      (drivenY - driverY) * (drivenY - driverY));
  if (c <= 0) return null;
  final double R = driverRadiusM;
  final double r = drivenRadiusM;
  final double phi = math.atan2(drivenY - driverY, drivenX - driverX);

  switch (arrangement) {
    case BeltArrangement.open:
      // External tangents: sin(gamma) = (R − r)/C.
      final double ratio = (R - r) / c;
      if (ratio.abs() >= 1) return null;
      final double gamma = math.asin(ratio);
      // Touch angles measured from each circle's centre.
      final double a1 = phi + math.pi / 2 - gamma;
      final double a2 = phi - math.pi / 2 + gamma;
      final double b1 = phi + math.pi / 2 - gamma;
      final double b2 = phi - math.pi / 2 + gamma;
      return BeltPath(
        tangentA: BeltTangent(
          driverX: driverX + R * math.cos(a1),
          driverY: driverY + R * math.sin(a1),
          drivenX: drivenX + r * math.cos(b1),
          drivenY: drivenY + r * math.sin(b1),
        ),
        tangentB: BeltTangent(
          driverX: driverX + R * math.cos(a2),
          driverY: driverY + R * math.sin(a2),
          drivenX: drivenX + r * math.cos(b2),
          drivenY: drivenY + r * math.sin(b2),
        ),
        driverTouchAngles: <double>[a1, a2],
        drivenTouchAngles: <double>[b1, b2],
      );
    case BeltArrangement.crossed:
      // Internal tangents: sin(gamma) = (R + r)/C.
      final double ratio = (R + r) / c;
      if (ratio.abs() >= 1) return null;
      final double gamma = math.asin(ratio);
      final double a1 = phi + math.pi / 2 - gamma;
      final double a2 = phi - math.pi / 2 + gamma;
      // Crossed: the driven circle's tangents swap sides.
      final double b1 = a1 + math.pi;
      final double b2 = a2 + math.pi;
      return BeltPath(
        tangentA: BeltTangent(
          driverX: driverX + R * math.cos(a1),
          driverY: driverY + R * math.sin(a1),
          drivenX: drivenX + r * math.cos(b1),
          drivenY: drivenY + r * math.sin(b1),
        ),
        tangentB: BeltTangent(
          driverX: driverX + R * math.cos(a2),
          driverY: driverY + R * math.sin(a2),
          drivenX: drivenX + r * math.cos(b2),
          drivenY: drivenY + r * math.sin(b2),
        ),
        driverTouchAngles: <double>[a1, a2],
        drivenTouchAngles: <double>[b1, b2],
      );
  }
}
