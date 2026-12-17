/// F01 Cylinder engine — analytical fixtures computed independently in
/// Python (values below are hard-coded, never derived from engine code).
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/cylinder_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/geom_ops.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const CylinderEngine engine = CylinderEngine();

  group('cylinder engine — analytical fixtures', () {
    test('D=100 mm, H=200 mm, t=0 develops to π·D rectangle', () {
      // Python: W = math.pi*0.1 = 0.3141592653589793
      //         area = W*0.2 = 0.06283185307179586
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0,
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.pieces, hasLength(1));
      final PatternPiece p = d.pieces.single;
      final double width = p.bbox.maxX - p.bbox.minX;
      expect(width, closeTo(math.pi * 0.1, 1e-12));
      expect(p.bbox.maxY - p.bbox.minY, closeTo(0.2, 1e-12));
      expect(p.netAreaM2, closeTo(0.06283185307179586, 1e-12));
      expect(p.grossAreaM2, closeTo(0.06283185307179586, 1e-12));
      expect(p.perimeterM, closeTo(2 * (math.pi * 0.1 + 0.2), 1e-12));
      expect(p.cutPathLengthM, p.perimeterM);
      expect(d.approximation.isExact, isTrue);
      expect(d.kerfApplied, isFalse);
      expect(d.canEnterManufacturing, isFalse,
          reason: 'zero thickness is analytical only');
    });

    test('wall thickness develops on the neutral diameter D − t', () {
      // Python: W = math.pi*(0.1-0.003) = 0.30473448739820996
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.003,
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      final double width =
          d.pieces.single.bbox.maxX - d.pieces.single.bbox.minX;
      expect(width, closeTo(math.pi * 0.097, 1e-12));
      expect(width, closeTo(0.30473448739820996, 1e-12));
    });

    test('seam allowance extends the pattern exactly once', () {
      // Python: W = pi*0.097 + 0.005 = 0.30973448739820997
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.003,
        allowances: seamAllowance(0.005),
      ));
      final PatternDesign d = out.design!;
      final double width =
          d.pieces.single.bbox.maxX - d.pieces.single.bbox.minX;
      expect(width, closeTo(0.30973448739820997, 1e-12));
      expect(d.allowances.contourAdjustments, contains('seam'));
      // The seam annotation sits at the lap boundary (x = seam width).
      final LineAnnotation seam = d.pieces.single.lines
          .firstWhere((LineAnnotation l) => l.role == 'seam');
      expect(seam.a.x, closeTo(0.005, 1e-15));
      expect(seam.a.y, 0);
      expect(seam.b.y, closeTo(0.2, 1e-15));
    });

    test('seam disabled keeps the plain circumference', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.003,
        allowances: const AllowanceSet(seamEnabled: false, seamOverlapM: 0.005),
      ));
      final PatternDesign d = out.design!;
      final double width =
          d.pieces.single.bbox.maxX - d.pieces.single.bbox.minX;
      expect(width, closeTo(math.pi * 0.097, 1e-12));
      expect(d.allowances.contourAdjustments, isEmpty);
    });

    test('kerf width never changes Phase 04 geometry', () {
      final GenerationOutcome plain = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.003,
      ));
      final GenerationOutcome withKerf = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.003,
        allowances: kerfAllowance(0.0015),
      ));
      expect(withKerf.design!.kerfApplied, isFalse);
      expect(withKerf.design!.allowances.kerfApplied, isFalse);
      expect(withKerf.design!.pieces.single.bbox.maxX,
          plain.design!.pieces.single.bbox.maxX);
      expect(withKerf.design!.allowances.kerfM, 0.0015);
    });

    test('invalid inputs yield field issues and no pattern', () {
      final GenerationOutcome dZero = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0, 'L': 0.2},
      ));
      expect(dZero.design, isNull);
      expect(dZero.refused, isFalse);
      expect(dZero.issues.map((ValidationIssue i) => i.field), contains('D'));

      final GenerationOutcome lZero = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0},
      ));
      expect(lZero.design, isNull);
      expect(lZero.issues.map((ValidationIssue i) => i.field), contains('L'));

      final GenerationOutcome thick = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0.05, // == D/2 → no material at the neutral line
      ));
      expect(thick.design, isNull);
      expect(thick.issues.map((ValidationIssue i) => i.field), contains('t'));
    });

    test('pattern passes structural validation and DTO round-trip', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.3, 'L': 1.2},
        thicknessM: 0.004,
        allowances: seamAllowance(0.008),
        quantity: 3,
      ));
      final PatternDesign d = out.design!;
      expect(validatePatternStructure(d), isEmpty);

      final String encoded = d.encode();
      final PatternDesign back = PatternDesign.decode(encoded);
      expect(back, d);
      expect(back.pieces.single.outerContours.single.closureError,
          lessThan(1e-12));
      expect(back.quantity, 3);
      expect(back.material.densityKgM3, 7850);
      expect(back.material.densityBasis, 'library-reference');
      expect(back.enteredUnits['D'], 'mm');
    });

    test('round-trip contours have structural equality and matching hashes', () {
      final PatternDesign original = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': 0.2},
        thicknessM: 0,
      )).design!;
      final PatternDesign restored = PatternDesign.decode(original.encode());
      expect(restored, original);
      expect(restored.hashCode, original.hashCode);
      expect(restored.generatedAt.isUtc, isTrue);
      expect(restored.generatedAt.isAtSameMomentAs(original.generatedAt), isTrue);
    });

    test('impossible geometry is refused as invalid input', () {
      // Negative length is nonsense, not a pattern.
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'D': 0.1, 'L': -1},
      ));
      expect(out.design, isNull);
      expect(out.issues, isNotEmpty);
    });
  });
}
