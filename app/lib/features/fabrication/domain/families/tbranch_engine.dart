import 'dart:math' as math;

import '../geometry/geom_tolerance.dart';
import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

/// F07 — T-branch / pipe intersection (branch pipe cut to fit a main pipe).
///
/// Inputs (canonical SI): `mainD`, `branchD`, `angle` (radians between the
/// branch axis and the main axis), `offset` (lateral displacement of the
/// branch axis from the main axis, perpendicular to both), plus the shared
/// sheet thickness.
///
/// Geometry: main axis = x̂; branch axis through (0, offset, 0) with
/// direction (cos α, 0, sin α). The intersection (saddle) curve on the
/// branch, measured axially from the branch origin:
///
///   s(θ) = [ −r_b·sinθ·cosα + √( r_m² − (offset + r_b·cosθ)² ) ] / sinα
///
/// with θ measured from the +y (offset) direction; r_m, r_b are the
/// **neutral** radii (formed minus t/2) because the cut line lies on the
/// mid-surface. The positive root is the branch's leading-end cut.
///
/// Pattern (exact): the branch cylinder develops isometrically — width
/// 2π·r_b, axial coordinate s(θ) — so the saddle edge is exact up to the
/// documented circle tessellation (chord ≤ kTessellationTargetM). One piece:
/// rectangle-ish outline whose bottom edge is the saddle. Height =
/// saddle extent + one neutral main radius of straight stub — a documented
/// convention (the approved field list has no branch-length field). The
/// main-pipe opening is reference geometry only; this family cuts the
/// branch, not the main. No pressure-rating claims.
///
/// Refusals: sinα ≈ 0 (no intersection curve), r_m < |offset| + r_b (branch
/// misses the main wall), neutral wall too thin for the saddle.
class TBranchEngine implements FabricationEngine {
  const TBranchEngine();

  @override
  String get familyId => 'tbranch';

  @override
  String get engineId => 'f07-tbranch';

  @override
  int get engineVersion => 2;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? mainD = request.canonical['mainD'];
    final double? branchD = request.canonical['branchD'];
    final double? angle = request.canonical['angle'];
    final double? off = request.canonical['offset'];
    final double t = request.thicknessM;

