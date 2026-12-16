/// Analytic geometry operations: areas, containment, intersections,
/// closure and tessellation with disclosed error bounds.
///
/// Exact where the input is exact (lines and arcs), sampled only where
/// sampling is explicitly requested (self-intersection checks, previews)
/// — every sampled path reports its chordal error bound through
/// [tessellateContour] so exporters and tests can disclose it.
library;

import 'dart:math' as math;

import 'geom_types.dart';
import 'geom_tolerance.dart';
import 'vec.dart';

// ── Areas and lengths ───────────────────────────────────────────────────────

/// Signed shoelace area of a simple polygon (counter-clockwise positive).
double polygonArea(List<Vec2> pts) {
  if (pts.length < 3) return 0;
  double sum = 0;
  for (int i = 0; i < pts.length; i++) {
    final Vec2 a = pts[i];
    final Vec2 b = pts[(i + 1) % pts.length];
    sum += a.cross(b);
  }
  return sum / 2;
}

/// Exact signed area enclosed by a contour of lines and arcs.
///
/// Line edge `a→b` contributes `½(a×b)`; an arc contributes its signed
/// sector `½r²σ` plus `½·C×(end−start)` — the divergence-theorem integral
/// `½∮(x dy − y dx)` evaluated exactly, never from sampled points.
double contourArea(Contour2 c) {
  double sum = 0;
  for (final ContourEdge e in c.edges) {
    if (e.isLine) {
      sum += e.line!.start.cross(e.line!.end) / 2;
    } else {
      final GeomArc a = e.arc!;
      sum += 0.5 * a.radius * a.radius * a.sweep;
      sum += a.center.cross(a.end - a.start) / 2;
    }
  }
  return sum;
}

/// Absolute material area of a contour (orientation-independent).
double contourAbsArea(Contour2 c) => contourArea(c).abs();

/// Total perimeter of a contour (sum of edge lengths).
double contourPerimeter(Contour2 c) => c.length;

// ── Containment ─────────────────────────────────────────────────────────────

/// Ray-casting point-in-polygon on sampled vertices (boundary counts as
/// inside within [slack]).
bool pointInPolygon(Vec2 p, List<Vec2> pts, {double slack = 0}) {
  if (pts.length < 3) return false;
  bool inside = false;
  for (int i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    final Vec2 a = pts[i];
    final Vec2 b = pts[j];
    if ((a.y > p.y) != (b.y > p.y)) {
      final double t = (p.y - a.y) / (b.y - a.y);
      final double x = a.x + t * (b.x - a.x);
      if (p.x < x + slack) inside = !inside;
    }
  }
  return inside;
}

/// Whether [hole] lies entirely inside [outer] (both sampled), allowing
/// the boundary to touch within [slack].
bool contourContainsContour(Contour2 outer, Contour2 hole,
    {double slack = kManufacturingClosureM}) {
  final List<Vec2> outPts = outer.sample();
  final List<Vec2> holePts = hole.sample();
  if (outPts.length < 3 || holePts.length < 3) return false;
  final BBox2 ob = BBox2.fromPoints(outPts);
  final BBox2 hb = BBox2.fromPoints(holePts);
  if (hb.minX < ob.minX - slack ||
      hb.maxX > ob.maxX + slack ||
      hb.minY < ob.minY - slack ||
      hb.maxY > ob.maxY + slack) {
    return false;
  }
  // Every hole vertex must be inside the outer contour.
  for (final Vec2 p in holePts) {
    if (!pointInPolygon(p, outPts, slack: slack)) return false;
  }
  return true;
}

// ── Intersections ───────────────────────────────────────────────────────────

enum SegHit { none, proper, collinear }

/// Intersection test for segments `a1–a2` and `b1–b2`.
///
/// [SegHit.proper] means the segments cross at a single point that is not
/// an endpoint of either (used for self-intersection detection, where
/// shared endpoints of adjacent edges are expected and excluded by the
/// caller).
SegHit segmentHit(Vec2 a1, Vec2 a2, Vec2 b1, Vec2 b2,
    {double eps = kGeomLinearEps}) {
  final Vec2 r = a2 - a1;
  final Vec2 s = b2 - b1;
  final double denom = r.cross(s);
  final Vec2 qp = b1 - a1;
  if (denom.abs() < eps) {
    // Parallel: collinear if qp × r ≈ 0.
    if (qp.cross(r).abs() < eps) return SegHit.collinear;
    return SegHit.none;
  }
  final double t = qp.cross(s) / denom;
  final double u = qp.cross(r) / denom;
  // Strict interior hit (endpoints excluded): open interval (0,1).
  if (t > eps && t < 1 - eps && u > eps && u < 1 - eps) {
    return SegHit.proper;
  }
  return SegHit.none;
}

/// The crossing point of two lines, or null when parallel.
Vec2? lineLineIntersection(Vec2 a1, Vec2 a2, Vec2 b1, Vec2 b2,
    {double eps = kGeomLinearEps}) {
  final Vec2 r = a2 - a1;
  final Vec2 s = b2 - b1;
  final double denom = r.cross(s);
  if (denom.abs() < eps) return null;
  final double t = (b1 - a1).cross(s) / denom;
  return a1 + r * t;
}

