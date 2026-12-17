/// F03 Segmented elbow engine — analytical fixtures computed
/// independently in Python (hard-coded, never derived from engine code).
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/elbow_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/vec.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const ElbowEngine engine = ElbowEngine();

  // Reference fixture: D=100 mm, Rc=150 mm, β=90°, N=4, t=0.
  // Python values (independent):
  //   gamma   = 0.39269908169872414 (22.5°)
  //   tan(g/2)= 0.198912367379658
  //   c0 = tan·Rc = 0.0298368551069487
  //   c1 = tan·Rn = 0.009945618368982901   (Rn = 0.05)
  //   W  = 2π·Rn  = 0.3141592653589793
  //   height = 2(c0+c1) = 0.0795649469518632
  //   band area (analytic) = W·2c0 = 0.018747048962042625
  //   sampled at 72 chords: 0.01874704896204263 (same to 3.5e-18)
  //   chord bound = π²·Rn·tan(γ/2)/(2·72²) = 9.46752689294645e-06
  const Map<String, double> fixture = <String, double>{
    'D': 0.1,
    'Rc': 0.15,
    'beta': math.pi / 2,
    'N': 4,
  };

  GenerationOutcome run({AllowanceSet allowances = const AllowanceSet(), double t = 0}) {
    return engine.generate(buildRequest(
      canonical: fixture,
      thicknessM: t,
      units: <String, String>{'beta': '°', 'N': 'pcs'},
      allowances: allowances,
    ));
  }

  group('elbow engine — analytical fixtures', () {
    test('90°/4 segments develop four congruent cosine bands', () {
      final GenerationOutcome out = run();
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.pieces, hasLength(4));

      const double c0 = 0.0298368551069487;
      const double c1 = 0.009945618368982901;
      const double width = 0.3141592653589793;
      const double height = 0.0795649469518632;
      const double area = 0.018747048962042625;

      for (final PatternPiece p in d.pieces) {
        expect(p.bbox.maxX - p.bbox.minX, closeTo(width, 1e-12));
        expect(p.bbox.maxY - p.bbox.minY, closeTo(height, 1e-12));
        expect(p.netAreaM2, closeTo(area, 1e-12));
        expect(p.grossAreaM2, closeTo(area, 1e-12));
        expect(p.outerContours.single.closureError, lessThan(1e-12));
      }

      // Row layout: deterministic gap = max(5 mm, 5% of width).
      final double gap = math.max(0.005, 0.05 * width);
      expect(d.pieces[1].bbox.minX, closeTo(width + gap, 1e-12));
      expect(d.pieces[3].bbox.minX, closeTo(3 * (width + gap), 1e-12));

      // Approximation disclosure matches the closed-form bound.
      const double bound = 9.46752689294645e-06;
      expect(d.approximation.isExact, isFalse);
      expect(d.approximation.maxErrorM, closeTo(bound, 1e-15));
      expect(d.approximation.method, 'sampled-plane-trace');
      expect(d.canEnterManufacturing, isFalse,
          reason: 'zero thickness is analytical only');
      expect(d.kerfApplied, isFalse);
    });

    test('cosine trace values match the independent formula', () {
      final GenerationOutcome out = run();
      final PatternPiece p0 = out.design!.pieces.first;
      final List<Vec2> pts = p0.outerContours.single.sample();
      // Bottom edge runs first: point[0] is (xOff, shift − (c0+c1)) = y 0.
      expect(pts.first.y, closeTo(0, 1e-15));
      // At θ = π the bottom edge sits at v = 2·c1 after the shift.
      // With 72 chords over exactly 2π, index 36 is θ = π.
      const double c1 = 0.009945618368982901;
      expect(pts[36].y, closeTo(2 * c1, 1e-15));
      // At θ = π the top trace is 2c0; its peak 2(c0+c1)
      // occurs at θ = 0, not π.
      const double atPi = 2 * 0.0298368551069487;
      // Sampled contour: bottom[0..72] at indices 0..72, right edge adds
      // top[72] at 73, then top runs backwards: top[k] at 73 + (72 − k).
      // θ=π on the top edge is k=36 → index 109.
      expect(pts[109].y, closeTo(atPi, 1e-15));
    });

    test('seam allowance opens the band exactly once', () {
      // Python S=4 mm: W = 0.3181592653589793, chords = 73,
      // sampled area = 0.019065173576721498,
      // bound = 9.209919199293375e-06,
      // seam line v (shifted): 3.180900854606733e-05 … 0.07953313794331712.
      final GenerationOutcome out = run(allowances: seamAllowance(0.004));
      final PatternDesign d = out.design!;
      final PatternPiece p0 = d.pieces.first;
      expect(p0.bbox.maxX - p0.bbox.minX, closeTo(0.3181592653589793, 1e-12));
      expect(p0.netAreaM2, closeTo(0.019065173576721498, 1e-12));
      expect(d.approximation.maxErrorM, closeTo(9.209919199293375e-06, 1e-16));
      expect(d.allowances.contourAdjustments, contains('seam'));

      final LineAnnotation seam = p0.lines
          .firstWhere((LineAnnotation l) => l.role == 'seam');
      expect(seam.a.x, closeTo(0.004, 1e-15));
      expect(seam.a.y, closeTo(3.180900854606733e-05, 1e-12));
      expect(seam.b.y, closeTo(0.07953313794331712, 1e-12));
    });

    test('unsupported bend radius is refused with no geometry', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'D': 0.1,
          'Rc': 0.04, // < Rn = 0.05 → segments overlap
          'beta': math.pi / 2,
          'N': 4,
        },
      ));
      expect(out.design, isNull);
      expect(out.refused, isTrue);
      expect(out.refusalReason, contains('overlap'));
      expect(out.issues.map((ValidationIssue i) => i.field), contains('Rc'));
    });

    test('90° segments (β=180°, N=2) are refused as unfabricable', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'D': 0.1,
          'Rc': 0.15,
          'beta': math.pi,
          'N': 2,
        },
      ));
      expect(out.design, isNull);
      expect(out.refused, isTrue);
      expect(out.refusalReason, contains('90°'));
    });

    test('invalid inputs yield field issues and no pattern', () {
      final GenerationOutcome n = engine.generate(buildRequest(
        canonical: <String, double>{
          'D': 0.1,
          'Rc': 0.15,
          'beta': math.pi / 2,
          'N': 1,
        },
      ));
      expect(n.design, isNull);
      expect(n.refused, isFalse);
      expect(n.issues.map((ValidationIssue i) => i.field), contains('N'));

      final GenerationOutcome beta = engine.generate(buildRequest(
        canonical: <String, double>{
          'D': 0.1,
          'Rc': 0.15,
          'beta': 0,
          'N': 4,
        },
      ));
      expect(beta.design, isNull);
      expect(beta.issues.map((ValidationIssue i) => i.field), contains('beta'));

      final GenerationOutcome thick = engine.generate(buildRequest(
        canonical: fixture,
        thicknessM: 0.1, // == D
      ));
      expect(thick.design, isNull);
      expect(thick.issues.map((ValidationIssue i) => i.field), contains('t'));
    });

    test('display mesh covers every segment as finite triangles', () {
      final GenerationOutcome out = run();
      final List<Vec3> mesh = engine.buildMesh(out.design!);
      // 4 segments × 48 quads × 2 triangles × 3 vertices.
      expect(mesh, hasLength(4 * 48 * 6));
      for (final Vec3 v in mesh) {
        expect(v.isFinite(), isTrue);
      }
    });

    test('structural validation and DTO round-trip', () {
      final GenerationOutcome out = run(t: 0.003);
      final PatternDesign d = out.design!;
      expect(validatePatternStructure(d), isEmpty);
      expect(PatternDesign.decode(d.encode()), d);
      expect(d.enteredValues['N'], 4);
      expect(d.enteredUnits['beta'], '°');
      expect(d.enteredUnits['N'], 'pcs');
      expect(d.thicknessM, 0.003);
      expect(d.material.materialId, 'astm-a36');
    });
  });
}
