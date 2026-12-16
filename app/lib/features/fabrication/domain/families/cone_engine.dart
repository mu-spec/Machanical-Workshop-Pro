/// F02 — Concentric cone / reducer: an annular-sector development from
/// the radial-line (sector) method, exact for concentric cones.
///
/// Method and equations (canonical SI, verified by independent fixtures
/// in `cone_engine_test.dart`):
///
///  * Entered diameters are **outside diameters**; the pattern is
///    developed on the **neutral mid-wall surface** — the surface at
///    perpendicular distance t/2 inside the outer cone. Its radial
///    intercept shift at any frustum end is
///      `δ = (t/2) · S / H`,   `S = √(H² + (Rl − Rs)²)`
///    so the neutral radii are `Rln = Rl − δ`, `Rsn = Rs − δ`
///    (reduces to `R − t/2` for a cylinder, where `S = H`).
///  * Neutral slant is unchanged by the parallel offset:
///      `S = √(H² + (Rl − Rs)²)`  (because ΔRn = ΔR)
///  * Development radii from the apex:
///      `Ro = S·Rln/(Rl − Rs)`,  `Ri = S·Rsn/(Rl − Rs)`
///  * Development angle:
///      `θ = 2π·(Rl − Rs)/S`   (always < 2π for H > 0)
///  * Seam allowance `S_m` extends the sweep once:
///      `θ′ = θ + S_m/Ro` — lap only, kerf never applied.
///  * Degenerate cases: `Dl == Ds` → cylinder rectangle branch;
///    `Ds == 0` → full cone (`Ri = 0`) — exact: the mid-wall surface of
///    a full cone is itself a cone whose apex lies on the axis, so
///    `Rsn := 0` with `Ro = S·Rln/(Rl − Rs)` is the exact development.
///  * Refusals: `Rln ≤ 0`, or (for a frustum) `Rsn ≤ 0` — the wall is
///    too thick for a mid-wall development and no honest outline exists.
///
/// Source note: classical radial-line development of a concentric
/// reducer; fixture values are computed independently in Python and
/// hard-coded in the test file.
library;

import 'dart:math' as math;

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

class ConeEngine implements FabricationEngine {
  const ConeEngine();

  @override
  String get familyId => 'cone';

  @override
  String get engineId => 'f02-cone';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? dl = request.canonical['Dl'];
    final double? ds = request.canonical['Ds'];
    final double? h = request.canonical['H'];
    final double t = request.thicknessM;

    if (dl == null || !dl.isFinite || dl <= 0) {
      issues.add(badField('Dl', 'range', 'Large diameter must be greater than zero.'));
    }
    if (ds == null || !ds.isFinite || ds < 0) {
      issues.add(badField('Ds', 'range', 'Small diameter cannot be negative.'));
    }
    if (h == null || !h.isFinite || h <= 0) {
      issues.add(badField('H', 'range', 'Height must be greater than zero.'));
    }
    if (dl != null && ds != null && dl > 0 && ds > 0 && ds > dl) {
      issues.add(badField(
          'Ds', 'range', 'Small diameter must not exceed the large diameter.'));
    }
    if (!t.isFinite || t < 0 || (dl != null && dl > 0 && t >= dl)) {
      issues.add(badField(
          't', 'range', 'Thickness must be non-negative and less than the large diameter.'));
    }
    final double seam = request.allowances.seamOverlapM;
    if (!seam.isFinite || seam < 0) {
      issues.add(const ValidationIssue(
        code: 'seam',
        message: 'Seam allowance cannot be negative.',
      ));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    return concentricSector(
      request,
      this,
      largeD: dl!,
      smallD: ds!,
      height: h!,
      extraNotes: const <String>[],
    );
  }

  /// Shared sector/rectangle builder used by F02 directly and by F04's
  /// concentric path (the eccentric engine passes itself so the pattern
  /// records its own engine id while reusing the exact same maths).
  static GenerationOutcome concentricSector(
    EngineRequest request,
    FabricationEngine engine, {
    required double largeD,
    required double smallD,
    required double height,
    List<String> extraNotes = const <String>[],
  }) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double t = request.thicknessM;
    final double seam = request.allowances.seamOverlapM;
    if (!seam.isFinite || seam < 0) {
      issues.add(const ValidationIssue(
          code: 'seam', message: 'Seam allowance cannot be negative.'));
    }

