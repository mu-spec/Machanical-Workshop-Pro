/// F04 Offset (eccentric) reducer engine — fixtures computed
/// independently in Python (hard-coded, never derived from engine code).
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/eccentric_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/geom_types.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/vec.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

void main() {
  const EccentricEngine engine = EccentricEngine();

  group('eccentric engine — analytical fixtures', () {
    test('concentric input delegates to the exact radial-line sector', () {
      // F02 fixture values (offset ≤ 1 nm → exact cone maths).
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 1e-12,
        },
      ));
      final PatternDesign d = out.design!;
      expect(d.familyId, 'eccentric');
      expect(d.engineId, 'f04-eccentric');
      expect(d.validation.status, PatternStatus.valid);
      expect(d.approximation.isExact, isTrue);
      expect(d.pieces.single.netAreaM2, closeTo(0.20023802805517624, 1e-12));
      double? ro;
      for (final ContourEdge e in d.pieces.single.outerContours.single.edges) {
        if (e.isArc && ro == null) ro = e.arc!.radius;
      }
      expect(ro, closeTo(0.7648529270389179, 1e-12));
    });

    test('equal diameters at any offset develop to the exact rectangle', () {
      // Python: width = 2π·0.15 = 0.9424777960769379
      //         ruling = √(0.25² + 0.05²) = 0.25495097567963926
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.3,
          'H': 0.25,
          'offset': 0.05,
        },
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.approximation.isExact, isTrue);
      final double width =
          d.pieces.single.bbox.maxX - d.pieces.single.bbox.minX;
      final double height =
          d.pieces.single.bbox.maxY - d.pieces.single.bbox.minY;
      expect(width, closeTo(0.9424777960769379, 1e-12));
      expect(height, closeTo(0.25495097567963926, 1e-12));
      expect(d.pieces.single.netAreaM2,
          closeTo(0.9424777960769379 * 0.25495097567963926, 1e-12));
    });

    test('offset=50 mm unfold matches the independent Python fixture', () {
      // Python (two-circle triangulated unfold, M=122):
      //   area = 0.201683288590185
      //   bbox = (0, 0, 0.697750886138, 0.566516158778)
      //   seam edges = 0.25 / 0.25 (both equal the ruling at θ=0)
      //   chord bound = 0.15·(1 − cos(π/122)) = 4.9729872853043754e-05
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 0.05,
        },
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.canEnterManufacturing, isFalse,
          reason: 'zero thickness is analytical only');

      final PatternPiece p = d.pieces.single;
      expect(p.netAreaM2, closeTo(0.201683288590185, 1e-9));
      expect(p.bbox.minX, closeTo(0, 1e-9));
      expect(p.bbox.minY, closeTo(0, 1e-9));
      expect(p.bbox.maxX, closeTo(0.697750886138, 1e-9));
      expect(p.bbox.maxY, closeTo(0.566516158778, 1e-9));
      expect(p.outerContours.single.closureError, lessThan(1e-9));

      // Seam edges: both equal the ruling at θ = 0, which for this
      // fixture is exactly H = 0.25 m.
      final LineAnnotation seam = p.lines
          .firstWhere((LineAnnotation l) => l.role == 'construction');
      expect(seam.a.distanceTo(seam.b), closeTo(0.25, 1e-12));

      // Chord bound from the closed-form sagitta.
      const double stations = 122;
      final double bound =
          0.15 * (1 - math.cos(math.pi / stations));
      expect(bound, closeTo(4.9729872853043754e-05, 1e-18));
      expect(d.approximation.method, 'triangulated-unfold');
      expect(d.approximation.maxErrorM, closeTo(bound, 1e-15));
      expect(d.kerfApplied, isFalse);
    });

    test('seam lap strip adds exactly S × ruling to the area', () {
      final GenerationOutcome plain = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 0.05,
        },
      ));
      final GenerationOutcome seamed = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 0.05,
        },
        allowances: seamAllowance(0.005),
      ));
      // Python: seamed area = 0.202933288590185; delta = 0.00125
      // = 0.005 × 0.25 (S × ruling at θ=0).
      expect(seamed.design!.validation.status, PatternStatus.valid);
      expect(seamed.design!.pieces.single.netAreaM2,
          closeTo(0.202933288590185, 1e-9));
      final double delta = seamed.design!.pieces.single.netAreaM2 -
          plain.design!.pieces.single.netAreaM2;
      expect(delta, closeTo(0.005 * 0.25, 1e-12));
      expect(seamed.design!.allowances.contourAdjustments, contains('seam'));
      final LineAnnotation seam = seamed.design!.pieces.single.lines
          .firstWhere((LineAnnotation l) => l.role == 'seam');
      expect(seam.a.distanceTo(seam.b), closeTo(0.25, 1e-12));
    });

    test('self-intersecting unfold becomes the m47 non-developable state',
        () {
      // Python: Dl=300, Ds=200, H=50, offset=500 → outline crosses
      // itself (area 0.2514763330661706 retained for inspection).
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.05,
          'offset': 0.5,
        },
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.nonDevelopable);
      expect(d.canEnterManufacturing, isFalse);
      expect(d.pieces.single.netAreaM2, closeTo(0.2514763330661706, 1e-9));
      expect(
        d.validation.issues.map((ValidationIssue i) => i.code),
        contains('self-intersection'),
      );
      expect(
        d.validation.issues.first.message,
        contains('crosses itself'),
      );
    });

    test('invalid inputs yield field issues and no pattern', () {
      final GenerationOutcome inverted = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.4,
          'H': 0.25,
          'offset': 0.05,
        },
      ));
      expect(inverted.design, isNull);
      expect(inverted.issues.map((ValidationIssue i) => i.field),
          contains('Ds'));

      final GenerationOutcome neg = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': -0.05,
        },
      ));
      expect(neg.design, isNull);
      expect(neg.issues.map((ValidationIssue i) => i.field),
          contains('offset'));

      final GenerationOutcome noH = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0,
          'offset': 0.05,
        },
      ));
      expect(noH.design, isNull);
      expect(noH.issues.map((ValidationIssue i) => i.field), contains('H'));
    });

    test('display mesh covers the ruled band as finite triangles', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 0.05,
        },
      ));
      final List<Vec3> mesh = engine.buildMesh(out.design!);
      expect(mesh, hasLength(48 * 6));
      for (final Vec3 v in mesh) {
        expect(v.isFinite(), isTrue);
      }
    });

    test('structural validation and DTO round-trip', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{
          'Dl': 0.3,
          'Ds': 0.2,
          'H': 0.25,
          'offset': 0.05,
        },
        thicknessM: 0.003,
        units: <String, String>{'offset': 'mm'},
      ));
      final PatternDesign d = out.design!;
      expect(validatePatternStructure(d), isEmpty);
      expect(PatternDesign.decode(d.encode()), d);
      expect(d.enteredUnits['offset'], 'mm');
      expect(d.thicknessM, 0.003);
      expect(d.notes, isNotEmpty);
    });
  });
}
