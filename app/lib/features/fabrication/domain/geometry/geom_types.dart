/// Core2D geometry types for fabrication patterns: edges (line / arc),
/// closed contours, polylines, bounding boxes and rigid transforms.
///
/// Arcs are kept analytically (centre, radius, sweep) so DXF and PDF can
/// emit true arcs; tessellation is a rendering/export concern with a
/// disclosed error bound, never a substitute for the stored geometry.
/// All coordinates are metres (canonical SI).
library;

import 'dart:math' as math;

import 'vec.dart';

/// A straight edge from [start] to [end].
class GeomLine {
  const GeomLine(this.start, this.end);

  final Vec2 start;
  final Vec2 end;

  double get length => start.distanceTo(end);

  Vec2 get direction => (end - start).normalized();

  /// Point at parameter `t ∈ [0, 1]`.
  Vec2 pointAt(double t) => start.lerp(end, t);

  bool isFinite() => start.isFinite() && end.isFinite();

  @override
  bool operator ==(Object other) =>
      other is GeomLine && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// A circular arc. Sweep is signed: positive = counter-clockwise from
/// [startAngle] to [endAngle]. A full circle is sweep = ±2π (start point
/// equals end point).
class GeomArc {
  GeomArc({
    required this.center,
    required this.radius,
    required this.startAngle,
    required this.sweep,
  })  : assert(radius > 0),
        assert(sweep != 0 && sweep.abs() <= 2 * math.pi + 1e-12);

  final Vec2 center;
  final double radius;
  final double startAngle;
  final double sweep;

  double get endAngle => startAngle + sweep;

  Vec2 get start => _at(startAngle);
  Vec2 get end => _at(endAngle);

  Vec2 _at(double a) => Vec2(
        center.x + radius * math.cos(a),
        center.y + radius * math.sin(a),
      );

  Vec2 pointAtAngle(double a) => _at(a);

  double get length => radius * sweep.abs();

  /// The chord (straight connection) — the deviation of the true arc from
  /// its chord at mid-sweep is the tessellation error bound used by
  /// exporters (`sagitta`).
  GeomLine get chord => GeomLine(start, end);

  /// Exact sagitta (mid-arc deviation from the chord) for this arc.
  double get sagitta => radius * (1 - math.cos((sweep.abs() / 2)));

  /// Sample the arc into [segments] chords. The maximum chordal deviation
  /// of the result is `radius·(1 − cos(|sweep| / (2·segments)))` — callers
  /// disclose that bound next to any sampled output.
  List<Vec2> tessellate(int segments) {
    final int n = segments < 1 ? 1 : segments;
    return List<Vec2>.generate(
      n + 1,
      (int i) => _at(startAngle + sweep * i / n),
      growable: false,
    );
  }

  bool isFinite() =>
      center.isFinite() && radius.isFinite && startAngle.isFinite && sweep.isFinite;

  @override
  bool operator ==(Object other) =>
      other is GeomArc && other.center == center && other.radius == radius &&
      other.startAngle == startAngle && other.sweep == sweep;

  @override
  int get hashCode => Object.hash(center, radius, startAngle, sweep);
}

/// One edge of a contour: exactly one of line or arc. Arcs carry their own
/// radius/sweep so exporters never re-derive curvature from points.
class ContourEdge {
  ContourEdge.line(Vec2 a, Vec2 b) : this._(line: GeomLine(a, b));

  ContourEdge.arc({
    required Vec2 center,
    required double radius,
    required double startAngle,
    required double sweep,
  }) : this._(
          arc: GeomArc(
            center: center,
            radius: radius,
            startAngle: startAngle,
            sweep: sweep,
          ),
        );

  ContourEdge._({this.line, this.arc});

  final GeomLine? line;
  final GeomArc? arc;

  bool get isLine => line != null;
  bool get isArc => arc != null;

  Vec2 get start => line?.start ?? arc!.start;
  Vec2 get end => line?.end ?? arc!.end;

  double get length => line?.length ?? arc!.length;

  @override
  bool operator ==(Object other) =>
      other is ContourEdge && other.line == line && other.arc == arc;

  @override
  int get hashCode => Object.hash(line, arc);
}

/// A contour: an ordered edge chain. When [closed] the end of the last
/// edge must meet the start of the first within `kClosureEps`.
class Contour2 {
  Contour2(this.edges, {this.closed = true, this.role = ContourRole.cut});

  /// Convenience: a closed polygon from points (chain of lines).
  Contour2.polygon(List<Vec2> points, {this.role = ContourRole.cut})
      : edges = <ContourEdge>[
          for (int i = 0; i < points.length; i++)
            ContourEdge.line(points[i], points[(i + 1) % points.length]),
        ],
        closed = true;

