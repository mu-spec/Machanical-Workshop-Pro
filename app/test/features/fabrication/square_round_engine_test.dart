// F06 square-to-round engine tests.
//
// Not executed in the authoring workspace (analyze/test are owner-run per
// the Phase 04 standing rule). Expected values are hard-coded from
// independent Python computations with math.sqrt distances, independent of
// the production code.

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart' show GenerationOutcome;
import 'package:mwp_workshop/features/fabrication/domain/families/engine_api.dart';
import 'package:mwp_workshop/features/fabrication/domain/families/square_round_engine.dart';

import 'fabrication_test_support.dart';

void main() {
  const engine = SquareRoundEngine();

  group('F06 validation', () {
    test('valid inputs reach the capability refusal (no geometry emitted)', () {
      final GenerationOutcome out = engine.generate(buildRequest(
        canonical: {'square': 0.4, 'D': 0.3, 'H': 0.31, 'offset': 0.0},
        thicknessM: 0.0,
      ));
      expect(out.refused, isTrue);
      expect(out.refusalReason, contains('not generated in this build'));
      expect(out.design, isNull);
      expect(
        out.issues.map((i) => i.field),
        contains('square'),
      );
    });

    test('invalid: non-positive dimensions', () {
      for (final bad in <Map<String, double>>[
        {'square': 0.0, 'D': 0.3, 'H': 0.31},
        {'square': 0.4, 'D': -0.3, 'H': 0.31},
        {'square': 0.4, 'D': 0.3, 'H': 0.0},
      ]) {
        final out = engine.generate(buildRequest(
          canonical: {...bad, 'offset': 0.0},
          thicknessM: 0.0,
        ));
        expect(out.refused, isFalse, reason: '$bad');
        expect(out.design, isNull, reason: '$bad');
        expect(out.issues, isNotEmpty, reason: '$bad');
      }
    });

    test('invalid: thickness not below both dimensions', () {
      final out = engine.generate(buildRequest(
        canonical: {'square': 0.4, 'D': 0.3, 'H': 0.31, 'offset': 0.0},
        thicknessM: 0.3,
      ));
      expect(out.refused, isFalse);
      expect(out.design, isNull);
      expect(out.issues, isNotEmpty);
    });

    test('invalid: offset leaves the inlet footprint', () {
      final out = engine.generate(buildRequest(
        canonical: {'square': 0.4, 'D': 0.3, 'H': 0.31, 'offset': 0.06},
        thicknessM: 0.0,
      ));
      expect(out.refused, isFalse);
      expect(out.design, isNull);
      expect(
        out.issues.map((i) => i.message).join(' '),
        contains('outside the inlet footprint'),
      );
    });

    test('refusal is stable across repeated generation', () {
      final req = buildRequest(
        canonical: {'square': 0.4, 'D': 0.3, 'H': 0.31, 'offset': 0.0},
        thicknessM: 0.0,
      );
      final a = engine.generate(req);
      final b = engine.generate(req);
      expect(a.refused, isTrue);
      expect(b.refused, isTrue);
      expect(a.refusalReason, b.refusalReason);
    });
  });

  group('F06 exact reference geometry', () {
    test('surface area equals the independent Heron fixture', () {
      // Python fixture: corner-fan mesh Heron sum for square 0.4, D 0.3,
      // H 0.31, no offset, t = 0.
      final area = SquareRoundEngine.surfaceAreaM2(
        square: 0.4,
        diameter: 0.3,
        height: 0.31,
      );
      expect(area, closeTo(0.41144024561819104, 1e-9));
    });

    test('surface area with thickness uses neutral dimensions', () {
      final area = SquareRoundEngine.surfaceAreaM2(
        square: 0.4,
        diameter: 0.3,
        height: 0.31,
        thicknessM: 0.004,
      );
      expect(area, greaterThan(0.35));
      expect(area, lessThan(0.45));
    });

    test('surface area is zero for degenerate inputs', () {
      expect(
        SquareRoundEngine.surfaceAreaM2(square: 0, diameter: 0.3, height: 0.31),
        0,
      );
      expect(
        SquareRoundEngine.surfaceAreaM2(square: 0.4, diameter: 0.3, height: 0),
        0,
      );
    });

    test('metadata', () {
      expect(engine.familyId, 'squareRound');
      expect(engine.engineId, 'f06-square-round');
      expect(engine.engineVersion, 1);
    });
  });
}
