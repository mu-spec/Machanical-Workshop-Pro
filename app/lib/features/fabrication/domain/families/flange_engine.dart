import 'dart:math' as math;

import '../geometry/geom_tolerance.dart';
import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

/// F08 — flange / bolt-circle layout (flat plate with a bore and a ring of
/// bolt holes).
///
/// Inputs (canonical SI): `OD`, `bore`, `PCD`, `holeD`, `count`, plus the
/// shared sheet thickness (used for mass only — the pattern is a flat plate
/// drawn at full size, not a mid-surface development).
///
/// Exact pattern: outer circle ØOD, bore hole Øbore, `count` holes ØholeD
/// centred on the pitch circle at θ_k = k·2π/count (starting at +x).
/// Validation: positive dimensions, integer count, hole-to-hole clearance
/// (chord 2·Rbc·sin(π/N) ≥ holeD), holes clear the bore and the outer edge.
///
/// Bounds: no pressure ratings, no standard-table dimensions — this is a
/// bolt-circle layout tool; pressure design stays outside Phase 04.
class FlangeEngine implements FabricationEngine {
  const FlangeEngine();

  @override
  String get familyId => 'flange';

  @override
  String get engineId => 'f08-flange';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? od = request.canonical['OD'];
    final double? bore = request.canonical['bore'];
    final double? pcd = request.canonical['PCD'];
    final double? holeD = request.canonical['holeD'];
    final double? countRaw = request.canonical['count'];
    final double t = request.thicknessM;

