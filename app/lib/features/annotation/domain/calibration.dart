/// Reference-based planar calibration for m69 measurement (drawing and
/// photo modes).
///
/// Two honest methods:
///
/// * **uniform-scale** — one known reference segment. Scale = length /
///   pixel length. Assumes the reference lies parallel to the camera
///   plane; perspective is NOT corrected and the result says so.
/// * **homography-quad** — the four corners of a known rectangle
///   (e.g. a title-block frame or a standard sheet). A full projective
///   map is solved by DLT; conditioning is validated (convex quad,
///   edge lengths, area, aspect sanity) and REFUSED when it fails.
///
/// Uncertainty is computed, never invented: each corner is perturbed by
/// ±2 pt (typical tap precision) in the worst direction, the map is
/// re-solved, and the largest resulting scale change across the page is
/// reported as a percentage. The method and its limits travel with the
/// record; every result is labelled a **calibrated estimate** — this is
/// not metrology-grade equipment.
///
/// Out-of-plane geometry cannot be measured with a single plane: the
/// model refuses to produce z at all, and the UI states the limitation.
library;

import 'dart:math' as math;

class CalibrationIssue {
  const CalibrationIssue(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'CalibrationIssue($code: $message)';
}

enum CalibrationMethod { uniformScale, homographyQuad }

/// The persisted calibration record (stored as JSON on the document).
class CalibrationRecord {
  const CalibrationRecord({
    required this.method,
    required this.pageWidthPt,
    required this.pageHeightPt,
    required this.createdAt,
    required this.referenceDescription,
    required this.uncertaintyPercent,
    this.scaleMPerPt = 0,
    this.homography = const <double>[],
    this.refLengthM = 0,
    this.rmsNote = '',
    this.warnings = const <String>[],
  });

  final CalibrationMethod method;

  /// Page size the calibration was made against (PDF points). The
  /// normalised coordinates make re-projecting on another screen safe;
  /// the page size pins the physical scale.
  final double pageWidthPt;
  final double pageHeightPt;
  final DateTime createdAt;
  final String referenceDescription;

  /// Uniform method: metres per point.
  final double scaleMPerPt;

  /// Quad method: 8 coefficients, row-major map (x, y, 1) → (X, Y, W)
  /// with X/W, Y/W in metres.
  final List<double> homography;

  final double refLengthM;

  /// Computed worst-case scale change under ±2 pt corner placement —
  /// the honest uncertainty figure.
  final double uncertaintyPercent;

  final String rmsNote;
  final List<String> warnings;

  Map<String, Object?> toJson() => <String, Object?>{
        'method': method.name,
        'pageWidthPt': pageWidthPt,
        'pageHeightPt': pageHeightPt,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'referenceDescription': referenceDescription,
        'scaleMPerPt': scaleMPerPt,
        'homography': homography,
        'refLengthM': refLengthM,
        'uncertaintyPercent': uncertaintyPercent,
        'rmsNote': rmsNote,
        'warnings': warnings,
      };

  factory CalibrationRecord.fromJson(Map<String, Object?> j) {
    final String methodName = j['method']! as String;
    return CalibrationRecord(
      method: CalibrationMethod.values.firstWhere(
        (CalibrationMethod m) => m.name == methodName,
        orElse: () => CalibrationMethod.uniformScale,
      ),
      pageWidthPt: (j['pageWidthPt']! as num).toDouble(),
      pageHeightPt: (j['pageHeightPt']! as num).toDouble(),
      createdAt: DateTime.parse(j['createdAt']! as String),
      referenceDescription: (j['referenceDescription'] ?? '') as String,
      scaleMPerPt: (j['scaleMPerPt'] as num?)?.toDouble() ?? 0,
      homography: <double>[
        for (final Object? v in (j['homography'] as List<Object?>? ?? const <Object?>[]))
          (v! as num).toDouble(),
      ],
      refLengthM: (j['refLengthM'] as num?)?.toDouble() ?? 0,
      uncertaintyPercent: (j['uncertaintyPercent'] as num?)?.toDouble() ?? 0,
      rmsNote: (j['rmsNote'] ?? '') as String,
      warnings: <String>[
        for (final Object? w in (j['warnings'] as List<Object?>? ?? const <Object?>[]))
          w! as String,
      ],
    );
  }

