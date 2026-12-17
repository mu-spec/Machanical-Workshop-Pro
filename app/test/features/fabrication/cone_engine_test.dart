/// F02 Concentric cone / reducer engine — analytical fixtures computed
/// independently in Python (hard-coded, never derived from engine code).
///
/// **Not executed in the authoring workspace** — `flutter test` is
/// prohibited by the owner. These run locally.
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/cone_engine.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/geom_ops.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/geom_types.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

import 'fabrication_test_support.dart';

/// Pull the single outer arc of the first piece.
GeomArc outerArc(PatternDesign d) {
  for (final ContourEdge e in d.pieces.single.outerContours.single.edges) {
    if (e.isArc) return e.arc!;
  }
  fail('pattern has no arc edge');
}

void main() {
  const ConeEngine engine = ConeEngine();

  group('cone engine — analytical fixtures', () {
    test('frustum Dl=300 Ds=200 H=250 t=0 develops an exact sector', () {
      // Python:
      //   S   = sqrt(0.25^2 + 0.05^2) = 0.25495097567963926
      //   Ro  = S*0.15/0.05           = 0.7648529270389179
      //   Ri  = S*0.10/0.05           = 0.5099019513592786
      //   th  = 2*pi*0.05/S           = 1.2322340188010839
      //   area= th/2*(Ro^2-Ri^2)      = 0.20023802805517624
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.2, 'H': 0.25},
        thicknessM: 0,
      ));
      expect(out.refused, isFalse);
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.approximation.isExact, isTrue);

      final GeomArc arc = outerArc(d);
      expect(arc.radius, closeTo(0.7648529270389179, 1e-12));
      expect(arc.sweep, closeTo(1.2322340188010839, 1e-12));

      // Independent identity: sector area = θ/2·(Ro²−Ri²).
      const double ro = 0.7648529270389179;
      const double ri = 0.5099019513592786;
      const double th = 1.2322340188010839;
      final double analytic = th / 2 * (ro * ro - ri * ri);
      expect(analytic, closeTo(0.20023802805517624, 1e-15));

      // The engine's exact line+arc integration must match it.
      final double area =
          contourAbsArea(d.pieces.single.outerContours.single);
      expect(area, closeTo(analytic, 1e-12));
      expect(d.pieces.single.netAreaM2, closeTo(analytic, 1e-12));
      expect(d.pieces.single.grossAreaM2, closeTo(analytic, 1e-12));
      expect(d.pieces.single.bbox.minX, closeTo(ri * math.cos(th), 1e-12));
      expect(d.pieces.single.bbox.minY, closeTo(0, 1e-12));
    });

    test('mid-wall neutral offsets radii by δ = (t/2)·S/H', () {
      // Python t=4 mm:
      //   delta = 0.002*S/H           = 0.0020396078054371143
      //   Ro    = S*(0.15-d)/0.05     = 0.754452927038918
      //   Ri    = S*(0.10-d)/0.05     = 0.49950195135927866
      //   area  = 0.19697077169544286
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.2, 'H': 0.25},
        thicknessM: 0.004,
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);

      // Independent recomputation of the convention:
      const double dr = 0.05;
      const double h = 0.25;
      final double s = math.sqrt(h * h + dr * dr);
      final double delta = (0.004 / 2) * s / h;
      final double ro = s * (0.15 - delta) / dr;
      final double ri = s * (0.10 - delta) / dr;
      expect(delta, closeTo(0.0020396078054371143, 1e-15));
      expect(ro, closeTo(0.754452927038918, 1e-15));
      expect(ri, closeTo(0.49950195135927866, 1e-15));

      final GeomArc arc = outerArc(d);
      expect(arc.radius, closeTo(ro, 1e-12));
      // Inner radius from the inner arc edge.
      double? riFound;
      for (final ContourEdge e in d.pieces.single.outerContours.single.edges) {
        if (e.isArc && e.arc!.radius < arc.radius) riFound = e.arc!.radius;
      }
      expect(riFound, isNotNull);
      expect(riFound!, closeTo(ri, 1e-12));
      expect(d.pieces.single.netAreaM2, closeTo(0.19697077169544286, 1e-12));
    });

    test('equal diameters fall back to the cylinder rectangle', () {
      // Python: pi*0.3 = 0.9424777960769379
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.3, 'H': 0.5},
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.pieces.single.label, contains('equal'));
      final double width =
          d.pieces.single.bbox.maxX - d.pieces.single.bbox.minX;
      expect(width, closeTo(0.9424777960769379, 1e-12));
      // Rectangle: no arcs.
      for (final ContourEdge e in d.pieces.single.outerContours.single.edges) {
        expect(e.isLine, isTrue);
      }
    });

    test('full cone (Ds=0) is an exact sector with Ri = 0', () {
      // Python t=0:
      //   S=Ro=0.4272001872658766, th=2.206173649194512,
      //   area=0.20131334548899926
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0, 'H': 0.4},
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      final GeomArc arc = outerArc(d);
      expect(arc.radius, closeTo(0.4272001872658766, 1e-12));
      expect(arc.sweep, closeTo(2.206173649194512, 1e-12));
      expect(d.pieces.single.netAreaM2, closeTo(0.20131334548899926, 1e-12));
      // Apex edges: radial lines meet at the origin.
      expect(
        d.pieces.single.outerContours.single.edges
            .where((ContourEdge e) => e.isLine),
        hasLength(2),
      );
    });

    test('full cone with thickness stays exact (mid-wall apex on axis)', () {
      // Python t=4 mm: rln=0.14786399906367062, Ro=0.4211168539325433,
      // area=0.19562076076903318
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0, 'H': 0.4},
        thicknessM: 0.004,
      ));
      final PatternDesign d = out.design!;
      expect(d.validation.status, PatternStatus.valid);
      expect(d.approximation.isExact, isTrue);
      final GeomArc arc = outerArc(d);
      expect(arc.radius, closeTo(0.4211168539325433, 1e-12));
      expect(d.pieces.single.netAreaM2, closeTo(0.19562076076903318, 1e-12));
    });

    test('seam allowance extends the sweep exactly once', () {
      final GenerationOutcome base = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.2, 'H': 0.25},
      ));
      final GenerationOutcome seamed = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.2, 'H': 0.25},
        allowances: seamAllowance(0.005),
      ));
      final double ro = outerArc(base.design!).radius;
      final double th = outerArc(base.design!).sweep;
      final double expected = th + 0.005 / ro;
      expect(outerArc(seamed.design!).sweep, closeTo(expected, 1e-12));
      expect(seamed.design!.allowances.contourAdjustments, contains('seam'));
      // Seam line sits at the unextended sweep angle.
      final LineAnnotation seam = seamed.design!.pieces.single.lines
          .firstWhere((LineAnnotation l) => l.role == 'seam');
      expect(seam.b.x, closeTo(ro * math.cos(th), 1e-9));
      expect(seam.b.y, closeTo(ro * math.sin(th), 1e-9));
    });

    test('invalid inputs yield field issues and no pattern', () {
      final GenerationOutcome inverted = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.4, 'H': 0.25},
      ));
      expect(inverted.design, isNull);
      expect(inverted.issues.map((ValidationIssue i) => i.field),
          contains('Ds'));

      final GenerationOutcome noHeight = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.2, 'H': 0},
      ));
      expect(noHeight.design, isNull);
      expect(noHeight.issues.map((ValidationIssue i) => i.field),
          contains('H'));

      // Wall thicker than the small end: no honest mid-wall surface.
      final GenerationOutcome thick = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.3, 'Ds': 0.004, 'H': 0.25},
        thicknessM: 0.004,
      ));
      expect(thick.design, isNull);
      expect(thick.issues.map((ValidationIssue i) => i.field), contains('t'));
    });

    test('structural validation and DTO round-trip', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: <String, double>{'Dl': 0.6, 'Ds': 0.3, 'H': 0.4},
        thicknessM: 0.003,
        quantity: 2,
      ));
      final PatternDesign d = out.design!;
      expect(validatePatternStructure(d), isEmpty);
      expect(PatternDesign.decode(d.encode()), d);
      expect(d.pieces.single.outerContours.single.closureError,
          lessThan(1e-9));
      expect(d.enteredValues['Dl'], 0.6);
      expect(d.thicknessM, 0.003);
    });
  });
}
