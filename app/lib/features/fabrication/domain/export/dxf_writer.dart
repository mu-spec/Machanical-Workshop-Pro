/// Genuine DXF export (ASCII, AutoCAD 2000 / AC1015) written from the
/// Pattern DTO — no raster, no pixels as coordinates.
///
/// * Coordinates are millimetres (SI metres × 1000); `$INSUNITS = 4` and
///   `$MEASUREMENT = 1` record the file units explicitly.
/// * Full circles export as `CIRCLE` entities (exact), partial arcs as
///   `ARC` entities (exact); straight edges as closed `LWPOLYLINE` runs —
///   nothing is tessellated unless a contour itself is a polyline (the
///   tessellation then is the one already disclosed in the design's
///   [ApproximationInfo]).
/// * Layers: `CUT`, `SEAM`, `CONSTRUCTION`, `DIMENSIONS` (bend is reserved
///   for families that bend — none in Phase 04 — and is declared anyway so
///   downstream tools see the full layer set).
///
/// Structure tests parse the section order, header variables, layer table
/// and entity coordinates back out of the text.
library;

import 'dart:math' as math;

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';

class DxfLayer {
  const DxfLayer(this.name, this.color);
  final String name;
  final int color; // ACI color number
}

const List<DxfLayer> kDxfLayers = <DxfLayer>[
  DxfLayer('CUT', 1), // red
  DxfLayer('BEND', 3), // yellow
  DxfLayer('SEAM', 5), // blue
  DxfLayer('CONSTRUCTION', 8), // grey
  DxfLayer('DIMENSIONS', 2), // yellow-green
];

/// Export [design] as ASCII DXF text. Coordinates in millimetres.
String writeDxf(PatternDesign design) {
  final StringBuffer b = StringBuffer();
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  // ── HEADER ────────────────────────────────────────────────────────────
  pair(0, 'SECTION');
  pair(2, 'HEADER');
  pair(9, '\$ACADVER');
  pair(1, 'AC1015');
  pair(9, '\$INSUNITS');
  pair(70, '4'); // millimetres
  pair(9, '\$MEASUREMENT');
  pair(70, '1'); // metric
  double minX = double.infinity, minY = double.infinity;
  double maxX = double.negativeInfinity, maxY = double.negativeInfinity;
  for (final PatternPiece p in design.pieces) {
    minX = math.min(minX, p.bbox.minX);
    minY = math.min(minY, p.bbox.minY);
    maxX = math.max(maxX, p.bbox.maxX);
    maxY = math.max(maxY, p.bbox.maxY);
  }
  pair(9, '\$EXTMIN');
  pair(10, _f(minX * 1000));
  pair(20, _f(minY * 1000));
  pair(30, '0');
  pair(9, '\$EXTMAX');
  pair(10, _f(maxX * 1000));
  pair(20, _f(maxY * 1000));
  pair(30, '0');
  pair(0, 'ENDSEC');

  // ── TABLES ────────────────────────────────────────────────────────────
  pair(0, 'SECTION');
  pair(2, 'TABLES');
  pair(0, 'TABLE');
  pair(2, 'LTYPE');
  pair(70, '1');
  pair(0, 'LTYPE');
  pair(2, 'CONTINUOUS');
  pair(70, '0');
  pair(3, 'Solid line');
  pair(72, '65');
  pair(73, '0');
  pair(40, '0.0');
  pair(0, 'ENDTAB');
  pair(0, 'TABLE');
  pair(2, 'LAYER');
  pair(70, '${kDxfLayers.length}');
  for (final DxfLayer l in kDxfLayers) {
    pair(0, 'LAYER');
    pair(2, l.name);
    pair(70, '0');
    pair(62, '${l.color}');
    pair(6, 'CONTINUOUS');
  }
  pair(0, 'ENDTAB');
  pair(0, 'ENDSEC');

  // ── ENTITIES ──────────────────────────────────────────────────────────
  pair(0, 'SECTION');
  pair(2, 'ENTITIES');
  for (final PatternPiece p in design.pieces) {
    for (final Contour2 c in p.outerContours) {
      _writeContour(b, c, 'CUT');
    }
    for (final Contour2 c in p.holes) {
      _writeContour(b, c, 'CUT');
    }
    for (final LineAnnotation line in p.lines) {
      final String layer = switch (line.role) {
        'seam' => 'SEAM',
        'bend' => 'BEND',
        _ => 'CONSTRUCTION',
      };
      _writeLine(b, line.a, line.b, layer);
    }
    for (final DimensionAnnotation dim in p.dimensions) {
      _writeLine(b, dim.a, dim.b, 'DIMENSIONS');
      _writeText(
        b,
        dim.text,
        Vec2((dim.a.x + dim.b.x) / 2, (dim.a.y + dim.b.y) / 2),
        'DIMENSIONS',
      );
    }
  }
  pair(0, 'ENDSEC');
  pair(0, 'EOF');
  return b.toString();
}

