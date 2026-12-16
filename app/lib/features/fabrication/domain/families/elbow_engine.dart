/// F03 — Segmented elbow (lobster-back): N segments of a circular bend,
/// separated by **radial joint planes** that contain the bend centre, so
/// the joints preserve the required pipe geometry exactly.
///
/// Method and equations (canonical SI, verified by independent fixtures
/// in `elbow_engine_test.dart`):
///
///  * Bend: centreline radius `Rc`, sweep `β`, `N` segments,
///    `γ = β/N`, piece `j` spans stations `φj = jγ … (j+1)γ` with frame
///    midpoint `ψj = γ(j + 0.5)`; frame basis `x̂ = r̂(ψj)`,
///    `ŷ = binormal`, `ẑ = t̂(ψj)`.
///  * Neutral radius `Rn = D/2 − t/2` (diameter field is the OD).
///  * The station plane at `φk` intersects the piece's neutral cylinder
///    at the axial position (derived from the plane normal, exact):
///      `s(θ) = tan(δ)·(Rc + Rn·cos θ)`,  `δ = φk − ψj`
///    so each piece's two edges are the SAME cosine trace at
///    `δ = ±γ/2` — anti-phase, amplitude `A = Rn·tan(γ/2)`, mean axial
///    span `2·Rc·tan(γ/2)`.
///  * **Square end faces**: the elbow ends are the radial stations at
///    `φ = 0` and `φ = β`, i.e. planes perpendicular to the end pipe
///    axes — the standard lobster-back end cut. Equal segmentation with
///    radial joints therefore yields **congruent pieces**; verification
///    still checks initial, intermediate and final pieces independently
///    (global placement + profile), which is what the fixtures do.
///  * Opened for rolling: each piece's pattern is the band
///    `0 ≤ u ≤ 2πRn + S` (`S` = seam allowance, added once), with the
///    cosine edges extended periodically across the lap strip.
///  * Plane-trace edges are elliptical; they are sampled at `M`
///    chords per revolution with the disclosed bound
///      `err ≤ π²·Rn·|tan(γ/2)| / (2·M²)` metres
///    (default `M = 72` → ≈0.01 mm for the reference fixture).
///  * Refusals: `Rc ≤ Rn` (segments would overlap) and `γ ≥ 90°`.
///
/// Source note: classical radial-plane segmentation of a circular bend;
/// fixtures computed independently in Python.
library;

import 'dart:math' as math;

import '../geometry/geom_types.dart';
import '../geometry/vec.dart';
import '../pattern/pattern_dto.dart';
import 'engine_api.dart';

class ElbowEngine implements FabricationEngine {
  const ElbowEngine();

  /// Chords per full revolution for the plane-trace edges.
  static const int kSegmentsPerRevolution = 72;

  @override
  String get familyId => 'elbow';

  @override
  String get engineId => 'f03-elbow';

  @override
  int get engineVersion => 1;