  /// Map a page point (PDF coordinates, origin top-left) to metres on
  /// the calibrated plane. Returns null when the record cannot answer.
  List<double>? pageToMetres(double px, double py) {
    if (method == CalibrationMethod.uniformScale) {
      if (!(scaleMPerPt > 0)) {
        return null;
      }
      return <double>[px * scaleMPerPt, py * scaleMPerPt];
    }
    if (homography.length != 8) {
      return null;
    }
    final double w = homography[6] * px + homography[7] * py + 1;
    if (w.abs() < 1e-12) {
      return null;
    }
    final double x = (homography[0] * px + homography[1] * py + homography[2]) / w;
    final double y = (homography[3] * px + homography[4] * py + homography[5]) / w;
    return <double>[x, y];
  }
}

class CalibrationResult {
  const CalibrationResult({this.record, this.issues = const <CalibrationIssue>[]});

  final CalibrationRecord? record;
  final List<CalibrationIssue> issues;

  bool get ok => record != null && issues.isEmpty;
}

class CalibrationService {
  const CalibrationService();

  /// Tap precision model used for the uncertainty computation: ±2 PDF
  /// points in each axis.
  static const double kCornerJitterPt = 2.0;

  /// One-segment calibration. [p1]/[p2] are page points, [lengthM] the
  /// known physical length.
  CalibrationResult calibrateUniform({
    required double pageWidthPt,
    required double pageHeightPt,
    required List<double> p1,
    required List<double> p2,
    required double lengthM,
    String referenceDescription = 'known reference length',
  }) {
    final List<CalibrationIssue> issues = <CalibrationIssue>[];
    if (!(pageWidthPt > 0) || !(pageHeightPt > 0)) {
      issues.add(const CalibrationIssue(
          'bad-page', 'Page size must be positive before calibrating.'));
    }
    final double dx = p2[0] - p1[0];
    final double dy = p2[1] - p1[1];
    final double pxLen = _hypot(dx, dy);
    if (!(pxLen > 8)) {
      issues.add(const CalibrationIssue(
          'reference-too-short',
          'The reference segment must be at least8 page points long — '
          'shorter taps cannot carry a trustworthy scale.'));
    }
    if (!(lengthM > 0) || !lengthM.isFinite) {
      issues.add(const CalibrationIssue(
          'bad-length', 'The known reference length must be a positive number.'));
    }
    if (issues.isNotEmpty) {
      return CalibrationResult(issues: issues);
    }

    final double scale = lengthM / pxLen;
    final List<String> warnings = <String>[
      'Uniform scale assumes the reference is parallel to the camera '
          'plane — perspective distortion is NOT corrected.',
      'Objects off the reference plane cannot be measured (no depth '
          'information exists in a single image).',
      'Calibrated estimate — not metrology-grade.',
    ];

    return CalibrationResult(
      record: CalibrationRecord(
        method: CalibrationMethod.uniformScale,
        pageWidthPt: pageWidthPt,
        pageHeightPt: pageHeightPt,
        createdAt: DateTime.now(),
        referenceDescription: referenceDescription,
        scaleMPerPt: scale,
        refLengthM: lengthM,
        uncertaintyPercent: _uniformUncertainty(pxLen),
        rmsNote: 'Scale from a single segment; residual not applicable '
            '(exact by construction at the segment).',
        warnings: warnings,
      ),
    );
  }

