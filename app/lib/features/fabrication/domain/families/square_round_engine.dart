import 'dart:math' as math;

import '../geometry/geom_tolerance.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

/// F06 — square-to-round (square inlet → circular outlet transition).
///
/// Validation (exact): positive square side, outlet diameter and height;
/// thickness below both; outlet offset within the inlet footprint.
///
/// v1 capability boundary (honest refusal): the flat pattern for this
/// transition is NOT produced. The surface has non-zero Gaussian curvature,
/// so no exact development exists; every tried unfold (corner-fan,
/// fixed-square strip, mid-ring strip) either distorted the metric beyond
/// fabrication tolerance or folded the outline. This engine validates the
/// inputs, exposes the exact 3-D reference mesh and the exact surface area
/// (Heron sum over the true mesh triangles), and REFUSES pattern generation
/// with a capability reason instead of emitting an unverified outline, per
/// the Phase 04 rule to refuse unsupported configurations honestly. This is
/// a documented v1 limitation; a verified unfold method is deferred.
class SquareRoundEngine implements FabricationEngine {
  const SquareRoundEngine();

  @override
  String get familyId => 'squareRound';

  @override
  String get engineId => 'f06-square-round';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final Map<String, double> c = request.canonical;
    final double? sq = c['square'];
    final double? d = c['D'];
    final double? h = c['H'];
    final double off = c['offset'] ?? 0.0;
    final double t = request.thicknessM;
    if (sq == null || d == null || h == null) {
      return invalidOutcome(<ValidationIssue>[
        if (sq == null) badField('square', 'required', 'Square side is required.'),
        if (d == null) badField('D', 'required', 'Outlet diameter is required.'),
        if (h == null) badField('H', 'required', 'Height is required.'),
      ]);
    }
    final List<ValidationIssue> issues = <ValidationIssue>[];
    if (sq <= 0) {
      issues.add(badField('square', 'range', 'Square side must be positive.'));
    }
    if (d <= 0) {
      issues.add(badField('D', 'range', 'Outlet diameter must be positive.'));
    }
    if (h <= 0) {
      issues.add(badField('H', 'range', 'Height must be positive.'));
    }
    if (t < 0) {
      issues.add(badField('t', 'range', 'Thickness cannot be negative.'));
    }
    if (t > 0 && t >= math.min(sq, d)) {
      issues.add(badField(
        't',
        'domain',
        'Thickness must be smaller than both the square side and the outlet diameter.',
      ));
    }
    if (math.abs(off) > 1e-12 && math.abs(off) + d / 2 > sq / 2 + kGeomLinearEps) {
      issues.add(badField(
        'offset',
        'domain',
        'The outlet offset keeps the outlet outside the inlet footprint.',
      ));
    }
    final double sn = sq - t;
    final double rn = (d - t) / 2;
    if ((sq > 0 && d > 0 && t >= 0) && (sn <= 0 || rn <= 0)) {
      issues.add(badField(
        't',
        'domain',
        'Neutral dimensions are non-positive for this thickness.',
      ));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    // Valid input: the exact reference geometry is available, but the flat
    // pattern is refused at v1 (see class docs).
    return GenerationOutcome.refuse(
      'Square-to-round flat patterns are not generated in this build: the '
      'transition surface is not exactly developable and no unfold method '
      'met the accuracy bar, so no outline is emitted. Inputs are validated '
      'and the exact 3-D reference mesh and surface area remain available.',
      issues: <ValidationIssue>[
        badField('square', 'capability',
            'Flat pattern generation for square-to-round is unavailable in this build.'),
      ],
    );
  }

  /// Exact surface area of the reference mesh (Heron sum over the corner-fan
  /// triangulation of the true 3-D surface). Independent of any flat
  /// placement — used for documentation and future BOM enablement.
  static double surfaceAreaM2({
    required double square,
    required double diameter,
    required double height,
    double offset = 0,
    double thicknessM = 0,
  }) {
    final double sn = square - thicknessM;
    final double rn = (diameter - thicknessM) / 2;
    if (sn <= 0 || rn <= 0 || height <= 0) return 0;
    const double chordErr = 5e-5;
    final double ratio = 1 - chordErr / rn;
    int m = math.max(16, math.ceil(math.pi / math.acos(ratio.clamp(-1.0, 1.0))));
    m = m + (8 - m % 8);
    if (m > 720) m = 720;
    final int qh = m ~/ 4;
    final List<double> th = <double>[for (int i = 0; i <= m; i++) 2 * math.pi * i / m];
    final List<Vec3> c3 = <Vec3>[
      for (final double a in th) Vec3(offset + rn * math.cos(a), rn * math.sin(a), height),
    ];
    final List<Vec3> k3 = <Vec3>[
      for (int k = 0; k < 4; k++)
        Vec3(
          (sn / 2) * math.sqrt(2) * math.cos(math.pi / 4 + k * math.pi / 2),
          (sn / 2) * math.sqrt(2) * math.sin(math.pi / 4 + k * math.pi / 2),
          0,
        ),
    ];
    double d3(Vec3 u, Vec3 v) => (u - v).length();
    double heron(double a, double b, double c) {
      final double s = (a + b + c) / 2;
      final double v = s * (s - a) * (s - b) * (s - c);
      return v > 0 ? math.sqrt(v) : 0;
    }

    final int i45 = m ~/ 8;
    final int i135 = i45 + qh;
    double total = heron(d3(k3[0], k3[1]), d3(k3[0], c3[i135]), d3(k3[1], c3[i135]));
    for (int i = i45; i < i135; i++) {
      total += heron(d3(k3[0], c3[i]), d3(k3[0], c3[i + 1]), d3(c3[i], c3[i + 1]));
    }
    for (int k = 1; k <= 3; k++) {
      final int iArc0 = (i45 + k * qh) % m;
      final int iArc1 = (i45 + (k + 1) * qh) % m;
      final int kn = (k + 1) % 4;
      total += heron(d3(k3[k], k3[kn]), d3(k3[k], c3[iArc1]), d3(k3[kn], c3[iArc1]));
      int idx = iArc0;
      while (idx != iArc1) {
        final int nxt = (idx + 1) % m;
        total += heron(d3(k3[k], c3[idx]), d3(k3[k], c3[nxt]), d3(c3[idx], c3[nxt]));
        idx = nxt;
      }
    }
    return total;
  }

  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? sq = design.canonicalDims['square'];
    final double? d = design.canonicalDims['D'];
    final double? h = design.canonicalDims['H'];
    final double off = design.canonicalDims['offset'] ?? 0.0;
    if (sq == null || d == null || h == null) return const <Vec3>[];
    final double t = design.thicknessM;
    final double rn = (d - t) / 2;
    final List<Vec3> pts = <Vec3>[];
    const int n = 36;
    for (int i = 0; i < n; i++) {
      final double a = 2 * math.pi * i / n;
      final double mm = math.max(math.abs(math.cos(a)), math.abs(math.sin(a)));
      final double r = ((sq - t) / 2) / mm;
      pts.add(Vec3(r * math.cos(a), r * math.sin(a), 0));
    }
    for (int i = 0; i < n; i++) {
      final double a = 2 * math.pi * i / n;
      pts.add(Vec3(off + rn * math.cos(a), rn * math.sin(a), h));
    }
    return pts;
  }
}
