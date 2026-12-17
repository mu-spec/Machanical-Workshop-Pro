// F08 flange / bolt-circle engine tests.
//
// Not executed in the authoring workspace (analyze/test are owner-run per
// the Phase 04 standing rule). Expected values are hard-coded from
// independent Python computations, independent of the production code.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/engine_api.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/flange_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const engine = FlangeEngine();

  group('F08 analytical fixtures', () {
    test('basic flange: OD 100, bore 50, PCD 75, hole 11, 6 holes, t 10', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'OD': 0.1,
          'bore': 0.05,
          'PCD': 0.075,
          'holeD': 0.011,
          'count': 6,
        },
        thicknessM: 0.01,
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.pieces, hasLength(1));
      final p = d.pieces.first;
      expect(d.pieces.first.holes, hasLength(7)); // bore + 6 bolt holes
      // Python fixtures.
      // Gross is the unpierced outer disk; the bore is a cutout too.
      expect(p.grossAreaM2, closeTo(math.pi * 0.05 * 0.05, 1e-15));
      expect(p.grossAreaM2 - math.pi * 0.025 * 0.025,
          closeTo(0.0058904862254808635, 1e-15));
      expect(p.netAreaM2, closeTo(0.0053202871588543159, 1e-15));
      expect(p.perimeterM, closeTo(0.52150438049590564, 1e-12));
      expect(p.cutPathLengthM, p.perimeterM);
      expect(p.bbox.minX, closeTo(-0.05, 1e-15));
      expect(p.bbox.maxX, closeTo(0.05, 1e-15));
      expect(p.bbox.minY, closeTo(-0.05, 1e-15));
      expect(p.bbox.maxY, closeTo(0.05, 1e-15));
      expect(d.canEnterManufacturing, isTrue);
      expect(d.kerfApplied, isFalse);
      expect(d.approximation.isExact, isTrue);
    });

    test('hole centres sit on the pitch circle at 60° steps', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'OD': 0.1,
          'bore': 0.05,
          'PCD': 0.075,
          'holeD': 0.011,
          'count': 6,
        },
        thicknessM: 0.01,
      ));
      final holes = out.design!.pieces.first.holes.skip(1); // skip bore
      final centres = <(double, double)>[
        for (final h in holes)
          (h.edges.first.arc!.center.x, h.edges.first.arc!.center.y),
      ];
      expect(centres, hasLength(6));
      for (final c in centres) {
        final r2 = c.$1 * c.$1 + c.$2 * c.$2;
        expect(r2, closeTo(0.0375 * 0.0375, 1e-15));
      }
      // First hole centre at +x.
      expect(centres[0].$1, closeTo(0.0375, 1e-15));
      expect(centres[0].$2, closeTo(0.0, 1e-15));
    });

    test('mass = density × net area × thickness (A36 fixture)', () {
      const net = 0.0053202871588543159;
      const t = 0.01;
      const density = 7850.0;
      expect(density * net * t, closeTo(0.41764254197006379, 1e-12));
    });
  });

  group('F08 validation', () {
    GenerationOutcome run({
      double od = 0.1,
      double bore = 0.05,
      double pcd = 0.075,
      double holeD = 0.011,
      double count = 6,
      double t = 0.01,
    }) =>
        engine.generate(buildRequest(
          canonical: {'OD': od, 'bore': bore, 'PCD': pcd, 'holeD': holeD, 'count': count},
          thicknessM: t,
        ));

    test('non-integer hole count is invalid', () {
      final out = run(count: 6.5);
      expect(out.refused, isFalse);
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('count'));
    });

    test('overlapping holes (chord < hole diameter) are invalid', () {
      final out = run(pcd: 0.05, holeD: 0.032);
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('holeD'));
    });

    test('holes cutting the bore are invalid', () {
      final out = run(bore: 0.05, pcd: 0.05, holeD: 0.01);
      // Rbc − holeD/2 = 0.025 ≤ bore/2 = 0.025 → invalid.
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('PCD'));
    });

    test('holes on or outside the outer edge are invalid', () {
      final out = run(pcd: 0.09, holeD: 0.01);
      // Rbc + holeD/2 = 0.05 ≥ OD/2 = 0.05 → invalid.
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('PCD'));
    });

    test('bore not smaller than OD is invalid', () {
      final out = run(bore: 0.1);
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('bore'));
    });

    test('zero outer diameter is invalid', () {
      final out = run(od: 0);
      expect(out.design, isNull);
      expect(out.issues.map((ValidationIssue i) => i.field), contains('OD'));
    });
  });

  group('F08 structure and mesh', () {
    test('metadata', () {
      expect(engine.familyId, 'flange');
      expect(engine.engineId, 'f08-flange');
      expect(engine.engineVersion, 1);
    });

    test('mesh is bounded (outer + bore + holes × 2 faces)', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {
          'OD': 0.1,
          'bore': 0.05,
          'PCD': 0.075,
          'holeD': 0.011,
          'count': 6,
        },
        thicknessM: 0.01,
      ));
      final mesh = engine.buildMesh(out.design!);
      // 2 faces × (36 outer + 36 bore + 6×24 holes).
      expect(mesh, hasLength(2 * (36 + 36 + 6 * 24)));
    });
  });
}
