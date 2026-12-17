/// F05 — Hopper: a box transition (top rectangle → outlet rectangle,
/// concentric) developed as **four exact planar trapezoid panels**.
///
/// Method and equations (canonical SI, verified by independent fixtures
/// in `hopper_engine_test.dart`):
///
///  * Every side face is planar: each pair of facing edges (top and
///    outlet) are parallel — two parallel lines always define a plane —
///    so all four panels unfold **exactly** (no tessellation, no
///    approximation).
///  * The four legs are congruent:
///      `c = √(Δx² + Δy² + H²)`, `Δx = (topW − outletW)/2`,
///      `Δy = (topD − outletD)/2`
///    and adjacent panels mate along identical leg lengths.
///  * Front/back panel: parallel sides `topW` (a) and `outletW` (b);
///    left/right panel: `topD` and `outletD`. Isoceles trapezoid with
///    corner offset `x₁ = (b − a)/2` and face height
///      `h = √(c² − x₁²)`  (equals `√(Δy² + H²)` / `√(Δx² + H²)`).
///  * Each panel is its own pattern piece (four pieces per hopper) —
///    matching how a hopper is actually cut and welded.
///  * No seam allowance: family rules mark seam as not applicable
///    (panels join edge-to-edge at the legs); kerf stays metadata.
///
/// Source note: planar-face development of a rectangular box transition;
/// fixtures computed independently in Python.
library;

import 'dart:math' as math;

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

class HopperEngine implements FabricationEngine {
  const HopperEngine();

  @override
  String get familyId => 'hopper';

  @override
  String get engineId => 'f05-hopper';

  @override
  int get engineVersion => 2;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? topW = request.canonical['topW'];
    final double? topD = request.canonical['topD'];
    final double? outW = request.canonical['outletW'];
    final double? outD = request.canonical['outletD'];
    final double? h = request.canonical['H'];