  final List<ContourEdge> edges;
  final bool closed;

  /// What this contour means in the drawing (cut, hole, seam, bend,
  /// construction, reference) — drives layers in DXF and line styles in
  /// the 2D preview.
  final ContourRole role;

  /// Sampled vertices of the contour (arcs tessellated at their own
  /// sagitta-aware resolution). Used for area, bbox and hit-testing;
  /// exporters prefer the analytic edges.
  List<Vec2> sample({int arcSegmentsPerTurn = 180}) {
    final List<Vec2> pts = <Vec2>[];
    for (final ContourEdge edge in edges) {
      if (edge.isLine) {
        if (pts.isEmpty) pts.add(edge.start);
        pts.add(edge.end);
      } else {
        final GeomArc arc = edge.arc!;
        final double span = arc.sweep.abs();
        final int segs = math.max(
          1,
          (span / (2 * math.pi) * arcSegmentsPerTurn).ceil(),
        );
        final List<Vec2> part = arc.tessellate(segs);
        // Drop the duplicated joint point.
        if (pts.isNotEmpty && (pts.last - part.first).length < 1e-12) {
          pts.addAll(part.skip(1));
        } else {
          pts.addAll(part);
        }
      }
    }
    return pts;
  }

  double get length =>
      edges.fold<double>(0, (double sum, ContourEdge e) => sum + e.length);

  bool get isFinite =>
      edges.isNotEmpty && edges.every((ContourEdge e) => e.start.isFinite() && e.end.isFinite());

  @override
  bool operator ==(Object other) {
    if (other is! Contour2 || other.closed != closed || other.role != role ||
        other.edges.length != edges.length) return false;
    for (int i = 0; i < edges.length; i++) {
      if (other.edges[i] != edges[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(closed, role, Object.hashAll(edges));

  /// Distance between last edge end and first edge start (0 for a
  /// perfectly closed chain).
  double get closureError {
    if (edges.isEmpty) return double.infinity;
    return edges.last.end.distanceTo(edges.first.start);
  }
}

/// Role of a contour or line in a pattern — maps to DXF layers and to the
/// preview's line styles. Cut geometry is visually and structurally
/// separate from seam, bend and construction references.
enum ContourRole {
  /// Material cutting outline (outer contour).
  cut,

  /// Internal opening (hole) inside a cut outline.
  hole,

  /// Longitudinal seam / weld reference line.
  seam,

  /// Bend reference line (future bend operations).
  bend,

  /// Construction / dimensioning geometry — never cut.
  construction,

  /// Reference geometry carried for context (e.g. the main-pipe opening
  /// profile of a T-branch) — explicitly not part of this piece's cut.
  reference,
}

/// Axis-aligned bounding box.
class BBox2 {
  const BBox2({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  static BBox2 fromPoints(Iterable<Vec2> pts) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final Vec2 p in pts) {
      if (p.x < minX) minX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.x > maxX) maxX = p.x;
      if (p.y > maxY) maxY = p.y;
    }
    return BBox2(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }

  /// Bounding box of several boxes.
  static BBox2 union(Iterable<BBox2> boxes) {
    double minX = double.infinity, minY = double.infinity;
    double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
    for (final BBox2 b in boxes) {
      if (b.minX < minX) minX = b.minX;
      if (b.minY < minY) minY = b.minY;
      if (b.maxX > maxX) maxX = b.maxX;
      if (b.maxY > maxY) maxY = b.maxY;
    }
    return BBox2(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }

  double get width => maxX - minX;
  double get height => maxY - minY;
  Vec2 get center => Vec2((minX + maxX) / 2, (minY + maxY) / 2);

  BBox2 expandedBy(double m) => BBox2(
        minX: minX - m,
        minY: minY - m,
        maxX: maxX + m,
        maxY: maxY + m,
      );

  bool contains(Vec2 p, {double slack = 0}) =>
      p.x >= minX - slack && p.x <= maxX + slack &&
      p.y >= minY - slack && p.y <= maxY + slack;

  bool get isFinite =>
      minX.isFinite && minY.isFinite && maxX.isFinite && maxY.isFinite;
}

/// Rigid transform (rotation + translation; uniform scale allowed for
/// laying out pieces side by side on a sheet).
class Xform2 {
  const Xform2({this.rotation = 0, this.translation = Vec2.zero, this.scale = 1});

  final double rotation;
  final Vec2 translation;
  final double scale;

  Vec2 apply(Vec2 p) =>
      (p * scale).rotated(rotation) + translation;

  Xform2 then(Xform2 next) => Xform2(
        rotation: next.rotation + rotation,
        translation: next.apply(translation),
        scale: next.scale * scale,
      );
}
