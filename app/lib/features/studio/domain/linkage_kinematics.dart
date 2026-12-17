/// Deterministic planar four-bar linkage solver (Phase 09 §10).
///
/// Position analysis is the classic dyadic (circle–circle) closure:
/// with ground pivots P₁=(0,0) and P₂=(d,0), crank angle θ puts the
/// crank–coupler joint at A; the coupler–rocker joint B is an
/// intersection of the circle(A, b) and circle(P₂, c). The selected
/// assembly branch (elbow side) is preserved wherever a valid
/// intersection exists.
///
/// Validation: a closed chain needs the longest side ≤ sum of the
/// others; Grashof's condition decides whether the crank can complete a
/// revolution. When it cannot, [reachableIntervals] reports the honest
/// crank range and the engine refuses to force a revolution through a
/// configuration that does not exist. Singularities (toggle positions,
/// h²→0) are flagged, not smoothed away.
library;

import 'dart:math' as math;

import 'assembly_dto.dart';
import 'studio_types.dart';

/// Static feasibility of the four lengths.
class LinkageCheck {
  const LinkageCheck.ok({
    required this.grashof,
    required this.crankCanRotateFully,
  })  : ok = true,
        refusal = null;

  const LinkageCheck.refused(this.refusal)
      : ok = false,
        grashof = false,
        crankCanRotateFully = false;

  final bool ok;
  final String? refusal;

  /// s + l ≤ p + q.
  final bool grashof;

  /// Grashof AND the crank is the shortest (or ties for shortest)
  /// side — only then does the crank complete full revolutions.
  final bool crankCanRotateFully;
}

/// Checks the four lengths as a closed chain.
LinkageCheck checkLinkage({
  required double crankM,
  required double couplerM,
  required double rockerM,
  required double groundM,
}) {
  final List<double> ls = <double>[crankM, couplerM, rockerM, groundM];
  for (final double v in ls) {
    if (!v.isFinite || v <= 0) {
      return const LinkageCheck.refused(
          'All four link lengths must be greater than zero.');
    }
  }
  final double s = ls.reduce(math.min);
  final double l = ls.reduce(math.max);
  if (2 * l > ls.fold<double>(0, (double a, double b) => a + b)) {
    return LinkageCheck.refused(
        'Link lengths cannot close a chain: the longest side '
        '${(l * 1000).toStringAsFixed(1)} mm exceeds the sum of the '
        'others ${((ls.fold<double>(0, (double a, double b) => a + b) - l) * 1000).toStringAsFixed(1)} mm.');
  }
  final double p = ls[0];
  final double q = ls[1];
  final double r = ls[2];
  final double t = ls[3];
  // Sort the four for Grashof: s + l ≤ remaining pair sum.
  final List<double> sorted = List<double>.from(ls)..sort();
  final bool grashof = sorted[0] + sorted[3] <= sorted[1] + sorted[2] + 1e-12;
  // Crank (a) can rotate fully when Grashof holds and a is a shortest
  // side (standard result: the shortest link must be the crank or the
  // frame for crank-rocker/full rotation).
  final double a = p; // crank is ls[0] by convention of callers
  final bool aIsShortest = a <= sorted[0] + 1e-12;
  final bool frameIsShortest = t <= sorted[0] + 1e-12;
  final bool crankCanRotateFully =
      grashof && (aIsShortest || frameIsShortest);
  // Keep r referenced so the linter sees all four are used for the
  // Grashof inputs above (sorted covers it; r kept for clarity).
  assert(r > 0);
  return LinkageCheck.ok(
      grashof: grashof, crankCanRotateFully: crankCanRotateFully);
}

/// One solved pose of the linkage in its LOCAL frame (pivot A at the
/// origin, pivot B at (d, 0)). The engine rigid-transforms these into
/// world coordinates using the component's position and ground angle.
class LinkagePose {
  const LinkagePose({
    required this.crankAngle,
    required this.crankJointX,
    required this.crankJointY,
    required this.rockerJointX,
    required this.rockerJointY,
    required this.rockerAngle,
    required this.singular,
    required this.reachable,
    this.blockReason,
  });