/// Intersections of two circles. Returns0 (separate or concentric),
/// 1 (tangent) or 2 points; [pick] chooses the branch for the 1-point
/// case when both exist (0 = first by x then y, 1 = second).
List<Vec2> circleCircleIntersections(
  Vec2 c1,
  double r1,
  Vec2 c2,
  double r2, {
  int? pick,
}) {
  final Vec2 d = c2 - c1;
  final double dist = d.length;
  if (dist < kGeomLinearEps || (r1 - r2).abs() > dist + kGeomLinearEps) {
    return const <Vec2>[];
  }
  if (dist > r1 + r2 + kGeomLinearEps) return const <Vec2>[];
  final double a = (r1 * r1 - r2 * r2 + dist * dist) / (2 * dist);
  final double h2 = r1 * r1 - a * a;
  final double h = h2 <= 0 ? 0 : math.sqrt(h2);
  final Vec2 pm = c1 + d * (a / dist);
  if (h == 0) return <Vec2>[pm];
  final Vec2 offset = Vec2(-d.y, d.x) * (h / dist);
  final List<Vec2> pts = <Vec2>[pm + offset, pm - offset];
  pts.sort((Vec2 p, Vec2 q) {
    final int byX = p.x.compareTo(q.x);
    return byX != 0 ? byX : p.y.compareTo(q.y);
  });
  if (pick != null && pick >= 0 && pick < pts.length) {
    return <Vec2>[pts[pick]];
  }
  return pts;
}

// ── Self-intersection ───────────────────────────────────────────────────────

/// Whether a closed contour crosses itself. Adjacent edges (sharing an
/// endpoint) and the first/last pair are excluded; the test runs on
/// sampled vertices, so arcs are tessellated at
/// [arcSegmentsPerTurn] per full turn (disclose that when reporting).
bool contourSelfIntersects(Contour2 c, {int arcSegmentsPerTurn = 180}) {
  final List<Vec2> pts = c.sample(arcSegmentsPerTurn: arcSegmentsPerTurn);
  final int n = pts.length;
  if (n < 4) return false;
  for (int i = 0; i < n; i++) {
    final Vec2 a1 = pts[i];
    final Vec2 a2 = pts[(i + 1) % n];
    for (int j = i + 2; j < n; j++) {
      // Skip the edge adjacent to i, and the wrap pair (0, n-1).
      if (i == 0 && j == n - 1) continue;
      final Vec2 b1 = pts[j];
      final Vec2 b2 = pts[(j + 1) % n];
      if (segmentHit(a1, a2, b1, b2) == SegHit.proper) return true;
    }
  }
  return false;
}

// ── Bounds ──────────────────────────────────────────────────────────────────

/// Exact bounding box: line endpoints plus, for arcs, any axis extremes
/// the arc actually passes through.
BBox2 contourBBox(Contour2 c) {
  final List<Vec2> pts = <Vec2>[];
  for (final ContourEdge e in c.edges) {
    if (e.isLine) {
      pts.add(e.line!.start);
      pts.add(e.line!.end);
    } else {
      final GeomArc a = e.arc!;
      pts.add(a.start);
      pts.add(a.end);
      final double lo = math.min(a.startAngle, a.endAngle);
      final double hi = math.max(a.startAngle, a.endAngle);
      for (final double k in <double>[0, math.pi / 2, math.pi, 3 * math.pi / 2]) {
        // Include k if it lies on the swept range (test on a wrapped copy).
        for (final double base in <double>[0, 2 * math.pi, -2 * math.pi]) {
          final double kk = k + base;
          if (kk >= lo - 1e-15 && kk <= hi + 1e-15) {
            pts.add(a.pointAtAngle(kk));
          }
        }
      }
    }
  }
  return BBox2.fromPoints(pts);
}

// ── Orientation and closure ─────────────────────────────────────────────────

/// +1 when the contour encloses positive (CCW) area, −1 for CW, 0 when
/// degenerate.
int contourOrientation(Contour2 c) {
  final double a = contourArea(c);
  if (a > kDegenerateAreaEps) return 1;
  if (a < -kDegenerateAreaEps) return -1;
  return 0;
}

// ── Tessellation with disclosed error ───────────────────────────────────────

/// Sample a contour into a polyline such that every arc's chordal
/// deviation is ≤ [maxError] (metres). Returns the vertices and the
/// worst-case chordal error actually guaranteed by the chosen segment
/// counts — the number exporters print next to sampled geometry.
({List<Vec2> points, double errorBound}) tessellateContour(
  Contour2 c, {
  double maxError = kTessellationTargetM,
  int maxSegmentsPerArc = 720,
}) {
  final List<Vec2> pts = <Vec2>[];
  double worst = 0;
  for (final ContourEdge e in c.edges) {
    if (e.isLine) {
      if (pts.isEmpty) pts.add(e.line!.start);
      pts.add(e.line!.end);
      continue;
    }
    final GeomArc a = e.arc!;
    final double span = a.sweep.abs();
    int segs;
    if (a.radius <= maxError) {
      segs = 1;
    } else {
      // r·(1 − cos(φ/2)) ≤ maxError  →  φ ≤ 2·acos(1 − maxError/r)
      final double ratio = 1 - maxError / a.radius;
      final double maxPhi = ratio <= -1
          ? math.pi
          : 2 * math.acos(ratio.clamp(-1.0, 1.0));
      segs = maxPhi <= 0 ? 1 : (span / maxPhi).ceil();
    }
    if (segs < 1) segs = 1;
    if (segs > maxSegmentsPerArc) segs = maxSegmentsPerArc;
    final double achieved = a.radius * (1 - math.cos(span / (2 * segs)));
    if (achieved > worst) worst = achieved;
    final List<Vec2> part = a.tessellate(segs);
    if (pts.isNotEmpty && (pts.last - part.first).length < 1e-12) {
      pts.addAll(part.skip(1));
    } else {
      pts.addAll(part);
    }
  }
  return (points: pts, errorBound: worst);
}

/// Whether two radii/lengths are equal within [eps].
bool nearEqual(double a, double b, [double eps = kGeomLinearEps]) =>
    (a - b).abs() <= eps;