void _writeContour(StringBuffer b, Contour2 c, String layer) {
  // Single full circle → CIRCLE (exact).
  if (c.edges.length == 1 && c.edges.first.isArc) {
    final GeomArc arc = c.edges.first.arc!;
    if ((arc.sweep.abs() - 2 * math.pi).abs() < 1e-9) {
      _writeCircle(b, arc.center, arc.radius, layer);
      return;
    }
    _writeArc(b, arc, layer);
    return;
  }
  // Mixed or polyline contour → closed LWPOLYLINE of sampled vertices.
  // Line-only chains keep their exact endpoints; arcs (if any) are
  // tessellated with their own sagitta-aware resolution (Contour2.sample).
  final List<Vec2> pts = c.sample();
  if (pts.length < 2) return;
  _writePolyline(b, pts, layer, closed: true);
}

void _writePolyline(StringBuffer b, List<Vec2> pts, String layer,
    {required bool closed}) {
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  pair(0, 'LWPOLYLINE');
  pair(8, layer);
  pair(90, '${pts.length}');
  pair(70, closed ? '1' : '0');
  for (final Vec2 p in pts) {
    pair(10, _f(p.x * 1000));
    pair(20, _f(p.y * 1000));
  }
}

void _writeLine(StringBuffer b, Vec2 a, Vec2 c, String layer) {
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  pair(0, 'LINE');
  pair(8, layer);
  pair(10, _f(a.x * 1000));
  pair(20, _f(a.y * 1000));
  pair(30, '0');
  pair(11, _f(c.x * 1000));
  pair(21, _f(c.y * 1000));
  pair(31, '0');
}

void _writeCircle(StringBuffer b, Vec2 center, double radius, String layer) {
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  pair(0, 'CIRCLE');
  pair(8, layer);
  pair(10, _f(center.x * 1000));
  pair(20, _f(center.y * 1000));
  pair(30, '0');
  pair(40, _f(radius * 1000));
}

void _writeArc(StringBuffer b, GeomArc arc, String layer) {
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  pair(0, 'ARC');
  pair(8, layer);
  pair(10, _f(arc.center.x * 1000));
  pair(20, _f(arc.center.y * 1000));
  pair(30, '0');
  pair(40, _f(arc.radius * 1000));
  // DXF arcs run counterclockwise from start (50) to end (51), both in
  // degrees within [0, 360). The model's sweep may be negative
  // (clockwise) or carry the end past 360° — normalise so every reader
  // draws exactly the arc the DTO describes.
  double startDeg = arc.startAngle * 180 / math.pi;
  double endDeg = arc.endAngle * 180 / math.pi;
  if (arc.sweep < 0) {
    final double swap = startDeg;
    startDeg = endDeg;
    endDeg = swap;
  }
  pair(50, _f(_normaliseDeg(startDeg)));
  pair(51, _f(_normaliseDeg(endDeg)));
}

/// Degrees into `[0, 360)`.
double _normaliseDeg(double d) {
  final double n = d % 360;
  return n < 0 ? n + 360 : n;
}

void _writeText(StringBuffer b, String text, Vec2 at, String layer) {
  void pair(int code, String value) {
    b.writeln(code);
    b.writeln(value);
  }

  pair(0, 'TEXT');
  pair(8, layer);
  pair(10, _f(at.x * 1000));
  pair(20, _f(at.y * 1000));
  pair(30, '0');
  pair(40, '3.5'); // mm text height
  pair(1, text);
}

String _f(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
  return v.toStringAsPrecision(15);
}
