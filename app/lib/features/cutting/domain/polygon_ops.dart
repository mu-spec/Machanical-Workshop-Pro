/// Polygon geometry and validation for `cutPolygon` nesting (Phase 08).
///
/// Everything here is independent of the solver: job input validation,
/// contour sanity (closed, finite, non-zero area, no self-intersection,
/// winding), point-in-polygon, segment intersection, boundary clearance
/// and containment. The solver consumes these primitives; the plan
/// validator re-derives its own checks from the same maths so a solver
/// bug cannot self-certify.
///
/// All coordinates are SI metres, flat `[x, y, x, y, …]` lists, closed
/// implicitly (last vertex connects to the first).
library;

import 'dart:math' as math;

/// A validation problem with a machine code (tests assert codes, UI
/// shows messages).
class PolygonIssue {
  const PolygonIssue(this.code, this.message, {this.pieceId});

  final String code;
  final String message;
  final String? pieceId;

  @override
  String toString() => 'PolygonIssue($code: $message)';
}

class PolygonOps {
  PolygonOps._();

  static const double _eps = 1e-12;

  /// Signed area (m²) — positive when counter-clockwise.
  static double signedArea(List<double> pts) {
    double a = 0;
    final int n = pts.length ~/ 2;
    for (int i = 0; i < n; i++) {
      final int j = (i + 1) % n;
      a += pts[i * 2] * pts[j * 2 + 1] - pts[j * 2] * pts[i * 2 + 1];
    }
    return a / 2;
  }

  static double area(List<double> pts) => signedArea(pts).abs();

  static double perimeter(List<double> pts) {
    double p = 0;
    final int n = pts.length ~/ 2;
    for (int i = 0; i < n; i++) {
      final int j = (i + 1) % n;
      p += _hypot(
          pts[j * 2] - pts[i * 2], pts[j * 2 + 1] - pts[i * 2 + 1]);
    }
    return p;
  }

  /// Returns a CCW copy (flips when the input is clockwise). The input
  /// itself is never mutated — validators still see the original.
  static List<double> ensureCcw(List<double> pts) {
    if (signedArea(pts) < 0) {
      final List<double> out = List<double>.from(pts);
      final int n = out.length ~/ 2;
      final List<double> flipped = List<double>.filled(out.length, 0);
      for (int i = 0; i < n; i++) {
        flipped[i * 2] = out[(n - 1 - i) * 2];
        flipped[i * 2 + 1] = out[(n - 1 - i) * 2 + 1];
      }
      return flipped;
    }
    return pts;
  }

  static bool allFinite(List<double> pts) {
    for (final double v in pts) {
      if (!v.isFinite) {
        return false;
      }
    }
    return true;
  }

  /// Proper segment intersection (shared endpoints do NOT count —
  /// adjacent polygon edges are allowed to touch).
  static bool segmentsIntersect(
    double ax, double ay, double bx, double by,
    double cx, double cy, double dx, double dy,
  ) {
    int orient(double px, double py, double qx, double qy, double rx,
        double ry) {
      final double v = (qy - py) * (rx - qx) - (qx - px) * (ry - qy);
      if (v.abs() < 1e-15) return 0;
      return v > 0 ? 1 : -1;
    }

    final int o1 = orient(ax, ay, bx, by, cx, cy);
    final int o2 = orient(ax, ay, bx, by, dx, dy);
    final int o3 = orient(cx, cy, dx, dy, ax, ay);
    final int o4 = orient(cx, cy, dx, dy, bx, by);
    if (o1 != o2 && o3 != o4) return true;

    // Collinear overlap cases (rare for our inputs, handled honestly).
    bool onSegment(double px, double py, double qx, double qy, double rx,
        double ry) {
      return math.min(px, qx) - 1e-12 <= rx &&
          rx <= math.max(px, qx) + 1e-12 &&
          math.min(py, qy) - 1e-12 <= ry &&
          ry <= math.max(py, qy) + 1e-12;
    }

    if (o1 == 0 && onSegment(ax, ay, bx, by, cx, cy)) return true;
    if (o2 == 0 && onSegment(ax, ay, bx, by, dx, dy)) return true;
    if (o3 == 0 && onSegment(cx, cy, dx, dy, ax, ay)) return true;
    if (o4 == 0 && onSegment(cx, cy, dx, dy, bx, by)) return true;
    return false;
  }