    // Degenerate cone → cylinder rectangle (same neutral convention).
    if ((largeD - smallD).abs() <= 1e-12) {
      return _cylinderBranchStatic(request, engine, largeD, height, t, seam, issues);
    }

    final double rl = largeD / 2;
    final double rs = smallD / 2;
    // (thickness/seam validated by the caller for F02; F04 re-enters here
    // with its own validation already done)
    final double dr = rl - rs;
    final double slant = math.sqrt(height * height + dr * dr);
    // Perpendicular mid-wall offset projected onto the radius.
    final double delta = (t / 2) * slant / height;
    final double rln = rl - delta;
    double rsn = rs - delta;
    final bool fullCone = smallD == 0;
    if (rln <= 0) {
      issues.add(badField(
          't', 'range', 'Thickness leaves no material at the large diameter.'));
      return invalidOutcome(issues);
    }
    if (fullCone) {
      rsn = 0; // exact: the mid-wall surface of a full cone meets the axis
    } else if (rsn <= 0) {
      issues.add(badField(
          't', 'range',
          'Thickness is too large for the small diameter (mid-wall).'));
      return invalidOutcome(issues);
    }

    final double ro = slant * rln / dr;
    final double ri = slant * rsn / dr;
    final double theta = 2 * math.pi * dr / slant;
    final double seamM = request.allowances.seamEnabled ? seam : 0.0;
    final double thetaExt = seamM > 0 ? theta + seamM / ro : theta;

    // Sector outline: outer arc CCW, radial end edge, inner arc CW
    // (skipped for a full cone), radial start edge.
    final List<ContourEdge> edges = <ContourEdge>[
      ContourEdge.arc(
          center: Vec2.zero, radius: ro, startAngle: 0, sweep: thetaExt),
      if (ri > 0)
        ContourEdge.line(
          Vec2(ro * math.cos(thetaExt), ro * math.sin(thetaExt)),
          Vec2(ri * math.cos(thetaExt), ri * math.sin(thetaExt)),
        )
      else
        ContourEdge.line(
          Vec2(ro * math.cos(thetaExt), ro * math.sin(thetaExt)),
          Vec2.zero,
        ),
      if (ri > 0)
        ContourEdge.arc(
            center: Vec2.zero, radius: ri, startAngle: thetaExt, sweep: -thetaExt),
      if (ri > 0)
        ContourEdge.line(Vec2(ri, 0), Vec2(ro, 0))
      else
        ContourEdge.line(Vec2.zero, Vec2(ro, 0)),
    ];
    final Contour2 outer = Contour2(edges, role: ContourRole.cut);

    final List<LineAnnotation> lines = <LineAnnotation>[
      if (seamM > 0)
        LineAnnotation(
          role: 'seam',
          a: Vec2(ri * math.cos(theta), ri * math.sin(theta)),
          b: Vec2(ro * math.cos(theta), ro * math.sin(theta)),
          label: 'seam',
        )
      else
        LineAnnotation(
          role: 'construction',
          a: Vec2.zero,
          b: Vec2(ro, 0),
          label: 'apex reference',
        ),
    ];

