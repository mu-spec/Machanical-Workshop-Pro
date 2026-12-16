/// F04 — Offset (eccentric) reducer: two-circle triangulated unfolding
/// of the ruled surface — never a silhouette projection.
///
/// Method and equations (canonical SI, verified by independent fixtures
/// in `eccentric_engine_test.dart`):
///
///  * `offset = 0` → delegates to the exact concentric radial-line
///    sector (shared with F02) — the concentric path is analytic.
///  * `Dl == Ds` (any offset) → the surface is an oblique cylinder
///    (parallel rulings): exact rectangle `2πRn × √(H² + offset²)`.
///  * Otherwise: stations on both neutral circles (`M` per revolution,
///    chord sagitta ≤ `kTessellationTargetM`), triangle strip
///    `(Aᵢ, Aᵢ₊₁, Bᵢ)` / `(Bᵢ, Aᵢ₊₁, Bᵢ₊₁)` whose edge lengths are
///    taken from the true 3D surface. The strip unfolds by two-circle
///    placement:
///      1. `A₀ = (0,0)`, `A₁ = (|A₀A₁|, 0)`;
///      2. `B₀` from circles `(A₀, ruling₀)` ∩ `(A₁, diagonal₀)`,
///         deterministic orientation (`y > 0`);
///      3. each `Aᵢ₊₁` from `(Aᵢ, chord)` ∩ `(Bᵢ₋₁, quad diagonal)`,
///         nearest to the tangent extrapolation;
///      4. each `Bᵢ` from `(Aᵢ, rulingᵢ)` ∩ `(Aᵢ₊₁, diagonalᵢ)`, branch
///         kept on the interior side of the strip;
///      5. `B_M` closes the loop.
///  * The two seam edges come out congruent by construction (both equal
///    the ruling at θ = 0), so the lap seam is exact; the honest
///    failure modes are **self-intersection of the flat outline**
///    (→ m47 non-developable state, pattern retained with reason) and
///    the disclosed chord error.
///  * Seam allowance appends a lap strip of width `S` along the seam
///    edge (area grows by exactly `S × ruling₀` — a test identity).
///
/// Source note: triangulated (parallel-line) development as practised
/// for offset transitions; fixtures computed independently in Python.
library;

import 'dart:math' as math;

import '../geometry/geom_ops.dart';
import '../geometry/geom_tolerance.dart';
import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'cone_engine.dart';
import 'engine_api.dart';

class EccentricEngine implements FabricationEngine {
  const EccentricEngine();

  @override
  String get familyId => 'eccentric';