  @override
  GenerationOutcome generate(EngineRequest request) {
    final List<ValidationIssue> issues = <ValidationIssue>[];
    final double? d = request.canonical['D'];
    final double? rc = request.canonical['Rc'];
    final double? beta = request.canonical['beta'];
    final double? nRaw = request.canonical['N'];
    final double t = request.thicknessM;

    if (d == null || !d.isFinite || d <= 0) {
      issues.add(badField('D', 'range', 'Pipe diameter must be greater than zero.'));
    }
    if (rc == null || !rc.isFinite || rc <= 0) {
      issues.add(badField(
          'Rc', 'range', 'Centreline radius must be greater than zero.'));
    }
    if (beta == null || !beta.isFinite || beta <= 0 || beta > math.pi) {
      issues.add(badField(
          'beta', 'range', 'Elbow angle must be greater than 0° and at most 180°.'));
    }
    if (nRaw == null ||
        !nRaw.isFinite ||
        nRaw < 2 ||
        (nRaw - nRaw.round()).abs() > 1e-9) {
      issues.add(badField('N', 'range', 'Segments must be a whole number of at least 2.'));
    }
    if (!t.isFinite || t < 0 || (d != null && d > 0 && t >= d)) {
      issues.add(badField(
          't', 'range', 'Thickness must be non-negative and less than the pipe diameter.'));
    }
    final double seam = request.allowances.seamOverlapM;
    if (!seam.isFinite || seam < 0) {
      issues.add(const ValidationIssue(
          code: 'seam', message: 'Seam allowance cannot be negative.'));
    }
    if (issues.isNotEmpty) return invalidOutcome(issues);

    final double diameter = d!;
    final double rcen = rc!;
    final double betaRad = beta!;
    final int segments = nRaw!.round();
    final double rn = diameter / 2 - t / 2;
    final double gamma = betaRad / segments;

    if (gamma >= math.pi / 2) {
      return GenerationOutcome.refuse(
        'A segment angle of ${(gamma * 180 / math.pi).toStringAsFixed(1)}° '
        'reaches 90° — increase the segment count for a fabricable miter.',
        issues: <ValidationIssue>[
          badField('N', 'domain', 'Segment angle reaches 90° at this count.'),
        ],
      );
    }
    if (rcen <= rn) {
      return GenerationOutcome.refuse(
        'Centreline radius ${formatMm(rcen)} does not exceed the neutral '
        'pipe radius ${formatMm(rn)} — the segments would overlap and no '
        'honest pattern exists.',
        issues: <ValidationIssue>[
          badField('Rc', 'domain',
              'Centreline radius must exceed the pipe radius.'),
        ],
      );
    }

    final double seamM = request.allowances.seamEnabled ? seam : 0.0;
    final double halfTan = math.tan(gamma / 2);
    final double c0 = halfTan * rcen;
    final double c1 = halfTan * rn;
    final double shift = c0 + c1;
    final double width = 2 * math.pi * rn + seamM;
    final double thetaTotal = width / rn;
    final int chords = math.max(
        2, (kSegmentsPerRevolution * thetaTotal / (2 * math.pi)).ceil());
    final double chordBound =
        math.pi * math.pi * rn * halfTan / (2 * chords * chords);

    // Row layout with a deterministic gap between pieces.
    final double gap = math.max(0.005, 0.05 * width);

    final List<PatternPiece> pieces = <PatternPiece>[];
    for (int j = 0; j < segments; j++) {
      final double xOff = j * (width + gap);
      final List<Vec2> bottom = <Vec2>[];
      final List<Vec2> top = <Vec2>[];
      for (int i = 0; i <= chords; i++) {
        final double theta = thetaTotal * i / chords;
        final double u = xOff + rn * theta;
        final double wave = c0 + c1 * math.cos(theta);
        bottom.add(Vec2(u, shift - wave));
        top.add(Vec2(u, shift + wave));
      }

      // CCW: bottom left→right, right edge up, top right→left, left edge down.
      final List<ContourEdge> edges = <ContourEdge>[
        for (int i = 0; i < chords; i++) ContourEdge.line(bottom[i], bottom[i + 1]),
        ContourEdge.line(bottom[chords], top[chords]),
        for (int i = chords; i > 0; i--) ContourEdge.line(top[i], top[i - 1]),
        ContourEdge.line(top[0], bottom[0]),
      ];
      final Contour2 outer = Contour2(edges, role: ContourRole.cut);

      // Seam line: where the far edge lands when rolled (u = xOff + S).
      final double seamU = xOff + seamM;
      final double seamTheta = seamM / rn;
      final double waveSeam = c0 + c1 * math.cos(seamTheta);
      final List<LineAnnotation> lines = <LineAnnotation>[
        LineAnnotation(
          role: seamM > 0 ? 'seam' : 'construction',
          a: Vec2(seamU, shift - waveSeam),
          b: Vec2(seamU, shift + waveSeam),
          label: seamM > 0 ? 'seam' : 'joint',
        ),
      ];

      final List<DimensionAnnotation> dims = <DimensionAnnotation>[
        DimensionAnnotation(
          a: Vec2(xOff, shift - c0 - c1 - width * 0.12),
          b: Vec2(xOff + width, shift - c0 - c1 - width * 0.12),
          text: formatMm(width),
          kind: 'length',
        ),
        DimensionAnnotation(
          a: Vec2(xOff + width + width * 0.06, shift - (c0 + c1)),
          b: Vec2(xOff + width + width * 0.06, shift + (c0 + c1)),
          text: formatMm(2 * (c0 + c1)),
          kind: 'length',
        ),
      ];

      pieces.add(buildPiece(
        pieceId: '${request.designId}-p${j + 1}',
        label: 'Segment ${j + 1} of $segments',
        index: j,
        outer: <Contour2>[outer],
        lines: lines,
        dimensions: dims,
      ));
    }

    final PatternDesign design = buildDesign(
      request: request,
      engine: this,
      pieces: pieces,
      validation: const PatternValidation(status: PatternStatus.valid),
      approximation: ApproximationInfo(
        method: 'sampled-plane-trace',
        maxErrorM: chordBound,
        basis: 'Plane-trace (elliptical) edges sampled at $chords chords '
            'per revolution; chordal deviation ≤ '
            'π²·Rn·|tan(γ/2)|/(2·M²) = '
            '${(chordBound * 1000).toStringAsFixed(4)} mm.',
      ),
      references: <String>[
        'Method: radial-plane segmentation of a circular bend — every '
            'joint plane contains the bend centre, so joints preserve the '
            'pipe geometry; each segment develops to a cylindrical band '
            'between two identical cosine traces (δ = ±γ/2).',
        'Convention: Diameter is the pipe outside diameter; the pattern '
            'is developed on the neutral radius Rn = D/2 − t/2.',
        'End faces are the radial stations at φ=0 and φ=β — planes '
            'perpendicular to the end pipe axes (standard square '
            'lobster-back ends). Equal segmentation yields congruent '
            'segments; fixtures verify initial, intermediate and final '
            'pieces independently.',
        'Verification: independent Python fixture '
            '(D=100, Rc=150, β=90°, N=4, t=0).',
      ],
      notes: <String>[
        'Segment angle γ = ${(gamma * 180 / math.pi).toStringAsFixed(3)}°; '
            'neutral radius Rn = ${formatMm(rn)}; '
            'pattern width = ${formatMm(width)}.',
        'Mean axial span per segment = ${formatMm(2 * c0)}; '
            'edge amplitude = ${formatMm(c1)}.',
        if (seamM > 0)
          'Seam allowance ${formatMm(seamM)} opens the band once (lap); '
              'kerf is never applied by this engine.',
        'Each segment is cut from flat stock and rolled — the seam line '
            'marks where the far edge lands.',
      ],
    );

    final List<ValidationIssue> structural = validatePatternStructure(design);
    if (structural.isNotEmpty) return invalidOutcome(structural);
    return GenerationOutcome(design: design, issues: const <ValidationIssue>[]);
  }

