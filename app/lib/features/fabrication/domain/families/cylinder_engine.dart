/// F01 — Cylinder: the development of a right circular cylinder is a
/// rectangle.
///
/// Method and equations (canonical SI, verified by independent fixtures
/// in `cylinder_engine_test.dart`):
///
///  * The entered **diameter is the outside diameter** (documented
///    convention; the reference diagram labels it). The pattern is
///    developed on the **neutral (mid-wall) surface**:
///      `Dn = D − t`,  `Lp = π · Dn`
///    so wall thickness is compensated exactly once, analytically.
///  * Three distinct profiles are reported for cross-checking:
///      outer `π·D`, neutral `π·(D − t)`, inner `π·(D − 2t)`.
///  * Seam allowance `S` (when enabled) extends the pattern length once:
///      `W = π·Dn + S` — a lap allowance, never kerf, never applied
///      twice (the DTO records `contourAdjustments: ['seam']`).
///  * Pattern rectangle: `W × L` where `L` is the axial length field.
///
/// Source note: classical sheet-metal development (rectangle from a
/// developed neutral circumference); no external table is used — the
/// fixture values are computed independently in Python and hard-coded in
/// the test file.
library;

import 'dart:math' as math;

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

class CylinderEngine implements FabricationEngine {
  const CylinderEngine();

  @override
  String get familyId => 'cylinder';

  @override
  String get engineId => 'f01-cylinder';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? d = request.canonical['D'];
    final double? axial = request.canonical['L'];
    final double seam = request.allowances.seamOverlapM;
    final double t = request.thicknessM;

    if (d == null || !d.isFinite || d <= 0) {
      issues.add(badField('D', 'range', 'Diameter must be greater than zero.'));
    }
    if (axial == null || !axial.isFinite || axial <= 0) {
      issues.add(badField('L', 'range', 'Length must be greater than zero.'));
    }
    if (!t.isFinite || t < 0 || (d != null && d > 0 && t >= d / 2)) {
      issues.add(badField(
        't',
        'range',
        'Thickness must be non-negative and less than half the diameter.',
      ));
    }
    if (!seam.isFinite || seam < 0) {
      issues.add(const ValidationIssue(
        code: 'seam',
        message: 'Seam allowance cannot be negative.',
      ));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double diameter = d!;
    final double length = axial!;
    final double seamM = request.allowances.seamEnabled ? seam : 0.0;

    // Neutral (mid-wall) development — the single source of truth.
    final double dn = diameter - t;
    final double circumference = math.pi * dn;
    final double width = circumference + seamM;

    // Seam line: where the far edge lands when rolled (at the start of
    // the lap strip). 'left' mirrors the strip to the other side.
    final bool stripAtStart =
        request.selects['seamPosition'] == 'left' && seamM > 0;
    final double seamX = stripAtStart ? circumference : seamM;

    // Outline is a rectangle either way; the seam side is expressed by
    // the seam-line position below (left = mirrored lap strip).
    final Contour2 outer = Contour2.polygon(
      <Vec2>[
        Vec2(0, 0),
        Vec2(width, 0),
        Vec2(width, length),
        Vec2(0, length),
      ],
      role: ContourRole.cut,
    );
    final List<LineAnnotation> lines = <LineAnnotation>[
      LineAnnotation(
        role: seamM > 0 ? 'seam' : 'construction',
        a: Vec2(seamX, 0),
        b: Vec2(seamX, length),
        label: seamM > 0 ? 'seam' : 'joint',
      ),
    ];
    final List<DimensionAnnotation> dims = <DimensionAnnotation>[
      DimensionAnnotation(
        a: Vec2(0, -length * 0.12),
        b: Vec2(width, -length * 0.12),
        text: formatMm(width),
        kind: 'length',
      ),
      DimensionAnnotation(
        a: Vec2(width + length * 0.08, 0),
        b: Vec2(width + length * 0.08, length),
        text: formatMm(length),
        kind: 'length',
      ),
    ];

    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: 'Cylinder shell',
      index: 0,
      outer: <Contour2>[outer],
      lines: lines,
      dimensions: dims,
    );

    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: <PatternPiece>[piece],
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: const ApproximationInfo(), // exact rectangle
      references: <String>[
        'Method: classical sheet-metal development — a right cylinder '
            'develops to a rectangle of length π·Dn on the neutral surface.',
        'Convention: the Diameter field is the outside diameter; the '
            'neutral diameter is D − t (mid-wall).',
        'Verification: independent Python fixture '
            '(D=100 mm, H=200 mm, t=0 → L=314.1592653589793 mm, '
            'area=62831.85307159986 mm²).',
      ],
      notes: <String>[
        'Outer profile π·D = ${formatMm(math.pi * diameter)}; '
            'neutral π·(D − t) = ${formatMm(circumference)}; '
            'inner π·(D − 2t) = ${formatMm(math.pi * (diameter - 2 * t))}.',
        if (seamM > 0)
          'Seam allowance ${formatMm(seamM)} added once to the pattern length '
              '(lap); kerf is never applied by this engine.',
        'Kerf width is metadata only in Phase 04 (applied once by the '
            'Cutting Optimizer).',
      ],
    );

    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) {
      return invalidOutcome(structural);
    }
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  /// Display mesh: cylinder axis along +Y, outer radius, two rings.
  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? d = design.canonicalDims['D'];
    final double? axial = design.canonicalDims['L'];
    if (d == null || axial == null) return const <Vec3>[];
    final double radius = d / 2;
    final int ring = 48;
    final List<Vec3> tris = <Vec3>[];
    for (int i = 0; i < ring; i++) {
      final double a0 = 2 * math.pi * i / ring;
      final double a1 = 2 * math.pi * (i + 1) / ring;
      final Vec3 b0 = Vec3(radius * math.cos(a0), 0, radius * math.sin(a0));
      final Vec3 b1 = Vec3(radius * math.cos(a1), 0, radius * math.sin(a1));
      final Vec3 t0 = Vec3(radius * math.cos(a0), axial, radius * math.sin(a0));
      final Vec3 t1 = Vec3(radius * math.cos(a1), axial, radius * math.sin(a1));
      tris.addAll(<Vec3>[b0, b1, t1, b0, t1, t0]);
    }
    return tris;
  }
}