  @override
  String get engineId => 'f04-eccentric';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? dl = request.canonical['Dl'];
    final double? ds = request.canonical['Ds'];
    final double? h = request.canonical['H'];
    final double? off = request.canonical['offset'];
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
    if (off == null || !off.isFinite || off < 0) {
      issues.add(badField('offset', 'range', 'Offset cannot be negative.'));
    }
    if (dl != null && ds != null && dl > 0 && ds > dl) {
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
          code: 'seam', message: 'Seam allowance cannot be negative.'));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double largeD = dl!;
    final double smallD = ds!;
    final double height = h!;
    final double offset = off!;
    final double seamM = request.allowances.seamEnabled ? seam : 0.0;

    // Concentric input → exact radial-line sector (shared with F02).
    if (offset <= kGeomLinearEps) {
      return ConeEngine.concentricSector(
        request,
        this,
        largeD: largeD,
        smallD: smallD,
        height: height,
        extraNotes: <String>[
          'Concentric input (offset ≤ 1 nm): exact radial-line sector '
              'reused — no triangulation needed.',
        ],
      );
    }

    final double rl = largeD / 2;
    final double rs = smallD / 2;
    final double rln = rl - t / 2;
    final double rsn = rs - t / 2;
    if (rln <= 0 || (smallD > 0 && rsn <= 0)) {
      issues.add(badField(
          't', 'range', 'Thickness leaves no material for mid-wall development.'));
      return invalidOutcome(issues);
    }

    // Equal diameters → oblique cylinder: exact rectangle.
    if ((largeD - smallD).abs() <= 1e-12) {
      final double slant = math.sqrt(height * height + offset * offset);
      final double width = 2 * math.pi * rln + seamM;
      final double seamX = seamM;
      final Contour2 outer = Contour2.polygon(
        <Vec2>[
          Vec2(0, 0),
          Vec2(width, 0),
          Vec2(width, slant),
          Vec2(0, slant),
        ],
        role: ContourRole.cut,
      );
      final PatternPiece piece = buildPiece(
        pieceId: '${request.designId}-p1',
        label: 'Offset shell (equal diameters)',
        index: 0,
        outer: <Contour2>[outer],
        lines: <LineAnnotation>[
          LineAnnotation(
            role: seamM > 0 ? 'seam' : 'construction',
            a: Vec2(seamX, 0),
            b: Vec2(seamX, slant),
            label: seamM > 0 ? 'seam' : 'joint',
          ),
        ],
        dimensions: <DimensionAnnotation>[
          DimensionAnnotation(
            a: Vec2(0, -slant * 0.12),
            b: Vec2(width, -slant * 0.12),
            text: formatMm(width),
            kind: 'length',
          ),
        ],
      );
      final PatternDesign design = buildDesign(
        request: request,
        engine: this,
        pieces: <PatternPiece>[piece],
        validation: const PatternValidation(status: PatternStatus.valid),
        approximation: const ApproximationInfo(),
        references: <String>[
          'Method: equal diameters with offset form an oblique cylinder '
              '(parallel rulings) — develops exactly to a rectangle of '
              'width 2π·Rn and height √(H² + offset²).',
        ],
        notes: <String>[
          'Ruling length = ${formatMm(slant)}; neutral circumference = '
              '${formatMm(2 * math.pi * rln)}.',
          if (seamM > 0)
            'Seam allowance ${formatMm(seamM)} added once (lap); kerf is '
                'never applied by this engine.',
        ],
      );
      final List<ValidationIssue> structural = validatePatternStructure(design);
      if (structural.isNotEmpty) return invalidOutcome(structural);
      return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
    }

    // ── Triangulated unfold ────────────────────────────────────────────
    final double err = kTessellationTargetM;
    final double ratio = 1 - err / rln;
    final int stations = math.max(
      12,
      math.min(
        720,
        math.ceil(math.pi /
            math.acos(ratio.clamp(-1.0, 1.0))),
      ),
    );

    // 3D reference points (neutral circles).
    List<Vec3> pPts = <Vec3>[];
    List<Vec3> qPts = <Vec3>[];
    for (int i = 0; i <= stations; i++) {
      final double a = 2 * math.pi * i / stations;
      pPts.add(Vec3(rln * math.cos(a), rln * math.sin(a), 0));
      qPts.add(Vec3(
          offset + rsn * math.cos(a), rsn * math.sin(a), height));
    }
    double d3(Vec3 u, Vec3 v) => u.distanceTo(v);

    List<double> chords = <double>[
      for (int i = 0; i < stations; i++) d3(pPts[i], pPts[i + 1])
    ];
    List<double> rulings = <double>[
      for (int i = 0; i <= stations; i++) d3(pPts[i], qPts[i])
    ];
    List<double> diags = <double>[
      for (int i = 0; i < stations; i++) d3(pPts[i + 1], qPts[i])
    ];

    // Two-circle placement.
    List<Vec2>? circleCircle(Vec2 c1, double r1, Vec2 c2, double r2) {
      final List<Vec2> hits = circleCircleIntersections(c1, r1, c2, r2);
      return hits.length == 2 ? hits : null;
    }

    List<Vec2> aPts = List<Vec2>.filled(stations + 1, Vec2.zero);
    List<Vec2> bPts = List<Vec2>.filled(stations + 1, Vec2.zero);
    aPts[0] = Vec2.zero;
    aPts[1] = Vec2(chords[0], 0);

    // B0: deterministic orientation (y > 0).
    final List<Vec2>? b0c = circleCircle(aPts[0], rulings[0], aPts[1], diags[0]);
    if (b0c == null) {
      return GenerationOutcome.refuse(
        'The ruling and diagonal circles do not meet — no consistent '
        'unfold exists for these dimensions.',
      );
    }
    bPts[0] = b0c[0].y >= b0c[1].y ? b0c[0] : b0c[1];

    for (int i = 1; i < stations; i++) {
      if (i + 1 > stations) break;
      if (aPts[i + 1] == Vec2.zero && i + 1 != 0) {
        // Place A_{i+1} from (A_i, chord) ∩ (B_{i-1}, quad diagonal).
        final Vec2 pred = aPts[i] * 2 - aPts[i - 1];
        final List<Vec2>? c = circleCircle(
            aPts[i], chords[i], bPts[i - 1], d3(pPts[i + 1], qPts[i - 1]));
        if (c == null) {
          return GenerationOutcome.refuse(
            'The development chain cannot continue — no consistent '
            'unfold exists for these dimensions.',
          );
        }
        aPts[i + 1] = (c[0] - pred).lengthSquared <= (c[1] - pred).lengthSquared
            ? c[0]
            : c[1];
      }
      // B_i from (A_i, ruling) ∩ (A_{i+1}, diag), interior side.
      final List<Vec2>? bc =
          circleCircle(aPts[i], rulings[i], aPts[i + 1], diags[i]);
      if (bc == null) {
        return GenerationOutcome.refuse(
          'The ruling and diagonal circles do not meet — no consistent '
          'unfold exists for these dimensions.',
        );
      }
      final Vec2 chordDir = aPts[i + 1] - aPts[i];
      final Vec2 prev = bPts[i - 1] - aPts[i];
      final double side = chordDir.cross(prev);
      double s0 = chordDir.cross(bc[0] - aPts[i]);
      double s1 = chordDir.cross(bc[1] - aPts[i]);
      if (side >= 0) {
        bPts[i] = s0 >= s1 ? bc[0] : bc[1];
        if (s0 < 0 && s1 < 0) {
          return GenerationOutcome.refuse(
            'The strip flips during unfolding — no consistent unfold '
            'exists for these dimensions.',
          );
        }
      } else {
        bPts[i] = s0 <= s1 ? bc[0] : bc[1];
        if (s0 > 0 && s1 > 0) {
          return GenerationOutcome.refuse(
            'The strip flips during unfolding — no consistent unfold '
            'exists for these dimensions.',
          );
        }
      }
    }
    // Place A_M if still unset (loop placed A up to index stations? ensure).
    if (aPts[stations] == Vec2.zero && stations != 0) {
      final int i = stations - 1;
      final Vec2 pred = aPts[i] * 2 - aPts[i - 1];
      final List<Vec2>? c = circleCircle(
          aPts[i], chords[i], bPts[i - 1], d3(pPts[i + 1], qPts[i - 1]));
      if (c == null) {
        return GenerationOutcome.refuse(
          'The development chain cannot close — no consistent unfold '
          'exists for these dimensions.',
        );
      }
      aPts[stations] =
          (c[0] - pred).lengthSquared <= (c[1] - pred).lengthSquared
              ? c[0]
              : c[1];
    }
    // B_M from (A_M, ruling_M) ∩ (A_{M-1}, diag), interior side.
    {
      final List<Vec2>? bc = circleCircle(
          aPts[stations], rulings[stations], aPts[stations - 1],
          diags[stations - 1]);
      if (bc == null) {
        return GenerationOutcome.refuse(
          'The closing ruling and diagonal do not meet — no consistent '
          'unfold exists for these dimensions.',
        );
      }
      final Vec2 chordDir = aPts[stations] - aPts[stations - 1];
      final Vec2 prev = bPts[stations - 1] - aPts[stations - 1];
      final double side = chordDir.cross(prev);
      final double s0 = chordDir.cross(bc[0] - aPts[stations - 1]);
      final double s1 = chordDir.cross(bc[1] - aPts[stations - 1]);
      if (side >= 0) {
        bPts[stations] = s0 >= s1 ? bc[0] : bc[1];
      } else {
        bPts[stations] = s0 <= s1 ? bc[0] : bc[1];
      }
    }

    // Seam edges must be congruent (both = ruling at θ = 0).
    final double seamEdgeA = aPts[0].distanceTo(bPts[0]);
    final double seamEdgeB =
        aPts[stations].distanceTo(bPts[stations]);
    final double seamMismatch = (seamEdgeA - seamEdgeB).abs();

    // Outline: A chain, then B chain backwards; optional lap strip.
    final List<Vec2> outline = <Vec2>[
      ...aPts,
      for (int i = stations; i >= 0; i--) bPts[i],
    ];
    if (seamM > 0) {
      // Lap strip: outward normal of the seam edge (away from centroid).
      final Vec2 dir = bPts[0] - aPts[0];
      final double len = dir.length;
      if (len <= kGeomLinearEps) {
        return GenerationOutcome.refuse(
          'The seam edge collapses — no consistent unfold exists for '
          'these dimensions.',
        );
      }
      Vec2 n = Vec2(-dir.y / len, dir.x / len);
      double cx = 0, cy = 0;
      for (final Vec2 p in aPts) {
        cx += p.x;
        cy += p.y;
      }
      cx /= aPts.length;
      cy /= aPts.length;
      final Vec2 mid = (aPts[0] + bPts[0]) * 0.5;
      final Vec2 out = Vec2(cx - mid.x, cy - mid.y);
      if (n.dot(out) < 0) n = -n;
      outline.add(bPts[0] + n * seamM);
      outline.add(aPts[0] + n * seamM);
    }

    final Contour2 outer = Contour2.polygon(outline, role: ContourRole.cut);
    final double chordBound = math.max(rln, rsn) *
        (1 - math.cos(math.pi / stations));

    // Honest failure modes: self-intersecting outline → m47 state.
    final bool crossed = contourSelfIntersects(outer);
    final PatternValidation validation = crossed
        ? const PatternValidation(
            status: PatternStatus.nonDevelopable,
            issues: <ValidationIssue>[
              ValidationIssue(
                code: 'self-intersection',
                message:
                    'The unfolded outline crosses itself at these '
                    'dimensions, so no usable flat pattern exists. Reduce '
                    'the offset or change the diameters/height.',
              ),
            ],
          )
        : const PatternValidation(status: PatternStatus.valid);

    final List<LineAnnotation> lines = <LineAnnotation>[
      LineAnnotation(
        role: seamM > 0 ? 'seam' : 'construction',
        a: aPts[0],
        b: bPts[0],
        label: seamM > 0 ? 'seam' : 'join',
      ),
    ];
    final List<DimensionAnnotation> dims = <DimensionAnnotation>[
      DimensionAnnotation(
        a: Vec2(outline.map((Vec2 p) => p.x).reduce(math.min),
            outline.map((Vec2 p) => p.y).reduce(math.min)),
        b: Vec2(outline.map((Vec2 p) => p.x).reduce(math.max),
            outline.map((Vec2 p) => p.y).reduce(math.min)),
        text: formatMm(
            outline.map((Vec2 p) => p.x).reduce(math.max) -
                outline.map((Vec2 p) => p.x).reduce(math.min)),
        kind: 'length',
      ),
    ];

    final PatternPiece piece = buildPiece(
      pieceId: '${request.designId}-p1',
      label: 'Offset reducer shell',
      index: 0,
      outer: <Contour2>[outer],
      lines: lines,
      dimensions: dims,
    );

    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: <PatternPiece>[piece],
      validation: validation,
      approximation: ApproximationInfo(
        method: 'triangulated-unfold',
        maxErrorM: chordBound,
        basis:
            'Two-circle triangulated unfolding of the ruled surface (edge '
            'lengths preserved from3D; no silhouette projection). Circle '
            'stations sampled at $stations chords (sagitta ≤ '
            '${(chordBound * 1000).toStringAsFixed(4)} mm). Seam edges '
            'congruent within ${(seamMismatch * 1e6).toStringAsFixed(3)} µm. '
            'Outline self-intersection: '
            '${crossed ? 'YES — pattern refused for manufacturing' : 'none'}.',
      ),
      references: <String>[
        'Method: triangulated (parallel-line) development of the ruled '
            'offset surface — triangle strip between the two neutral '
            'circles, unfolded by two-circle placement with edge lengths '
            'taken from the true 3D surface.',
        'Convention: diameter fields are outside diameters; neutral '
            'radii use the perpendicular mid-wall offset (shared with '
            'F02). The concentric case delegates to the exact radial-line '
            'sector.',
        'Verification: independent Python fixture '
            '(Dl=300, Ds=200, H=250, offset=50 mm, t=0).',
      ],
      notes: <String>[
        'Stations per circle = $stations; chord error bound = '
            '${(chordBound * 1000).toStringAsFixed(4)} mm.',
        'Seam-edge congruence = ${(seamMismatch * 1e6).toStringAsFixed(3)} µm '
            '(both edges equal the ruling at θ = 0).',
        if (seamM > 0)
          'Seam allowance ${formatMm(seamM)} appends a lap strip along the '
              'seam edge (area grows by exactly S × ruling); kerf is never '
              'applied by this engine.',
        if (crossed)
          'NON-DEVELOPABLE at these dimensions: the flat outline crosses '
              'itself. No cutting geometry should be produced from it.',
      ],
    );

    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty && validation.status == PatternStatus.valid) {
      return invalidOutcome(structural);
    }
    if (validation.status == PatternStatus.nonDevelopable) {
      return nonDevelopable(design);
    }
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  /// Display mesh: ruled quads between the two outer-diameter rings.
  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? dl = design.canonicalDims['Dl'];
    final double? ds = design.canonicalDims['Ds'];
    final double? h = design.canonicalDims['H'];
    final double? off = design.canonicalDims['offset'];
    if (dl == null || ds == null || h == null || off == null) {
      return const <Vec3>[];
    }
    final int ring = 48;
    final double rLarge = dl / 2;
    final double rSmall = ds / 2;
    final List<Vec3> tris = <Vec3>[];
    for (int i = 0; i < ring; i++) {
      final double a0 = 2 * math.pi * i / ring;
      final double a1 = 2 * math.pi * (i + 1) / ring;
      final Vec3 p0 = Vec3(rLarge * math.cos(a0), rLarge * math.sin(a0), 0);
      final Vec3 p1 = Vec3(rLarge * math.cos(a1), rLarge * math.sin(a1), 0);
      if (rSmall <= 0) {
        final Vec3 apex = Vec3(off, 0, h);
        tris.addAll(<Vec3>[p0, p1, apex]);
      } else {
        final Vec3 q0 =
            Vec3(off + rSmall * math.cos(a0), rSmall * math.sin(a0), h);
        final Vec3 q1 =
            Vec3(off + rSmall * math.cos(a1), rSmall * math.sin(a1), h);
        tris.addAll(<Vec3>[p0, p1, q1, p0, q1, q0]);
      }
    }
    return tris;
  }
}
