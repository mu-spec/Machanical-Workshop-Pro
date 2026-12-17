/// Calibration maths for m69: uniform scale, four-corner DLT with
/// conditioning refusals, and computed (never invented) uncertainty.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/annotation/domain/calibration.dart';

void main() {
  const CalibrationService svc = CalibrationService();

  group('uniform-scale calibration', () {
    test('recovers the exact scale from a known segment', () {
      final CalibrationResult r = svc.calibrateUniform(
        pageWidthPt: 595,
        pageHeightPt: 842,
        p1: const <double>[100, 100],
        p2: const <double>[300, 100], //200 pt long
        lengthM: 0.1, //100 mm
      );
      expect(r.ok, isTrue, reason: r.issues.toString());
      final CalibrationRecord rec = r.record!;
      expect(rec.method, CalibrationMethod.uniformScale);
      expect(rec.scaleMPerPt, closeTo(0.1 / 200, 1e-12));
      expect(rec.uncertaintyPercent, greaterThan(0),
          reason: 'uncertainty is computed from tap jitter, not claimed0');
      expect(rec.uncertaintyPercent, lessThan(10));
      // Measuring the same segment gives the reference length back.
      final List<double>? a =
          rec.pageToMetres(100, 100);
      final List<double>? b = rec.pageToMetres(300, 100);
      expect(a, isNotNull);
      expect(b, isNotNull);
      final double d = (b![0] - a![0]).abs();
      expect(d, closeTo(0.1, 1e-9));
    });

    test('refuses a tap-precision-limited reference', () {
      final CalibrationResult r = svc.calibrateUniform(
        pageWidthPt: 595,
        pageHeightPt: 842,
        p1: const <double>[10, 10],
        p2: const <double>[12, 10], //2 pt — below the floor
        lengthM: 0.05,
      );
      expect(r.ok, isFalse);
      expect(r.issues.map((CalibrationIssue i) => i.code),
          contains('reference-too-short'));
    });

    test('refuses a non-positive length', () {
      final CalibrationResult r = svc.calibrateUniform(
        pageWidthPt: 595,
        pageHeightPt: 842,
        p1: const <double>[10, 10],
        p2: const <double>[200, 10],
        lengthM: 0,
      );
      expect(r.ok, isFalse);
      expect(r.issues.map((CalibrationIssue i) => i.code),
          contains('bad-length'));
    });
  });

  group('four-corner homography', () {
    test('solves a synthetic perspective rectangle and maps points', () {
      // Ground truth: a100×60 mm rectangle drawn as a trapezoid on the
      // page — corners in pt, world in metres.
      final List<List<double>> corners = <List<double>>[
        <double>[50, 60],
        <double>[350, 40], // top edge tilted → perspective present
        <double>[380, 300],
        <double>[30, 320],
      ];
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: corners,
        worldWidthM: 0.1,
        worldHeightM: 0.06,
      );
      expect(r.ok, isTrue, reason: r.issues.toString());
      final CalibrationRecord rec = r.record!;
      expect(rec.method, CalibrationMethod.homographyQuad);
      expect(rec.homography, hasLength(8));
      // The four corners must map to the rectangle's corners.
      final List<double>? tl = rec.pageToMetres(50, 60);
      final List<double>? br = rec.pageToMetres(380, 300);
      expect(tl, isNotNull);
      expect(br, isNotNull);
      expect(tl![0], closeTo(0, 1e-6));
      expect(tl[1], closeTo(0, 1e-6));
      expect(br![0], closeTo(0.1, 1e-6));
      expect(br[1], closeTo(0.06, 1e-6));
      expect(rec.uncertaintyPercent, greaterThan(0));
      expect(rec.uncertaintyPercent, lessThan(100));
    });

    test('refuses a bow-tie (non-convex) corner order', () {
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: <List<double>>[
          <double>[50, 60],
          <double>[350, 300], // crossed on purpose
          <double>[380, 40],
          <double>[30, 320],
        ],
        worldWidthM: 0.1,
        worldHeightM: 0.06,
      );
      expect(r.ok, isFalse);
      expect(
        r.issues.map((CalibrationIssue i) => i.code),
        anyOf(contains('non-convex'), contains('collinear')),
      );
    });

    test('refuses a tiny reference area', () {
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: <List<double>>[
          <double>[100, 100],
          <double>[108, 100],
          <double>[108, 105],
          <double>[100, 105],
        ],
        worldWidthM: 0.1,
        worldHeightM: 0.06,
      );
      expect(r.ok, isFalse);
      expect(r.issues.map((CalibrationIssue i) => i.code),
          contains('area-too-small'));
    });

    test('refuses an aspect far from the entered rectangle', () {
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: <List<double>>[
          <double>[50, 60],
          <double>[450, 60],
          <double>[450, 380],
          <double>[50, 380],
        ],
        worldWidthM: 0.5, // world is a wide strip; page mark is tall-ish
        worldHeightM: 0.01,
      );
      expect(r.ok, isFalse);
      expect(r.issues.map((CalibrationIssue i) => i.code),
          contains('aspect-mismatch'));
    });

    test('records the plane-only limitation as a warning', () {
      final CalibrationResult r = svc.calibrateQuad(
        pageWidthPt: 595,
        pageHeightPt: 842,
        corners: <List<double>>[
          <double>[50, 60],
          <double>[350, 50],
          <double>[370, 300],
          <double>[40, 310],
        ],
        worldWidthM: 0.1,
        worldHeightM: 0.08,
      );
      expect(r.ok, isTrue, reason: r.issues.toString());
      expect(
        r.record!.warnings.join(' ').toLowerCase(),
        contains('out-of-plane'),
      );
      expect(r.record!.warnings.join(' ').toLowerCase(),
          contains('not metrology-grade'));
    });
  });
}
