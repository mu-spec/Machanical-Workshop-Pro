/// The fabrication → nesting bridge (docs/phase-04/pattern-dto-handoff.md):
/// the validity gate, kerf double-count guard, stale-fingerprint refusal,
/// tessellation disclosure and full provenance capture.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/application/pattern_bridge.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/geom_types.dart';
import 'package:mwp_workshop/features/fabrication/domain/geometry/vec.dart';
import 'package:mwp_workshop/features/fabrication/domain/pattern/pattern_dto.dart';

PatternDesign _design({
  PatternStatus status = PatternStatus.valid,
  bool kerfApplied = false,
  String fingerprint = 'fp-123',
  int outerCount = 1,
  String approximationMethod = 'sagitta',
}) {
  final Contour2 outer = Contour2.polygon(<Vec2>[
    const Vec2(0, 0),
    const Vec2(0.12, 0),
    const Vec2(0.12, 0.08),
    const Vec2(0, 0.08),
  ]);
  final PatternPiece piece = PatternPiece(
    pieceId: 'p1',
    label: 'Flange',
    index: 0,
    outerContours: <Contour2>[
      for (int i = 0; i < outerCount; i++) outer,
    ],
    holes: const <Contour2>[],
    netAreaM2: 0.12 * 0.08,
    grossAreaM2: 0.12 * 0.08,
    perimeterM: 2 * (0.12 + 0.08),
    cutPathLengthM: 2 * (0.12 + 0.08),
    bbox: const BBox2(minX: 0, minY: 0, maxX: 0.12, maxY: 0.08),
  );
  return PatternDesign(
    designId: 'D1',
    revision: 3,
    familyId: 'duct',
    engineId: 'engine-x',
    engineVersion: 2,
    enteredValues: const <String, double>{'w': 120},
    enteredUnits: const <String, String>{'w': 'mm'},
    canonicalDims: const <String, double>{'w': 0.12},
    material: const MaterialSnapshot(
      materialId: 'mat-1',
      grade: 'A36',
      condition: 'as-rolled',
      revision: 'r1',
      densityKgM3: 7850,
      densityBasis: 'library-reference',
    ),
    thicknessM: 0.003,
    quantity: 2,
    pieces: <PatternPiece>[piece],
    allowances: const AllowanceSet(kerfM: 0.002),
    validation: PatternValidation(status: status),
    approximation: ApproximationInfo(
      method: approximationMethod,
      maxErrorM: approximationMethod == 'exact' ? null : 0.0004,
      basis: 'test',
    ),
    references: const <String>['ref-a'],
    inputFingerprint: fingerprint,
    generatedAt: DateTime.utc(2026, 1, 1),
    kerfApplied: kerfApplied,
    notes: const <String>['n'],
  );
}

void main() {
  group('bridge gate', () {
    test('a valid kerf-free design becomes pieces with full provenance',
        () {
      final PatternBridgeResult r = bridgePatternToNesting(_design());
      expect(r.ok, isTrue, reason: r.refusal);
      expect(r.pieces, hasLength(1));
      final PatternPieceDraft d = r.pieces.single;
      expect(d.sourcePieceId, 'p1');
      expect(d.spec.polygon, isNotNull);
      expect(d.spec.polygon!.length, greaterThanOrEqualTo(8),
          reason: 'the outline was tessellated into vertices');
      expect(d.spec.quantity, 2);

      final Map<String, Object?> p = r.provenance;
      expect(p['designId'], 'D1');
      expect(p['revision'], 3);
      expect(p['kerfApplied'], isFalse);
      expect(p['inputFingerprint'], 'fp-123');
      expect(p['validationStatus'], 'valid');
      expect(p['materialId'], 'mat-1');
      expect(p['thicknessM'], 0.003);
      expect(p['quantity'], 2);
      expect(p['engineId'], 'engine-x');
      expect(p['source'], 'fabrication-pattern-dto');
      expect(p['tessellationWorstErrorM'], greaterThanOrEqualTo(0));
      expect('${p['tessellationDisclosed']}', isNotEmpty);
    });

    test('an invalid design carries no cutting geometry and is refused',
        () {
      final PatternBridgeResult r = bridgePatternToNesting(
          _design(status: PatternStatus.invalidInput));
      expect(r.ok, isFalse);
      expect(r.pieces, isEmpty);
      expect(r.refusal, contains('invalidInput'));
    });

    test('applied kerf is refused — the solver applies it once', () {
      final PatternBridgeResult r =
          bridgePatternToNesting(_design(kerfApplied: true));
      expect(r.ok, isFalse);
      expect(r.refusal, contains('double-compensate'));
    });

    test('a stale fingerprint is refused', () {
      final PatternBridgeResult r = bridgePatternToNesting(
        _design(),
        expectedFingerprint: 'something-else',
      );
      expect(r.ok, isFalse);
      expect(r.refusal, contains('stale'));
    });

    test('a multi-body piece is refused, never approximated', () {
      final PatternBridgeResult r =
          bridgePatternToNesting(_design(outerCount: 2));
      expect(r.ok, isFalse);
      expect(r.refusal, contains('outer contours'));
    });

    test('an empty fingerprint cannot prove provenance', () {
      final PatternBridgeResult r =
          bridgePatternToNesting(_design(fingerprint: '  '));
      expect(r.ok, isFalse);
      expect(r.refusal, contains('fingerprint'));
    });
  });

  group('provenance codec', () {
    test('encode/decode round-trip keeps types', () {
      final Map<String, Object?> p = <String, Object?>{
        'designId': 'D9',
        'revision': 7,
        'nested': <Object?>['a', 1, true],
      };
      final String raw = encodeProvenance(p);
      final Map<String, Object?>? back = decodeProvenance(raw);
      expect(back, isNotNull);
      expect(back!['designId'], 'D9');
      expect(back['revision'], 7);
      expect((back['nested'] as List<Object?>).length, 3);
      expect(decodeProvenance(null), isNull);
      expect(decodeProvenance('   '), isNull);
      expect(decodeProvenance('[1,2]'), isNull,
          reason: 'non-objects are refused, not coerced');
    });
  });
}