  final double crankAngle;

  /// Joint A — crank ∩ coupler.
  final double crankJointX;
  final double crankJointY;

  /// Joint B — coupler ∩ rocker.
  final double rockerJointX;
  final double rockerJointY;

  /// Angle of the rocker (B relative to pivot B), radians.
  final double rockerAngle;

  /// True when the configuration sits within [kLinkageSingularityEps]
  /// of a toggle position (h² ≈ 0).
  final bool singular;

  /// False when NO intersection exists at this crank angle — the
  /// mechanism cannot reach it and the simulation must stop honestly.
  final bool reachable;

  final String? blockReason;

  static const LinkagePose unreachable = LinkagePose(
    crankAngle: 0,
    crankJointX: 0,
    crankJointY: 0,
    rockerJointX: 0,
    rockerJointY: 0,
    rockerAngle: 0,
    singular: false,
    reachable: false,
    blockReason: 'no-valid-configuration',
  );
}

/// Distance from the solver to a toggle (singular) configuration.
const double kLinkageSingularityEps = 1e-9;

/// Solves the linkage at crank angle [theta] (radians, local frame).
/// [branch] = +1 / −1 selects the assembly branch and is preserved
/// while the intersection exists.
LinkagePose solveLinkage({
  required double crankM,
  required double couplerM,
  required double rockerM,
  required double groundM,
  required double theta,
  required int branch,
}) {
  // Crank joint A.
  final double ax = crankM * math.cos(theta);
  final double ay = crankM * math.sin(theta);
  // Distance from A to pivot B (at (d, 0)).
  final double dx = groundM - ax;
  final double dy = -ay;
  final double l = math.sqrt(dx * dx + dy * dy);

  final double sum = couplerM + rockerM;
  final double diff = (couplerM - rockerM).abs();
  if (l <= 1e-12) {
    return LinkagePose(
      crankAngle: theta, crankJointX: ax, crankJointY: ay,
      rockerJointX: 0, rockerJointY: 0, rockerAngle: 0,
      singular: true, reachable: false,
      blockReason: 'coincident-circle-centres: linkage position is indeterminate',
    );
  }
  if (l > sum + 1e-12 || l < diff - 1e-12) {
    return LinkagePose(
      crankAngle: theta,
      crankJointX: ax,
      crankJointY: ay,
      rockerJointX: 0,
      rockerJointY: 0,
      rockerAngle: 0,
      singular: false,
      reachable: false,
      blockReason: 'crank-angle-unreachable:'
          'L=${(l * 1000).toStringAsFixed(2)}mm outside '
          '[${(diff * 1000).toStringAsFixed(2)}, '
          '${(sum * 1000).toStringAsFixed(2)}]mm at '
          'θ=${(theta * 180 / math.pi).toStringAsFixed(1)}°',
    );
  }

  // Circle–circle intersection along A→P2.
  final double t = (l * l + couplerM * couplerM - rockerM * rockerM) /
      (2 * l);
  double h2 = couplerM * couplerM - t * t;
  final bool singular = h2.abs() < kLinkageSingularityEps;
  if (h2 < 0) {
    // Numerically inside the margin — clamp to the toggle point rather
    // than fabricating a second branch.
    h2 = 0;
  }
  final double h = math.sqrt(h2);
  final double ex = dx / l;
  final double ey = dy / l;
  final int sign = branch >= 0 ? 1 : -1;
  final double bx = ax + t * ex + sign * h * (-ey);
  final double by = ay + t * ey + sign * h * (ex);

  final double rockerAngle =
      math.atan2(by - 0.0, bx - groundM);
  return LinkagePose(
    crankAngle: theta,
    crankJointX: ax,
    crankJointY: ay,
    rockerJointX: bx,
    rockerJointY: by,
    rockerAngle: rockerAngle,
    singular: singular,
    reachable: true,
    blockReason: null,
  );
}

