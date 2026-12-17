/// Polygon validation and collision for irregular nesting: the safety
/// rules (closed, finite, area, self-intersection, containment) and
/// the genuine outline-distance collision test with its bbox prefilter.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/polygon_ops.dart';

void main() {
  List<double> _rect(double x, double y, double w, double h) => <double>[
        x, y,
        x + w, y,
        x + w, y + h,
        x, y + h,
      ];

  group('validateContour', () {
    test('accepts a simple closed rectangle', () {
      expect(PolygonOps.validateContour(_rect(0, 0, 0.2, 0.1)), isEmpty);
    });

    test('rejects fewer than three vertices', () {
      final List<PolygonIssue> issues =
          PolygonOps.validateContour(<double>[0, 0, 1, 1]);
      expect(issues, isNotEmpty);
      expect(issues.first.code, contains('vertices'));
    });

    test('rejects non-finite coordinates', () {
      final List<PolygonIssue> issues = PolygonOps.validateContour(
          <double>[0, 0, double.nan, 1, 1, 0]);
      expect(issues.map((PolygonIssue i) => i.code),
          anyOf(contains('finite'), contains('nan')));
    });

    test('rejects a self-intersecting bow-tie', () {
      // A symmetric bow-tie has zero signed area (the lobes cancel), so
      // the refusal may be either code — both are honest rejections.
      final List<PolygonIssue> issues = PolygonOps.validateContour(
          <double>[0, 0, 1, 1, 1, 0, 0, 1]);
      expect(
        issues.map((PolygonIssue i) => i.code),
        anyOf(contains('zero-area'), contains('self-intersecting')),
      );
    });

    test('rejects a zero-area degenerate contour', () {
      final List<PolygonIssue> issues = PolygonOps.validateContour(
          <double>[0, 0, 1, 0, 2, 0]);
      expect(issues.map((PolygonIssue i) => i.code), contains('zero-area'));
    });
  });

  group('collides', () {
    test('separated outlines do not collide', () {
      expect(
        PolygonOps.collides(
          _rect(0, 0, 0.1, 0.1),
          _rect(0.2, 0, 0.1, 0.1),
          0.01,
        ),
        isFalse,
      );
    });

    test('overlapping outlines collide', () {
      expect(
        PolygonOps.collides(
          _rect(0, 0, 0.1, 0.1),
          _rect(0.05, 0.02, 0.1, 0.1),
          0,
        ),
        isTrue,
      );
    });

    test('clearance gap counts as collision (spacing honoured)', () {
      // B touches A's edge exactly — with a gap required, that collides.
      expect(
        PolygonOps.collides(
          _rect(0, 0, 0.1, 0.1),
          _rect(0.1, 0, 0.1, 0.1),
          0.004,
        ),
        isTrue,
        reason: 'spacingM must be enforced as real clearance',
      );
      // Far enough apart with the same gap → clear.
      expect(
        PolygonOps.collides(
          _rect(0, 0, 0.1, 0.1),
          _rect(0.12, 0, 0.1, 0.1),
          0.004,
        ),
        isFalse,
      );
    });

    test('containment counts as collision even without edge crossing',
        () {
      expect(
        PolygonOps.collides(
          _rect(0, 0, 0.3, 0.3),
          _rect(0.1, 0.1, 0.05, 0.05),
          0,
        ),
        isTrue,
        reason: 'a piece inside another piece is still a collision',
      );
    });
  });
}
