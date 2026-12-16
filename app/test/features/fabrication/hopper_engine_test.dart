/// F05 Hopper engine — fixtures computed independently in Python
/// (hard-coded, never derived from engine code).
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/hopper_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/vec.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const HopperEngine engine = HopperEngine();

  // Python fixture: top 600×400, outlet 300×200, H=500 mm, t=0:
  //   dx=0.15, dy=0.10, leg = 0.5315072906367324
  //   front panel: a=0.6 b=0.3 x1=-0.15, faceH = 0.5099019513592784
  //                area = 0.22945587811167525
  //   side panel:  a=0.4 b=0.2 x1=-0.10, faceH = 0.5220153254455274
  //                area = 0.15660459763365825
  //   total net    = 0.7721209514906671
  //   layout gap   = max(5 mm, 5%·600) = 0.03 → piece1 at 0.63,
  //                piece2 at 1.26
  const Map<String, double> fixture = <String, double>{
    'topW': 0.6,
    'topD': 0.4,
    'outletW': 0.3,
    'outletD': 0.2,
    'H': 0.5,
  };

  GenerationOutcome run({AllowanceSet allowances = const AllowanceSet()}) =>
      engine.generate(buildRequest(canonical: fixture, allowances: allowances));

  group('hopper engine — analytical fixtures', () {
    test('four exact trapezoid panels with the shared leg length', () {
      final GenerationOutcome out = run();
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.approximation.isExact, isTrue);
      expect(d.pieces, hasLength(4));
      expect(d.pieces.map((PatternPiece p) => p.label),
          <String>['Front panel', 'Back panel', 'Right panel', 'Left panel']);

      // Panel areas from the independent fixture.
      expect(d.pieces[0].netAreaM2, closeTo(0.22945587811167525, 1e-12));
      expect(d.pieces[1].netAreaM2, closeTo(0.22945587811167525, 1e-12));
      expect(d.pieces[2].netAreaM2, closeTo(0.15660459763365825, 1e-12));
      expect(d.pieces[3].netAreaM2, closeTo(0.15660459763365825, 1e-12));
      final double total =
          d.pieces.fold<double>(0, (double s, PatternPiece p) => s + p.netAreaM2);
      expect(total, closeTo(0.7721209514906671, 1e-12));

      // Front panel: bbox width = wider edge (0.6), height = faceH.
      expect(d.pieces[0].bbox.maxX - d.pieces[0].bbox.minX,
          closeTo(0.6, 1e-12));
      expect(d.pieces[0].bbox.maxY - d.pieces[0].bbox.minY,
          closeTo(0.5099019513592784, 1e-12));
      // Side panel: width 0.4, height 0.5220153254455274.
      expect(d.pieces[2].bbox.maxX - d.pieces[2].bbox.minX,
          closeTo(0.4, 1e-12));
      expect(d.pieces[2].bbox.maxY - d.pieces[2].bbox.minY,
          closeTo(0.5220153254455274, 1e-12));
    });

    test('leg annotation equals the shared √(Δx²+Δy²+H²)', () {
      final GenerationOutcome out = run();
      final double leg = math.sqrt(
          0.15 * 0.15 + 0.10 * 0.10 + 0.5 * 0.5);
      expect(leg, closeTo(0.5315072906367324, 1e-15));
      // The third dimension annotation on each panel is the leg.
      final DimensionAnnotation legDim = out.design!.pieces[0].dimensions[2];
      expect(legDim.a.distanceTo(legDim.b), closeTo(leg, 1e-12));
      expect(legDim.text, '531.5 mm');
    });

    test('row layout uses the deterministic gap', () {
      final GenerationOutcome out = run();
      final double gap = math.max(0.005, 0.05 * 0.6); // 0.03
      expect(gap, 0.03);
      expect(out.design!.pieces[1].bbox.minX, closeTo(0.63, 1e-12));
      expect(out.design!.pieces[2].bbox.minX, closeTo(1.26, 1e-12));
      expect(out.design!.pieces[3].bbox.minX, closeTo(1.69, 1e-12));
    });

    test('mating legs are congruent across adjacent panels', () {
      final GenerationOutcome out = run();
      // Every panel's leg dimension annotation must be the same length.
      final double leg0 =
          out.design!.pieces[0].dimensions[2].a.distanceTo(
              out.design!.pieces[0].dimensions[2].b);
      for (final PatternPiece p in out.design!.pieces) {
        final double leg = p.dimensions[2].a.distanceTo(p.dimensions[2].b);
        expect(leg, closeTo(leg0, 1e-15));
      }
      expect(leg0, closeTo(0.5315072906367324, 1e-12));
    });

    test('seam and kerf do not touch this family', () {
      // Family rules mark seam as not applicable; kerf stays metadata.
      final GenerationOutcome out =
          run(allowances: seamAllowance(0.005) /* ignored by engine */);
      final PatternDesign d = out.design!;
      expect(d.allowances.kerfApplied, isFalse);
      // Geometry unchanged by the seam attempt: total still the fixture.
      final double total =
          d.pieces.fold<double>(0, (double s, PatternPiece p) => s + p.netAreaM2);
      expect(total, closeTo(0.7721209514906671, 1e-12));
    });

    test('invalid inputs yield field issues and no pattern', () {
      final GenerationOutcome zero = engine.generate(buildRequest(
        canonical: <String, double>{
          'topW': 0,
          'topD': 0.4,
          'outletW': 0.3,
          'outletD': 0.2,
          'H': 0.5,
        },
      ));
      expect(zero.design, isNull);
      expect(zero.issues.map((ValidationIssue i) => i.field), contains('topW'));

      final GenerationOutcome noH = engine.generate(buildRequest(
        canonical: <String, double>{
          'topW': 0.6,
          'topD': 0.4,
          'outletW': 0.3,
          'outletD': 0.2,
          'H': -1,
        },
      ));
      expect(noH.design, isNull);
      expect(noH.issues.map((ValidationIssue i) => i.field), contains('H'));
    });

    test('display mesh covers four panel quads', () {
      final GenerationOutcome out = run();
      final List<Vec3> mesh = engine.buildMesh(out.design!);
      expect(mesh, hasLength(4 * 6));
      for (final Vec3 v in mesh) {
        expect(v.isFinite(), isTrue);
      }
    });

    test('structural validation and DTO round-trip', () {
      final GenerationOutcome out =
          engine.generate(buildRequest(canonical: fixture, quantity: 4));
      final PatternDesign d = out.design!;
      expect(validatePatternStructure(d), isEmpty);
      expect(PatternDesign.decode(d.encode()), d);
      expect(d.quantity, 4);
      expect(d.pieces.every((PatternPiece p) => p.outerContours.single.closureError < 1e-12),
          isTrue);
    });
  });
}