    if (od == null || !od.isFinite || od <= 0) {
      issues.add(badField('OD', 'range', 'Outer diameter must be positive.'));
    }
    if (bore == null || !bore.isFinite || bore < 0) {
      issues.add(badField('bore', 'range', 'Bore diameter cannot be negative.'));
    }
    if (pcd == null || !pcd.isFinite || pcd <= 0) {
      issues.add(badField('PCD', 'range', 'Pitch circle diameter must be positive.'));
    }
    if (holeD == null || !holeD.isFinite || holeD <= 0) {
      issues.add(badField('holeD', 'range', 'Hole diameter must be positive.'));
    }
    if (countRaw == null || !countRaw.isFinite) {
      issues.add(badField('count', 'range', 'Hole count is required.'));
    }
    if (!t.isFinite || t < 0) {
      issues.add(badField('t', 'range', 'Thickness must be non-negative.'));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double outerD = od!;
    final double boreD = bore!;
    final double pitchD = pcd!;
    final double holeDia = holeD!;
    final double nRaw = countRaw!;
    if (boreD >= outerD) {
      issues.add(badField('bore', 'domain', 'Bore must be smaller than the outer diameter.'));
      return invalidOutcome(issues);
    }
    if ((nRaw - nRaw.roundToDouble()).abs() > 1e-9 || nRaw < 1) {
      issues.add(badField('count', 'domain', 'Hole count must be a whole number of at least 1.'));
      return invalidOutcome(issues);
    }
    final int n = nRaw.round();
    final double rbc = pitchD / 2;
    final double chord = 2 * rbc * math.sin(math.pi / n);
    if (chord < holeDia - kGeomLinearEps) {
      issues.add(badField(
        'holeD',
        'domain',
        'Hole spacing on the pitch circle is tighter than the hole diameter '
        '— holes would overlap.',
      ));
      return invalidOutcome(issues);
    }
    if (rbc - holeDia / 2 <= boreD / 2 + kGeomLinearEps) {
      issues.add(badField(
        'PCD',
        'domain',
        'Pitch circle leaves no ligament between the holes and the bore.',
      ));
      return invalidOutcome(issues);
    }
    if (rbc + holeDia / 2 >= outerD / 2 - kGeomLinearEps) {
      issues.add(badField(
        'PCD',
        'domain',
        'Pitch circle places holes on or outside the outer edge.',
      ));
      return invalidOutcome(issues);
    }

    final double rOut = outerD / 2;
    final double rBore = boreD / 2;
    final double rHole = holeDia / 2;
    final Contour2 outer = Contour2(
      <ContourEdge>[
        ContourEdge.arc(
          center: const Vec2(0, 0),
          radius: rOut,
          startAngle: 0,
          sweep: 2 * math.pi,
        ),
      ],
      role: ContourRole.cut,
    );
    final List<Contour2> holes = <Contour2>[
      Contour2(
        <ContourEdge>[
          ContourEdge.arc(
            center: const Vec2(0, 0),
            radius: rBore,
            startAngle: 0,
            sweep: 2 * math.pi,
          ),
        ],
        role: ContourRole.hole,
      ),
      for (int k = 0; k < n; k++)
        Contour2(
          <ContourEdge>[
            ContourEdge.arc(
              center: Vec2(rbc * math.cos(2 * math.pi * k / n),
                  rbc * math.sin(2 * math.pi * k / n)),
              radius: rHole,
              startAngle: 0,
              sweep: 2 * math.pi,
            ),
          ],
          role: ContourRole.hole,
        ),
    ];
    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: 'Flange plate',
      index: 0,
      outer: <Contour2>[outer],
      holes: holes,
      lines: <LineAnnotation>[
        LineAnnotation(
          role: 'construction',
          a: Vec2(-rOut, 0),
          b: Vec2(rOut, 0),
          label: 'bolt circle datum',
        ),
      ],
      dimensions: <DimensionAnnotation>[
        DimensionAnnotation(
          a: Vec2(-rOut, -rOut * 1.18),
          b: Vec2(rOut, -rOut * 1.18),
          text: formatMm(outerD),
          kind: 'diameter',
        ),
        DimensionAnnotation(
          a: Vec2(-rBore, rOut * 1.18),
          b: Vec2(rBore, rOut * 1.18),
          text: formatMm(boreD),
          kind: 'diameter',
        ),
        DimensionAnnotation(
          a: const Vec2(0, 0),
          b: Vec2(rbc, 0),
          text: formatMm(pitchD),
          kind: 'diameter',
        ),
      ],
    );
    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: <PatternPiece>[piece],
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: const ApproximationInfo(), // circles are exact
      references: <String>[
        'Method: flat-plate bolt-circle layout — outer circle ØOD, bore Øbore, '
            '$n holes ØholeDia on ØpitchD at θ_k = k·${(360 / n).toStringAsFixed(4)}°.',
        'Clearance checks: hole chord ${formatMm(chord)} ≥ hole diameter, '
            'ligament to bore and to outer edge verified before generation.',
        'No pressure ratings, no standard-table dimensions — layout only; '
            'pressure design remains outside Phase 04.',
      ],
      notes: <String>[
        'Flat plate drawn at full size (no mid-surface offset): thickness '
            'enters mass only.',
        'Theoretical mass at the selected material density = density × net '
            'area × thickness; purchased stock is not inferred.',
      ],
    );
    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? od = design.canonicalDims['OD'];
    final double? bore = design.canonicalDims['bore'];
    final double? pcd = design.canonicalDims['PCD'];
    final double? holeD = design.canonicalDims['holeD'];
    final double? countRaw = design.canonicalDims['count'];
    if (od == null || bore == null || pcd == null || holeD == null || countRaw == null) {
      return const <Vec3>[];
    }
    final double t = design.thicknessM;
    final List<Vec3> pts = <Vec3>[];
    const int n = 36;
    // Disc faces: outer + bore rings at z = 0 and z = t.
    for (final double z in <double>[0, t]) {
      for (int i = 0; i < n; i++) {
        final double a = 2 * math.pi * i / n;
        pts.add(Vec3(od / 2 * math.cos(a), od / 2 * math.sin(a), z));
      }
      for (int i = 0; i < n; i++) {
        final double a = 2 * math.pi * i / n;
        pts.add(Vec3(bore / 2 * math.cos(a), bore / 2 * math.sin(a), z));
      }
      // Bolt holes (polar grid, disclosed tessellation).
      final int holes = countRaw.round();
      for (int k = 0; k < holes; k++) {
        final double cx = pcd / 2 * math.cos(2 * math.pi * k / holes);
        final double cy = pcd / 2 * math.sin(2 * math.pi * k / holes);
        for (int i = 0; i < 24; i++) {
          final double a = 2 * math.pi * i / 24;
          pts.add(Vec3(cx + holeD / 2 * math.cos(a), cy + holeD / 2 * math.sin(a), z));
        }
      }
    }
    return pts;
  }
}