  /// Four-corner calibration of a known rectangle. [corners] in page
  /// points, order: top-left, top-right, bottom-right, bottom-left.
  /// [worldWidthM] / [worldHeightM] are the rectangle's physical size.
  CalibrationResult calibrateQuad({
    required double pageWidthPt,
    required double pageHeightPt,
    required List<List<double>> corners,
    required double worldWidthM,
    required double worldHeightM,
    String referenceDescription = 'known rectangle',
  }) {
    final List<CalibrationIssue> issues = <CalibrationIssue>[];
    if (corners.length != 4) {
      issues.add(const CalibrationIssue(
          'corners', 'Exactly four corners are required.'));
      return CalibrationResult(issues: issues);
    }
    if (!(pageWidthPt > 0) || !(pageHeightPt > 0)) {
      issues.add(const CalibrationIssue(
          'bad-page', 'Page size must be positive before calibrating.'));
    }
    if (!(worldWidthM > 0) || !(worldHeightM > 0)) {
      issues.add(const CalibrationIssue(
          'bad-world-size',
          'The known rectangle needs positive width and height.'));
    }
    for (final List<double> c in corners) {
      if (c.length != 2 || !c[0].isFinite || !c[1].isFinite) {
        issues.add(const CalibrationIssue(
            'corner-non-finite', 'A corner coordinate is not finite.'));
        break;
      }
      if (c[0] < -1 ||
          c[1] < -1 ||
          c[0] > pageWidthPt + 1 ||
          c[1] > pageHeightPt + 1) {
        issues.add(const CalibrationIssue(
            'corner-off-page', 'A corner lies outside the page.'));
        break;
      }
    }
    if (issues.isNotEmpty) {
      return CalibrationResult(issues: issues);
    }

    // Geometry conditioning.
    double minEdge = double.infinity;
    for (int i = 0; i < 4; i++) {
      final List<double> a = corners[i];
      final List<double> b = corners[(i + 1) % 4];
      minEdge = math.min(minEdge, _hypot(b[0] - a[0], b[1] - a[1]));
    }
    if (minEdge < 20) {
      issues.add(const CalibrationIssue(
          'edge-too-short',
          'The marked rectangle has an edge shorter than20 page points — '
          'corner taps this coarse cannot condition the fit.'));
    }

    // Quad area via the shoelace formula (page points²).
    double area2 = 0;
    for (int i = 0; i < 4; i++) {
      final List<double> a = corners[i];
      final List<double> b = corners[(i + 1) % 4];
      area2 += a[0] * b[1] - b[0] * a[1];
    }
    final double area = area2.abs() / 2;
    if (area < pageWidthPt * pageHeightPt * 0.01) {
      issues.add(const CalibrationIssue(
          'area-too-small',
          'The marked rectangle covers under1% of the page — mark a '
          'larger reference.'));
    }

    // Convexity: each turn must have the same sign (a bow-tie quad is
    // an accidental tap and would still "solve" DLT exactly — refuse it).
    int sign = 0;
    for (int i = 0; i < 4; i++) {
      final List<double> a = corners[i];
      final List<double> b = corners[(i + 1) % 4];
      final List<double> c = corners[(i + 2) % 4];
      final double cross =
          (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0]);
      if (cross.abs() < 1e-9) {
        issues.add(const CalibrationIssue(
            'collinear', 'Three marked corners are collinear.'));
        break;
      }
      final int s = cross > 0 ? 1 : -1;
      if (sign == 0) {
        sign = s;
      } else if (s != sign) {
        issues.add(const CalibrationIssue(
            'non-convex',
            'The four corners are not a convex quad (they trace a '
            'self-crossing shape) — re-mark the rectangle.'));
        break;
      }
    }
    if (issues.isNotEmpty) {
      return CalibrationResult(issues: issues);
    }

    // World corners: axis-aligned rectangle, y down to match page space.
    final List<List<double>> world = <List<double>>[
      <double>[0, 0],
      <double>[worldWidthM, 0],
      <double>[worldWidthM, worldHeightM],
      <double>[0, worldHeightM],
    ];