    if (topW == null || !topW.isFinite || topW <= 0) {
      issues.add(badField('topW', 'range', 'Top width must be greater than zero.'));
    }
    if (topD == null || !topD.isFinite || topD <= 0) {
      issues.add(badField('topD', 'range', 'Top depth must be greater than zero.'));
    }
    if (outW == null || !outW.isFinite || outW <= 0) {
      issues.add(badField(
          'outletW', 'range', 'Outlet width must be greater than zero.'));
    }
    if (outD == null || !outD.isFinite || outD <= 0) {
      issues.add(badField(
          'outletD', 'range', 'Outlet depth must be greater than zero.'));
    }
    if (h == null || !h.isFinite || h <= 0) {
      issues.add(badField('H', 'range', 'Height must be greater than zero.'));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double w1 = topW!, d1 = topD!, w2 = outW!, d2 = outD!, height = h!;
    final double dx = (w1 - w2) / 2;
    final double dy = (d1 - d2) / 2;
    final double leg = math.sqrt(dx * dx + dy * dy + height * height);
    if (!leg.isFinite || leg <= 0) {
      issues.add(const ValidationIssue(
          code: 'geometry',
          message: 'These dimensions produce a degenerate panel.'));
      return invalidOutcome(issues);
    }

    // (a, b) = parallel sides; x1 = corner offset; h = face height.
    // Panels: front/back use the widths; left/right use the depths.
    List<(String, double, double, double)> panels =
        <(String, double, double, double)>[
      ('Front panel', w1, w2, dy),
      ('Back panel', w1, w2, dy),
      ('Right panel', d1, d2, dx),
      ('Left panel', d1, d2, dx),
    ];

    final double gap = math.max(0.005, 0.05 * math.max(w1, d1));
    double xCursor = 0;
    final List<PatternPiece> pieces = <PatternPiece>[];
    int index = 0;
    for (final (String label, double a, double b, double otherDelta)
        in panels) {
      final double x1 = (b - a) / 2;
      // The wider edge extends left by -x1; place the actual leftmost
      // point at the row cursor rather than overlapping the previous panel.
      final double originX = xCursor - math.min(0.0, x1);
      final double faceH = math.sqrt(leg * leg - x1 * x1);
      // Closed-form identity: faceH == √(otherDelta² + H²) — held as a
      // debug assertion (active under `flutter test`) and asserted with
      // explicit numbers in the fixtures.
      assert(
        (faceH - math.sqrt(otherDelta * otherDelta + height * height))
                .abs() <
            1e-12,
        'panel face height identity',
      );
      if (!(faceH > 0) || !faceH.isFinite) {
        issues.add(const ValidationIssue(
            code: 'geometry',
            message: 'A panel face height collapses to zero.'));
        return invalidOutcome(issues);
      }
      // Outline in local panel coordinates (CCW), then shifted by xCursor.
      final List<Vec2> pts = <Vec2>[
        Vec2(originX + 0, 0),
        Vec2(originX + b, 0),
        Vec2(originX + x1 + a, faceH), // top edge has length a
        Vec2(originX + x1, faceH),
      ];
      final Contour2 outer = Contour2.polygon(pts, role: ContourRole.cut);
      final List<DimensionAnnotation> dims = <DimensionAnnotation>[
        DimensionAnnotation(
          a: Vec2(originX, -faceH * 0.1),
          b: Vec2(originX + b, -faceH * 0.1),
          text: formatMm(b),
          kind: 'length',
        ),
        DimensionAnnotation(
          a: Vec2(originX + x1, faceH + faceH * 0.1),
          b: Vec2(originX + x1 + a, faceH + faceH * 0.1),
          text: formatMm(a),
          kind: 'length',
        ),
        DimensionAnnotation(
          a: Vec2(originX + x1, faceH),
          b: Vec2(originX, 0),
          text: formatMm(leg),
          kind: 'length',
        ),
      ];
      final double localWidth = pts.map((Vec2 p) => p.x).reduce(math.max) -
          pts.map((Vec2 p) => p.x).reduce(math.min);
      pieces.add(buildPiece(
        pieceId: '${request.designId}-p${index + 1}',
        label: label,
        index: index,
        outer: <Contour2>[outer],
        dimensions: dims,
      ));
      xCursor += localWidth + gap;
      index++;
    }

    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: pieces,
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: const ApproximationInfo(), // exact planar panels
      references: <String>[
        'Method: planar-face development — each hopper side is bounded by '
            'two parallel edges (top and outlet), so every panel is an '
            'exact isoceles trapezoid; no numerical approximation is '
            'involved.',
        'Convention: dimensions are outside measurements; the four legs '
            'are congruent at √(Δx² + Δy² + H²), which is what adjacent '
            'panels share when welded.',
        'Verification: independent Python fixture '
            '(top 600×400, outlet 300×200, H=500 mm).',
      ],
      notes: <String>[
        'Leg length (shared by all four panels) = ${formatMm(leg)}; '
            'Δx = ${formatMm(dx)}, Δy = ${formatMm(dy)}.',
        'Four panels are cut individually and welded edge-to-edge along '
            'the legs — no seam allowance applies to this family.',
        'Kerf width is metadata only in Phase 04 (applied once by the '
            'Cutting Optimizer).',
      ],
    );

    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  /// Display mesh: four panel quads at the true3D corners.
  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? w1 = design.canonicalDims['topW'];
    final double? d1 = design.canonicalDims['topD'];
    final double? w2 = design.canonicalDims['outletW'];
    final double? d2 = design.canonicalDims['outletD'];
    final double? h = design.canonicalDims['H'];
    if (w1 == null || d1 == null || w2 == null || d2 == null || h == null) {
      return const <Vec3>[];
    }
    // Top rectangle (z = h) and outlet rectangle (z = 0), centred.
    final List<Vec3> top = <Vec3>[
      Vec3(-w1 / 2, -d1 / 2, h),
      Vec3(w1 / 2, -d1 / 2, h),
      Vec3(w1 / 2, d1 / 2, h),
      Vec3(-w1 / 2, d1 / 2, h),
    ];
    final List<Vec3> bot = <Vec3>[
      Vec3(-w2 / 2, -d2 / 2, 0),
      Vec3(w2 / 2, -d2 / 2, 0),
      Vec3(w2 / 2, d2 / 2, 0),
      Vec3(-w2 / 2, d2 / 2, 0),
    ];
    final List<Vec3> tris = <Vec3>[];
    for (int i = 0; i < 4; i++) {
      final int j = (i + 1) % 4;
      // Quad (top_i, top_j, bot_j, bot_i).
      tris.addAll(<Vec3>[top[i], top[j], bot[j], top[i], bot[j], bot[i]]);
    }
    return tris;
  }
}