  /// True when any non-adjacent edge pair crosses. Runs in O(n²) —
  /// contours here are bounded (≤ kMaxContourVertices).
  static bool isSelfIntersecting(List<double> pts) {
    final int n = pts.length ~/ 2;
    for (int i = 0; i < n; i++) {
      final int i2 = (i + 1) % n;
      for (int j = i + 1; j < n; j++) {
        final int j2 = (j + 1) % n;
        // skip adjacent edges (they share a vertex)
        if (j == i || j2 == i || j == i2) continue;
        if (i == 0 && j2 == 0) continue; // wrap adjacency
        if (segmentsIntersect(
          pts[i * 2], pts[i * 2 + 1], pts[i2 * 2], pts[i2 * 2 + 1],
          pts[j * 2], pts[j * 2 + 1], pts[j2 * 2], pts[j2 * 2 + 1],
        )) {
          return true;
        }
      }
    }
    return false;
  }

  /// Even-odd point-in-polygon (boundary counts as inside).
  static bool pointInPolygon(double x, double y, List<double> pts) {
    bool inside = false;
    final int n = pts.length ~/ 2;
    for (int i = 0, j = n - 1; i < n; j = i++) {
      final double xi = pts[i * 2], yi = pts[i * 2 + 1];
      final double xj = pts[j * 2], yj = pts[j * 2 + 1];
      final bool hit = ((yi > y) != (yj > y)) &&
          (x < (xj - xi) * (y - yi) / ((yj - yi) + _eps) + xi);
      if (hit) inside = !inside;
    }
    return inside;
  }

  static bool polygonInsideRect(
    List<double> pts, double minX, double minY, double maxX, double maxY,
  ) {
    const double tol = 1e-9;
    for (int i = 0; i < pts.length; i += 2) {
      if (pts[i] < minX - tol ||
          pts[i] > maxX + tol ||
          pts[i + 1] < minY - tol ||
          pts[i + 1] > maxY + tol) {
        return false;
      }
    }
    return true;
  }

  /// Minimum distance between the two polygon BOUNDARIES (metres).
  /// When the polygons are disjoint this equals the set distance — the
  /// basis for the clearance check.
  static double boundaryDistance(List<double> a, List<double> b) {
    double best = double.infinity;
    final int na = a.length ~/ 2;
    final int nb = b.length ~/ 2;
    for (int i = 0; i < na; i++) {
      final int i2 = (i + 1) % na;
      final double ax1 = a[i * 2], ay1 = a[i * 2 + 1];
      final double ax2 = a[i2 * 2], ay2 = a[i2 * 2 + 1];
      for (int j = 0; j < nb; j++) {
        final int j2 = (j + 1) % nb;
        final double bx1 = b[j * 2], by1 = b[j * 2 + 1];
        final double bx2 = b[j2 * 2], by2 = b[j2 * 2 + 1];
        final double d = segmentDistance(
            ax1, ay1, ax2, ay2, bx1, by1, bx2, by2);
        if (d < best) best = d;
        if (best <= 0) return 0;
      }
    }
    return best;
  }

  /// Minimum distance between two segments (0 when they intersect).
  static double segmentDistance(
    double ax, double ay, double bx, double by,
    double cx, double cy, double dx, double dy,
  ) {
    if (segmentsIntersect(ax, ay, bx, by, cx, cy, dx, dy)) {
      return 0;
    }
    return math.min(
      math.min(
        pointSegmentDistance(ax, ay, cx, cy, dx, dy),
        pointSegmentDistance(bx, by, cx, cy, dx, dy),
      ),
      math.min(
        pointSegmentDistance(cx, cy, ax, ay, bx, by),
        pointSegmentDistance(dx, dy, ax, ay, bx, by),
      ),
    );
  }

  static double pointSegmentDistance(
      double px, double py, double ax, double ay, double bx, double by) {
    final double dx = bx - ax;
    final double dy = by - ay;
    final double len2 = dx * dx + dy * dy;
    if (len2 < _eps) {
      return _hypot(px - ax, py - ay);
    }
    double t = ((px - ax) * dx + (py - ay) * dy) / len2;
    t = t.clamp(0.0, 1.0);
    return _hypot(px - (ax + t * dx), py - (ay + t * dy));
  }