  /// Display mesh for the 3D orbit view: a ruled strip between the two
  /// plane traces of every segment, built at the pipe's outer diameter
  /// (preview only — the pattern above is the neutral development).
  @override
  List<Vec3> buildMesh(PatternDesign design) {
    final double? d = design.canonicalDims['D'];
    final double? rc = design.canonicalDims['Rc'];
    final double? beta = design.canonicalDims['beta'];
    final double? nRaw = design.canonicalDims['N'];
    if (d == null || rc == null || beta == null || nRaw == null) {
      return const <Vec3>[];
    }
    final int segments = nRaw.round();
    final double gamma = beta / segments;
    final double radius = d / 2; // display at OD
    final double halfTan = math.tan(gamma / 2);
    final int ring = 48;
    final List<Vec3> tris = <Vec3>[];

    for (int j = 0; j < segments; j++) {
      final double psi = gamma * (j + 0.5);
      final Vec3 origin = Vec3(rc * (1 - math.cos(psi)), 0, rc * math.sin(psi));
      final Vec3 xAxis = Vec3(math.cos(psi), 0, math.sin(psi));
      final Vec3 yAxis = const Vec3(0, 1, 0);
      final Vec3 zAxis = Vec3(-math.sin(psi), 0, math.cos(psi));

      // side = −1 → start-face trace, +1 → end-face trace.
      Vec3 point(double theta, double side) {
        final double sPos = side * halfTan * (rc + radius * math.cos(theta));
        return origin +
            zAxis * sPos +
            xAxis * (radius * math.cos(theta)) +
            yAxis * (radius * math.sin(theta));
      }

      for (int i = 0; i < ring; i++) {
        final double t0 = 2 * math.pi * i / ring;
        final double t1 = 2 * math.pi * (i + 1) / ring;
        final Vec3 b0 = point(t0, -1);
        final Vec3 b1 = point(t1, -1);
        final Vec3 p0 = point(t0, 1);
        final Vec3 p1 = point(t1, 1);
        // Two triangles per quad (b0,b1,p1) and (b0,p1,p0).
        tris.addAll(<Vec3>[b0, b1, p1, b0, p1, p0]);
      }
    }
    return tris;
  }
}
