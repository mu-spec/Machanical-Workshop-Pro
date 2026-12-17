// F07 T-branch engine tests.
//
// Not executed in the authoring workspace (analyze/test are owner-run per
// the Phase 04 standing rule). Expected values are hard-coded from
// independent Python computations with math.sqrt/math.hypot distances,
// independent of the production code.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/engine_api.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/tbranch_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const engine = TBranchEngine();

  group('F07 analytical fixtures', () {
    test('basic T: rm=100, rb=60, α=90°, d=0, t=0', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.pieces, hasLength(1));
      final p = d.pieces.first;
      // Python fixture (rm=0.05, rb=0.03): width 2π·0.03,
      // height = amp + rmn with tessellated saddle (N=55).
      expect(p.bbox.maxX, closeTo(0.1884955592153876, 1e-12));
      expect(p.bbox.maxY, closeTo(0.059992660428975, 1e-12));
      expect(p.netAreaM2, closeTo(0.010339672078302, 1e-12));
      expect(p.grossAreaM2, closeTo(0.010339672078302, 1e-12));
      expect(p.perimeterM, closeTo(0.50208604765012, 1e-9));
      expect(p.cutPathLengthM, p.perimeterM);
      expect(d.canEnterManufacturing, isFalse,
          reason: 'zero thickness is analytical only');
      expect(d.kerfApplied, isFalse);
          });

    test('basic T with thickness t=4 mm', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.004,
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      final p = d.pieces.first;
      expect(d.canEnterManufacturing, isTrue);
      expect(p.bbox.maxX, closeTo(0.175929188601028, 1e-12));
      expect(p.bbox.maxY, closeTo(0.057005650656332, 1e-12));
      expect(p.netAreaM2, closeTo(0.009215598837089, 1e-12));
      expect(p.perimeterM, closeTo(0.47032111377915, 1e-9));
    });

    test('α=60° oblique branch', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': 60 * math.pi / 180,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isFalse);
      final p = out.design!.pieces.first;
      expect(p.bbox.maxX, closeTo(0.1884955592153876, 1e-12));
      expect(p.bbox.maxY, closeTo(0.085681134185814, 1e-12));
      expect(p.netAreaM2, closeTo(0.011767141441047, 1e-12));
      expect(p.perimeterM, closeTo(0.568762771563503, 1e-9));
    });

    test('oblique trace satisfies the cylinder intersection equation', () {
      const double rm = 0.05, rb = 0.03, offset = 0.005;
      final double alpha = math.pi / 3;
      final out = engine.generate(buildRequest(canonical: {
        'mainD': 2 * rm, 'branchD': 2 * rb,
        'angle': alpha, 'offset': offset,
      }));
      final points = out.design!.pieces.single.outerContours.single.sample();
      final int n = points.length - 4;
      double axial(double theta) =>
          (math.sqrt(rm * rm - math.pow(offset + rb * math.cos(theta), 2)) -
              rb * math.sin(theta) * math.cos(alpha)) / math.sin(alpha);
      for (final int i in <int>[0, n ~/ 4, n ~/ 2, 3 * n ~/ 4, n]) {
        final double theta = 2 * math.pi * i / n;
        expect(points[i].x, closeTo(rb * theta, 1e-12));
        expect(points[i].y - points[0].y,
            closeTo(axial(theta) - axial(0), 1e-12));
      }
    });

    test('offset d=10 mm', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.01,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isFalse);
      final p = out.design!.pieces.first;
      expect(p.bbox.maxY, closeTo(0.06999218074114, 1e-12));
      expect(p.netAreaM2, closeTo(0.010615549200253, 1e-12));
      expect(p.perimeterM, closeTo(0.525852386705089, 1e-9));
    });
  });

  group('F07 refusals and invalid input', () {
    test('α=0° (sinα = 0) refuses with no geometry', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': 0.0,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isTrue);
      expect(out.design, isNull);
      expect(out.refusalReason, contains('sinα'));
      expect(out.issues.map((ValidationIssue i) => i.field), contains('angle'));
    });

    test('branch misses the main wall (rm < |d| + rb) refuses', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.07,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.01,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isTrue);
      expect(out.design, isNull);
      expect(out.refusalReason, contains('misses the main wall'));
      expect(out.issues.map((ValidationIssue i) => i.field), contains('offset'));
    });

    test('invalid: non-positive diameters', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.0,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      expect(out.refused, isFalse);
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('mainD'));
    });

    test('invalid: thickness too large for the neutral saddle', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.07,
      ));
      expect(out.refused, isFalse);
      expect(out.design, isNull);
      expect(out.issues, isNotEmpty);
    });

    test('refusal is stable across repeated generation', () {
      final req = buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': 0.0,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      );
      final a = engine.generate(req);
      final b = engine.generate(req);
      expect(a.refused, isTrue);
      expect(b.refused, isTrue);
      expect(a.refusalReason, b.refusalReason);
    });
  });

  group('F07 structure and mesh', () {
    test('metadata', () {
      expect(engine.familyId, 'tbranch');
      expect(engine.engineId, 'f07-tbranch');
      expect(engine.engineVersion, 2);
    });

    test('mesh has main and branch rings', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      final mesh = engine.buildMesh(out.design!);
      expect(mesh, hasLength(4 * 36));
      expect(mesh.first.y, closeTo(0.05, 1e-12));
      expect(mesh[72].y, closeTo(0.03, 1e-12));
    });

    test('saddle low edge sits at y = 0 and the outline is closed', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'mainD': 0.1,
          'branchD': 0.06,
          'angle': math.pi / 2,
          'offset': 0.0,
        },
        thicknessM: 0.0,
      ));
      final pts = out.design!.pieces.first.outerContours.first.sample();
      expect(pts.first.y, closeTo(0.0, 1e-12));
      expect(pts.first.x, closeTo(0.0, 1e-12));
      // Tessellated saddle: 56 stations + two rectangle corners = 58
      // vertices; sample() repeats the first vertex at the close = 59.
      expect(pts.length, 59);
      expect(pts.last, pts.first);
    });
  });
}