    final List<double>? h = _solveHomography(corners, world);
    if (h == null) {
      issues.add(const CalibrationIssue(
          'singular', 'The four corners do not determine a stable map.'));
      return CalibrationResult(issues: issues);
    }

    // Aspect sanity: the page quad's aspect should be within a factor
    // of4 of the physical rectangle's — beyond that a tap order or a
    // wrong dimension is likelier than real perspective.
    final double pageEdgeH =
        _hypot(corners[1][0] - corners[0][0], corners[1][1] - corners[0][1]);
    final double pageEdgeV =
        _hypot(corners[3][0] - corners[0][0], corners[3][1] - corners[0][1]);
    final double pageAspect = pageEdgeV / math.max(pageEdgeH, 1e-9);
    final double worldAspect = worldHeightM / worldWidthM;
    final double ratio = pageAspect / worldAspect;
    final List<String> warnings = <String>[
      'Calibrated estimate — exact at the four reference corners; '
          'lens/paper distortion between them is not modelled.',
      'Only the calibrated plane is measurable — out-of-plane objects '
          'are refused (no depth exists in a single view).',
      'Not metrology-grade.',
    ];
    if (ratio < 0.25 || ratio > 4) {
      issues.add(CalibrationIssue(
          'aspect-mismatch',
          'The marked quad\'s aspect (${pageAspect.toStringAsFixed(2)}) is '
          'far from the known rectangle\'s (${worldAspect.toStringAsFixed(2)}) '
          '— corners are likely in the wrong order or the wrong size was '
          'entered.'));
      return CalibrationResult(issues: issues);
    }
    if (ratio < 0.6 || ratio > 1.7) {
      warnings.add('Noticeable aspect difference between the marked quad '
          'and the entered rectangle — double-check the corners.');
    }

    final double uncertainty =
        _quadUncertainty(corners: corners, world: world, pageDiagonal:
            _hypot(pageWidthPt, pageHeightPt));

    return CalibrationResult(
      record: CalibrationRecord(
        method: CalibrationMethod.homographyQuad,
        pageWidthPt: pageWidthPt,
        pageHeightPt: pageHeightPt,
        createdAt: DateTime.now(),
        referenceDescription: referenceDescription,
        homography: h,
        refLengthM: worldWidthM,
        uncertaintyPercent: uncertainty,
        rmsNote: 'Four-corner projective fit is exact at the corners by '
            'construction; reported uncertainty is the worst scale change '
            'under ±${kCornerJitterPt.toStringAsFixed(0)} pt corner '
            'placement across the page.',
        warnings: warnings,
      ),
    );
  }

  static double _uniformUncertainty(double pxLen) {
    // Scale = L / pxLen; a ±2 pt error on each endpoint moves pxLen by
    // up to4 pt → relative error ≈4/pxLen. Reported as a percentage.
    return (4 / pxLen) * 100;
  }

  /// Deterministic worst-case: perturb each corner by ±2 pt along both
  /// axes (16 re-solves), take the largest relative change of the
  /// mapped distance from the quad centre to a page corner.
  static double _quadUncertainty({
    required List<List<double>> corners,
    required List<List<double>> world,
    required double pageDiagonal,
  }) {
    final List<double>? base = _solveHomography(corners, world);
    if (base == null) {
      return double.infinity;
    }
    final List<double> probePage = <double>[
      (corners[0][0] + corners[2][0]) / 2,
      (corners[0][1] + corners[2][1]) / 2,
    ];
    final List<double>? basePt = _apply(base, probePage[0], probePage[1]);
    if (basePt == null) {
      return double.infinity;
    }
    double worst = 0;
    for (int c = 0; c < 4; c++) {
      for (final double ddx in <double>[-kCornerJitterPt, kCornerJitterPt]) {
        for (final double ddy in <double>[-kCornerJitterPt, kCornerJitterPt]) {
          final List<List<double>> perturbed = <List<double>>[
            for (final List<double> pt in corners) <double>[pt[0], pt[1]],
          ];
          perturbed[c][0] += ddx;
          perturbed[c][1] += ddy;
          final List<double>? h = _solveHomography(perturbed, world);
          if (h == null) {
            continue;
          }
          final List<double>? moved =
              _apply(h, probePage[0], probePage[1]);
          if (moved == null) {
            continue;
          }
          final double delta = _hypot(
              moved[0] - basePt[0], moved[1] - basePt[1]);
          final double scaleRef =
              math.max(pageDiagonal * (base[0]).abs(), 1e-9);
          worst = math.max(worst, delta / scaleRef);
        }
      }
    }
    // Convert to a percentage with a floor of0.1% (never claim better
    // than the tap model itself).
    final double pct = worst * 100;
    return pct < 0.1 ? 0.1 : (pct > 100 ? 100 : pct);
  }