    if (mainD == null || !mainD.isFinite || mainD <= 0) {
      issues.add(badField('mainD', 'range', 'Main pipe diameter must be positive.'));
    }
    if (branchD == null || !branchD.isFinite || branchD <= 0) {
      issues.add(badField('branchD', 'range', 'Branch diameter must be positive.'));
    }
    if (angle == null || !angle.isFinite) {
      issues.add(badField('angle', 'range', 'Intersection angle is required.'));
    }
    if (off == null || !off.isFinite) {
      issues.add(badField('offset', 'range', 'Offset must be a finite number.'));
    }
    if (!t.isFinite || t < 0) {
      issues.add(badField('t', 'range', 'Thickness must be non-negative.'));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double rm = mainD! / 2;
    final double rb = branchD! / 2;
    final double alpha = angle!;
    final double d = off!;
    final double sinA = math.sin(alpha);

    if (sinA.abs() < 1e-12) {
      return GenerationOutcome.refuse(
        'An intersection angle of ${(alpha * 180 / math.pi).toStringAsFixed(1)}° '
        'gives sinα = 0 — the branch runs along the main and no intersection '
        'curve exists.',
        issues: <ValidationIssue>[
          badField('angle', 'domain',
              'Intersection angle must not be 0° or 180° — no saddle curve exists.'),
        ],
      );
    }
    if (rm < d.abs() + rb - kGeomLinearEps) {
      return GenerationOutcome.refuse(
        'Main radius ${formatMm(rm)} does not clear the offset branch footprint '
        '(${formatMm(d.abs() + rb)}) — the branch misses the main wall and no '
        'intersection curve exists.',
        issues: <ValidationIssue>[
          badField('offset', 'domain',
              'Main pipe must clear |offset| + branch radius for an intersection.'),
        ],
      );
    }
    final double rbn = rb - t / 2;
    final double rmn = rm - t / 2;
    if (rbn <= 0 || rmn <= 0) {
      issues.add(badField(
          't', 'range', 'Thickness leaves no material for mid-wall development.'));
      return invalidOutcome(issues);
    }
    if (rmn < d.abs() + rbn - kGeomLinearEps) {
      issues.add(badField(
          't',
          'domain',
          'Thickness is too large: the neutral saddle would fall outside the '
          'neutral main wall.'));
      return invalidOutcome(issues);
    }

    // Circle tessellation for the saddle edge (chord-error bound).
    const double chordErr = kTessellationTargetM;
    final double ratio = 1 - chordErr / rbn;
    final int n = math.max(
      12,
      math.min(
        720,
        (math.pi / math.acos(ratio.clamp(-1.0, 1.0))).ceil(),
      ),
    );
    final double cosA = math.cos(alpha);
    final List<double> theta = <double>[for (int i = 0; i <= n; i++) 2 * math.pi * i / n];
    final List<double> s = <double>[
      for (final double a in theta)
        (-rbn * math.sin(a) * cosA +
                math.sqrt(math.max(
                    0.0, rmn * rmn - (d + rbn * math.cos(a)) * (d + rbn * math.cos(a)))))
            / sinA,
    ];
    double smin = s[0], smax = s[0];
    for (final double v in s) {
      if (v < smin) smin = v;
      if (v > smax) smax = v;
    }
    final double amp = smax - smin;
    final double stub = rmn;
    final double height = amp + stub;
    final double width = 2 * math.pi * rbn;

    final List<Vec2> pts = <Vec2>[
      for (int i = 0; i <= n; i++) Vec2(rbn * theta[i], s[i] - smin),
      Vec2(width, height),
      Vec2(0, height),
    ];
    final Contour2 outer = Contour2.polygon(pts, role: ContourRole.cut);
    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: 'Branch shell (saddle cut)',
      index: 0,
      outer: <Contour2>[outer],
      lines: <LineAnnotation>[
        LineAnnotation(
          role: 'construction',
          a: Vec2(0, amp),
          b: Vec2(width, amp),
          label: 'saddle crown',
        ),
        LineAnnotation(
          role: 'construction',
          a: Vec2(0, 0),
          b: Vec2(width, 0),
          label: 'saddle low',
        ),
      ],
      dimensions: <DimensionAnnotation>[
        DimensionAnnotation(
          a: Vec2(0, -height * 0.12),
          b: Vec2(width, -height * 0.12),
          text: formatMm(width),
          kind: 'length',
        ),
        DimensionAnnotation(
          a: Vec2(width + height * 0.08, 0),
          b: Vec2(width + height * 0.08, height),
          text: formatMm(height),
          kind: 'length',
        ),
        DimensionAnnotation(
          a: Vec2(width * 0.5, amp),
          b: Vec2(width * 0.5, height),
          text: formatMm(stub),
          kind: 'length',
        ),
      ],
    );
    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: <PatternPiece>[piece],
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: ApproximationInfo(
        method: 'isometric-cylinder-development',
        maxErrorM: chordErr,
        basis:
            'Saddle edge tessellated to chord ≤ ${(chordErr * 1000).toStringAsFixed(2)} mm '
            'over $n stations',
      ),
      references: <String>[
        'Method: branch cylinder develops isometrically — width 2π·Rb, axial '
            'coordinate s(θ) = [−Rb·cosθ·cosα + √(Rm² − (offset + Rb·cosθ)²)] / sinα '
            'on the neutral mid-surface (Rm, Rb formed minus t/2).',
        'Positive root = leading-end cut. Main-pipe opening curve is reference '
            'geometry only — this family cuts the branch, not the main.',
        'Pattern height = saddle extent + one neutral main radius of straight '
            'stub — documented convention; the approved field list has no '
            'branch-length field.',
        'No pressure-rating or code-compliance claims — intersection '
            'verification remains a qualified-reviewer duty.',
      ],
      notes: <String>[
        'Neutral development: subtract one thickness from formed diameters '
            'before cutting.',
        'Intersection valid: sinα = ${sinA.toStringAsFixed(6)}, main clears '
            '|offset| + branch radius by '
            '${formatMm(rm - (d.abs() + rb))}.',
        'Seam allowance does not apply to this family (cut-and-welded '
            'branch); kerf is metadata only and never applied here.',
      ],
    );
    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? mainD = design.canonicalDims['mainD'];
    final double? branchD = design.canonicalDims['branchD'];
    final double? alpha = design.canonicalDims['angle'];
    final double d = design.canonicalDims['offset'] ?? 0.0;
    if (mainD == null || branchD == null || alpha == null) return const <Vec3>[];
    final double rm = mainD / 2;
    final double rb = branchD / 2;
    final List<Vec3> pts = <Vec3>[];
    const int n = 36;
    // Main cylinder along x̂.
    final double halfLen = rm + rb;
    for (final double x in <double>[-halfLen, halfLen]) {
      for (int i = 0; i < n; i++) {
        final double a = 2 * math.pi * i / n;
        pts.add(Vec3(x, rm * math.cos(a), rm * math.sin(a)));
      }
    }
    // Branch cylinder along (cosα, 0, sinα) through (0, d, 0).
    final double ux = math.cos(alpha);
    final double uz = math.sin(alpha);
    final Vec3 u = Vec3(ux, 0, uz);
    final Vec3 v = Vec3(-uz, 0, ux); // perpendicular in the xz-plane
    final Vec3 w = const Vec3(0, 1, 0); // offset direction
    for (final double s in <double>[-rb, rb]) {
      for (int i = 0; i < n; i++) {
        final double a = 2 * math.pi * i / n;
        final Vec3 rad = w * (rb * math.cos(a)) + v * (rb * math.sin(a));
        pts.add(u * s + Vec3(0, d, 0) + rad);
      }
    }
    return pts;
  }
}