  /// Collision test with required clearance [gap]: true when the two
  /// placements are too close or overlapping. Uses true boundary
  /// distance plus containment — NEVER a bounding-box substitution.
  static bool collides(List<double> a, List<double> b, double gap) {
    // Cheap bbox prefilter (only a rejection filter — never the answer).
    final _Box ba = _boxOf(a);
    final _Box bb = _boxOf(b);
    if (ba.minX - gap > bb.maxX ||
        bb.minX - gap > ba.maxX ||
        ba.minY - gap > bb.maxY ||
        bb.minY - gap > ba.maxY) {
      return false;
    }
    // Containment (either way) is a collision regardless of distance.
    if (pointInPolygon(a[0], a[1], b) || pointInPolygon(b[0], b[1], a)) {
      return true;
    }
    final double d = boundaryDistance(a, b);
    return d < gap - 1e-9;
  }

  static _Box _boxOf(List<double> pts) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (int i = 0; i < pts.length; i += 2) {
      if (pts[i] < minX) minX = pts[i];
      if (pts[i] > maxX) maxX = pts[i];
      if (pts[i + 1] < minY) minY = pts[i + 1];
      if (pts[i + 1] > maxY) maxY = pts[i + 1];
    }
    return _Box(minX, minY, maxX, maxY);
  }

  static List<double> bboxOf(List<double> pts) {
    final _Box b = _boxOf(pts);
    return <double>[b.minX, b.minY, b.maxX, b.maxY];
  }

  static List<double> rotate(List<double> pts, double radians) {
    final double c = math.cos(radians);
    final double s = math.sin(radians);
    final List<double> out = List<double>.filled(pts.length, 0);
    for (int i = 0; i < pts.length; i += 2) {
      final double x = pts[i];
      final double y = pts[i + 1];
      out[i] = x * c - y * s;
      out[i + 1] = x * s + y * c;
    }
    return out;
  }

  static List<double> translate(List<double> pts, double dx, double dy) {
    final List<double> out = List<double>.filled(pts.length, 0);
    for (int i = 0; i < pts.length; i += 2) {
      out[i] = pts[i] + dx;
      out[i + 1] = pts[i + 1] + dy;
    }
    return out;
  }

  static List<List<double>> translateHoles(
      List<List<double>> holes, double dx, double dy) => holes
      .map((List<double> h) => translate(h, dx, dy))
      .toList(growable: false);

  static List<List<double>> rotateHoles(
          List<List<double>> holes, double radians) =>
      holes
          .map((List<double> h) => rotate(h, radians))
          .toList(growable: false);

  /// Contour sanity for one piece outline. Returns issue codes:
  /// `too-few-vertices`, `odd-length`, `non-finite`, `zero-area`,
  /// `self-intersecting`, `too-large`.
  static List<PolygonIssue> validateContour(
    List<double>? pts, {
    String? pieceId,
    double minAreaM2 = 1e-6,
    int maxVertices = 400,
  }) {
    final List<PolygonIssue> issues = <PolygonIssue>[];
    if (pts == null || pts.length < 6) {
      issues.add(PolygonIssue('too-few-vertices',
          'Outline needs at least3 vertices.', pieceId: pieceId));
      return issues;
    }
    if (pts.length.isOdd) {
      issues.add(PolygonIssue(
          'odd-length', 'Outline has an unmatched coordinate.',
          pieceId: pieceId));
      return issues;
    }
    if (!allFinite(pts)) {
      issues.add(PolygonIssue(
          'non-finite', 'Outline contains a non-finite coordinate.',
          pieceId: pieceId));
      return issues;
    }
    final int n = pts.length ~/ 2;
    if (n > maxVertices) {
      issues.add(PolygonIssue('too-large',
          'Outline has $n vertices (limit $maxVertices).',
          pieceId: pieceId));
      return issues;
    }
    final double a = signedArea(pts).abs();
    if (a < minAreaM2) {
      issues.add(PolygonIssue('zero-area',
          'Outline area ${a.toStringAsFixed(8)} m² is below the minimum.',
          pieceId: pieceId));
      return issues;
    }
    if (isSelfIntersecting(pts)) {
      issues.add(PolygonIssue(
          'self-intersecting', 'Outline crosses itself.',
          pieceId: pieceId));
      return issues;
    }
    return issues;
  }
}

class _Box {
  _Box(this.minX, this.minY, this.maxX, this.maxY);
  final double minX, minY, maxX, maxY;
}

// Euclidean length in the existing planar metre coordinate system.
double _hypot(double x, double y) => math.sqrt(x * x + y * y);