/// Reachable crank intervals on [0, 2π) where the closure exists.
///
/// L(θ)² = a² + d² − 2ad·cos θ, so L grows monotonically on [0, π]
/// and shrinks on [π, 2π); the level sets L = U and L = Lo each give
/// at most two angles. The reachable set is their intersection, returned
/// as sorted (start, end) radians. Empty list = no configuration at
/// any angle (already refused by [checkLinkage] in that case).
List<(double, double)> reachableIntervals({
  required double crankM,
  required double couplerM,
  required double rockerM,
  required double groundM,
}) {
  final double upper = couplerM + rockerM;
  final double lower = (couplerM - rockerM).abs();
  final double a = crankM;
  final double d = groundM;
  final double denom = 2 * a * d;
  if (denom <= 0) return const <(double, double)>[];

  // θ_U: L = upper on the rising half [0, π].
  double thetaForLevel(double level) {
    final double c = (a * a + d * d - level * level) / denom;
    if (c < -1 || c > 1) return double.nan;
    return math.acos(c);
  }

  final double tUpper = thetaForLevel(upper); // L ≤ upper ⇔ θ ≥ tUpper (0..π)
  final double tLower = thetaForLevel(lower); // L ≥ lower ⇔ θ ≤ tLower

  // L grows with θ on [0, π] (L(0)=|d−a|, L(π)=d+a), so:
  //   L ≤ U  ⇔  cos θ ≥ cU  ⇔  θ ∈ [0, tU] ∪ [2π−tU, 2π)
  //   L ≥ Lo ⇔  cos θ ≤ cL  ⇔  θ ∈ [tL, 2π−tL]
  final List<(double, double)> intervals = <(double, double)>[];

  bool upperOk(double th) {
    if (tUpper.isNaN) {
      final double lMin = (d - a).abs();
      // cU > 1 ⇔ lMin > U: L is always above the upper bound.
      if (upper < lMin - 1e-12) return false;
      return true; // cU < −1 ⇔ lMax < U: always below.
    }
    final double n = th % (2 * math.pi);
    return n <= tUpper + 1e-12 || n >= 2 * math.pi - tUpper - 1e-12;
  }

  bool lowerOk(double th) {
    if (tLower.isNaN) {
      final double lMax = d + a;
      // cL < −1 ⇔ lMax < Lo: L is always below the lower bound.
      if (lower > lMax + 1e-12) return false;
      return true; // cL > 1 ⇔ lMin > Lo: always above.
    }
    final double n = th % (2 * math.pi);
    return n >= tLower - 1e-12 && n <= 2 * math.pi - tLower + 1e-12;
  }

  // Sample the boundary structure analytically: candidate breakpoints
  // are 0, π, 2π, tUpper, 2π−tUpper, tLower, 2π−tLower.
  final List<double> marks = <double>[0, math.pi, 2 * math.pi];
  if (!tUpper.isNaN) {
    marks.addAll(<double>[tUpper, 2 * math.pi - tUpper]);
  }
  if (!tLower.isNaN) {
    marks.addAll(<double>[tLower, 2 * math.pi - tLower]);
  }
  marks.sort();
  for (int i = 0; i < marks.length - 1; i++) {
    final double s = marks[i];
    final double e = marks[i + 1];
    if (e - s < 1e-9) continue;
    final double mid = (s + e) / 2;
    if (upperOk(mid) && lowerOk(mid)) {
      if (intervals.isNotEmpty &&
          (intervals.last.$2 - s).abs() < 1e-9) {
        final (double ps, double pe) = intervals.removeLast();
        intervals.add((ps, e));
      } else {
        intervals.add((s, e));
      }
    }
  }
  return intervals;
}

/// True when [theta] lies inside the reachable set (with margin).
bool angleReachable({
  required double crankM,
  required double couplerM,
  required double rockerM,
  required double groundM,
  required double theta,
}) {
  final List<(double, double)> intervals = reachableIntervals(
    crankM: crankM,
    couplerM: couplerM,
    rockerM: rockerM,
    groundM: groundM,
  );
  final double n = theta % (2 * math.pi);
  for (final (double s, double e) in intervals) {
    if (n >= s - 1e-9 && n <= e + 1e-9) return true;
  }
  return false;
}