  /// Direct linear transform for4 point pairs →8-coefficient homography.
  static List<double>? _solveHomography(
    List<List<double>> src,
    List<List<double>> dst,
  ) {
    // Build the8×9 augmented system (2 rows per pair) and solve with
    // Gaussian elimination on the normal equations (8×8).
    final List<List<double>> a = List<List<double>>.generate(
        8, (int _) => List<double>.filled(8, 0));
    final List<double> b = List<double>.filled(8, 0);
    for (int i = 0; i < 4; i++) {
      final double x = src[i][0];
      final double y = src[i][1];
      final double u = dst[i][0];
      final double v = dst[i][1];
      // h31 = a6, h32 = a7 with h33 = 1: rows for u and v.
      final List<double> rowU = <double>[x, y, 1, 0, 0, 0, -u * x, -u * y];
      final List<double> rowV = <double>[0, 0, 0, x, y, 1, -v * x, -v * y];
      for (int c = 0; c < 8; c++) {
        // Normal equations accumulation (AᵀA h = Aᵀb).
        for (int cc = 0; cc < 8; cc++) {
          a[c][cc] += rowU[c] * rowU[cc] + rowV[c] * rowV[cc];
        }
        b[c] += rowU[c] * u + rowV[c] * v;
      }
    }
    final List<double>? h = _solve8(a, b);
    if (h == null) {
      return null;
    }
    return <double>[h[0], h[1], h[2], h[3], h[4], h[5], h[6], h[7]];
  }

  static List<double>? _solve8(List<List<double>> a, List<double> b) {
    final int n = 8;
    final List<List<double>> m = <List<double>>[
      for (int i = 0; i < n; i++) <double>[...a[i], b[i]],
    ];
    for (int col = 0; col < n; col++) {
      int pivot = col;
      for (int r = col + 1; r < n; r++) {
        if (m[r][col].abs() > m[pivot][col].abs()) {
          pivot = r;
        }
      }
      if (m[pivot][col].abs() < 1e-12) {
        return null;
      }
      if (pivot != col) {
        final List<double> tmp = m[pivot];
        m[pivot] = m[col];
        m[col] = tmp;
      }
      final double div = m[col][col];
      for (int c = col; c <= n; c++) {
        m[col][c] /= div;
      }
      for (int r = 0; r < n; r++) {
        if (r == col) {
          continue;
        }
        final double factor = m[r][col];
        if (factor == 0) {
          continue;
        }
        for (int c = col; c <= n; c++) {
          m[r][c] -= factor * m[col][c];
        }
      }
    }
    return <double>[for (int i = 0; i < n; i++) m[i][n]];
  }

  static List<double>? _apply(List<double> h, double x, double y) {
    final double w = h[6] * x + h[7] * y + 1;
    if (w.abs() < 1e-12) {
      return null;
    }
    return <double>[
      (h[0] * x + h[1] * y + h[2]) / w,
      (h[3] * x + h[4] * y + h[5]) / w,
    ];
  }
}

// Euclidean distance for finite drawing coordinates.
double _hypot(double x, double y) => math.sqrt(x * x + y * y);