    final List<DimensionAnnotation> dims = <DimensionAnnotation>[
      DimensionAnnotation(
        a: Vec2.zero,
        b: Vec2(ro, 0),
        text: formatMm(ro),
        kind: 'radius',
      ),
      DimensionAnnotation(
        a: Vec2(ri, 0),
        b: Vec2(ro, 0),
        text: formatMm(ro - ri),
        kind: 'length',
      ),
      DimensionAnnotation(
        a: Vec2(ro * math.cos(thetaExt / 2), ro * math.sin(thetaExt / 2)),
        b: Vec2.zero,
        text: '${(theta * 180 / math.pi).toStringAsFixed(2)}°',
        kind: 'angle',
      ),
    ];

    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: fullCone ? 'Full cone' : 'Concentric reducer shell',
      index: 0,
      outer: <Contour2>[outer],
      lines: lines,
      dimensions: dims,
    );

    final PatternDesign design = buildDesign(
      request: request,
      engine: engine,
      pieces: <PatternPiece>[piece],
      validation: const PatternValidation(status: PatternStatus.valid),
      // The development itself is exact for every input the engine
      // accepts; the mid-wall neutral surface is a stated thickness
      // convention (references below), not a numerical approximation.
      approximation: const ApproximationInfo(),
      references: <String>[
        'Method: classical radial-line development — a concentric cone '
            'develops to an annular sector with apex radii Ro, Ri and '
            'sweep θ = 2π·ΔR/S.',
        'Convention: diameter fields are outside diameters; the neutral '
            'surface is the perpendicular mid-wall offset t/2 inside the '
            'outer cone (radial shift δ = (t/2)·S/H) — a stated '
            'thickness assumption, not a measured material property.',
        'Verification: independent Python fixture '
            '(Dl=300, Ds=200, H=250 mm, t=0).',
      ],
      notes: <String>[
        ...extraNotes,
        'Neutral slant S = ${formatMm(slant)}; Ro = ${formatMm(ro)}; '
            'Ri = ${formatMm(ri)}; '
            'θ = ${(theta * 180 / math.pi).toStringAsFixed(3)}°.',
        if (fullCone && t > 0)
          'Full cone with thickness: the mid-wall surface meets the axis '
              'at its own apex, so the development is exact (Ri = 0).',
        if (seamM > 0)
          'Seam allowance ${formatMm(seamM)} extends the sweep once '
              '(lap); kerf is never applied by this engine.',
      ],
    );

    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  /// Display mesh: two rings (large at Y=0, small at Y=H) at the outer
  /// diameters; a full cone collapses the top ring to an apex fan.
  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? dl = design.canonicalDims['Dl'];
    final double? ds = design.canonicalDims['Ds'];
    final double? h = design.canonicalDims['H'];
    if (dl == null || ds == null || h == null) return const <Vec3>[];
    final double rLarge = dl / 2;
    final double rSmall = ds / 2;
    final int ring = 48;
    final List<Vec3> tris = <Vec3>[];
    for (int i = 0; i < ring; i++) {
      final double a0 = 2 * math.pi * i / ring;
      final double a1 = 2 * math.pi * (i + 1) / ring;
      final Vec3 b0 = Vec3(rLarge * math.cos(a0), 0, rLarge * math.sin(a0));
      final Vec3 b1 = Vec3(rLarge * math.cos(a1), 0, rLarge * math.sin(a1));
      if (rSmall <= 0) {
        final Vec3 apex = Vec3(0, h, 0);
        tris.addAll(<Vec3>[b0, b1, apex]);
      } else {
        final Vec3 t0 = Vec3(rSmall * math.cos(a0), h, rSmall * math.sin(a0));
        final Vec3 t1 = Vec3(rSmall * math.cos(a1), h, rSmall * math.sin(a1));
        tris.addAll(<Vec3>[b0, b1, t1, b0, t1, t0]);
      }
    }
    return tris;
  }

  /// `Dl == Ds` is a cylinder — same neutral rectangle as F01.
  static GenerationOutcome _cylinderBranchStatic(
    EngineRequest request,
    FabricationEngine engine,
    double diameter,
    double height,
    double t,
    double seam,
    List<ValidationIssue> issues,
  ) {
    final double dn = diameter - t;
    if (dn <= 0) {
      issues.add(badField(
          't', 'range', 'Thickness must be less than the diameter.'));
      return invalidOutcome(issues);
    }
    final double circumference = math.pi * dn;
    final double seamM = request.allowances.seamEnabled ? seam : 0.0;
    final double width = circumference + seamM;
    final Contour2 outer = Contour2.polygon(
      <Vec2>[
        Vec2(0, 0),
        Vec2(width, 0),
        Vec2(width, height),
        Vec2(0, height),
      ],
      role: ContourRole.cut,
    );
    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: 'Cylinder shell (equal diameters)',
      index: 0,
      outer: <Contour2>[outer],
      lines: <LineAnnotation>[
        LineAnnotation(
          role: seamM > 0 ? 'seam' : 'construction',
          a: Vec2(seamM, 0),
          b: Vec2(seamM, height),
          label: seamM > 0 ? 'seam' : 'joint',
        ),
      ],
      dimensions: <DimensionAnnotation>[
        DimensionAnnotation(
          a: Vec2(0, -height * 0.12),
          b: Vec2(width, -height * 0.12),
          text: formatMm(width),
          kind: 'length',
        ),
      ],
    );
    final PatternDesign design = buildDesign(
      request: request,
      engine: engine,
      pieces: <PatternPiece>[piece],
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: const ApproximationInfo(),
      references: <String>[
        'Method: equal-diameter degenerate case of the radial-line method '
            '— develops to the same neutral-surface rectangle as F01.',
      ],
      notes: const <String>[
        'Large and small diameters are equal: treated as a cylinder '
            '(π·(D − t) rectangle).',
      ],
    );
    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }
}
