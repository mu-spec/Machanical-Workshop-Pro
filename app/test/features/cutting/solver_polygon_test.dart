/// The deterministic bounded polygon solver: real placements inside
/// stock, outline collision with spacing, grain/rotation rules,
/// honest unplaced pieces, conservation, and bit-identical reruns.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/polygon_ops.dart';
import 'package:mwp_workshop/features/cutting/domain/plan_validator.dart';
import 'package:mwp_workshop/features/cutting/domain/solver_polygon.dart';

void main() {
  CutJobInput _job({
    required List<PieceSpec> pieces,
    List<StockSpec>? stocks,
    CutConstraints constraints = const CutConstraints(
      kerfM: 0.002,
      trimM: 0.01,
      minOffcutM: 0.01,
      guillotine: false,
      rotationAllowed: true,
      grainMarked: false,
      spacingM: 0.004,
    ),
  }) =>
      CutJobInput(
        mode: CutMode.cutPolygon,
        stocks: stocks ??
            <StockSpec>[
              const StockSpec(
                id: 'sheet-1',
                label: 'Sheet',
                kind: StockKind.sheet,
                widthM: 0.5,
                heightM: 0.5,
                quantity: 1,
              ),
            ],
        pieces: pieces,
        constraints: constraints,
        name: 'test',
      );

  PieceSpec _rectPiece(String id, double w, double h,
          {int quantity = 1, bool grain = false}) =>
      PieceSpec(
        id: id,
        label: id,
        lengthM: 0,
        widthM: w,
        heightM: h,
        quantity: quantity,
        allowRotation: true,
        grainSensitive: grain,
        polygon: <double>[
          0, 0,
          w, 0,
          w, h,
          0, h,
        ],
      );

  group('input validation', () {
    test('refuses a piece with no polygon in cutPolygon mode', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        const PieceSpec(
            id: 'p', label: 'p', lengthM: 0.1, widthM: 0.1, heightM: 0.1),
      ]);
      final List<PolygonIssue> issues = validatePolygonJob(job);
      expect(issues.map((PolygonIssue i) => i.code),
          contains('missing-polygon'),
          reason: 'polygon mode never falls back to a bounding box');
    });

    test('refuses zero-size stock', () {
      final CutJobInput job = _job(
        pieces: <PieceSpec>[_rectPiece('a', 0.1, 0.1)],
        stocks: <StockSpec>[
          const StockSpec(
              id: 's', label: 's', kind: StockKind.sheet, widthM: 0, heightM: 0),
        ],
      );
      expect(validatePolygonJob(job), isNotEmpty);
    });

    test('refuses an open (odd-length) outline', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        const PieceSpec(
          id: 'bad',
          label: 'bad',
          lengthM: 0,
          widthM: 0.1,
          heightM: 0.1,
          polygon: <double>[0, 0, 1, 1, 1],
        ),
      ]);
      expect(validatePolygonJob(job), isNotEmpty);
    });
  });

  group('solvePolygon', () {
    test('places a simple rectangle inside the usable area', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('a', 0.1, 0.1),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      expect(plan!.placements, hasLength(1));
      final PiecePlacement p = plan.placements.single;
      expect(p.outlineM, isNotNull);
      expect(p.outlineM!.length, greaterThanOrEqualTo(8));
      // Inside the stock (trim respected).
      expect(p.xM, greaterThanOrEqualTo(0.01 - 1e-9));
      expect(p.yM, greaterThanOrEqualTo(0.01 - 1e-9));
      expect(p.xM + p.wM, lessThanOrEqualTo(0.5 - 0.01 + 1e-9));
      expect(p.yM + p.hM, lessThanOrEqualTo(0.5 - 0.01 + 1e-9));
      expect(plan.complete, isTrue);
      expect(plan.unplaced, isEmpty);
      expect(plan.strategy, kPolygonStrategy);
      expect(plan.solverVersion, 1);
    });

    test('multiple placed outlines subtract translated holes from material', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        const PieceSpec(
          id: 'ring', label: 'ring', widthM: 0.1, heightM: 0.1,
          quantity: 2,
          polygon: <double>[0, 0, 0.1, 0, 0.1, 0.1, 0, 0.1],
          holes: <List<double>>[
            <double>[0.02, 0.02, 0.04, 0.02, 0.04, 0.04, 0.02, 0.04],
          ],
        ),
      ]);
      final CutPlanResult plan = solvePolygon(job)!;
      expect(plan.placements, hasLength(2));
      expect(plan.metrics.partsM, closeTo(2 * (0.01 - 0.0004), 1e-10));
      for (final PiecePlacement placement in plan.placements) {
        final List<double> hole = placement.holesM!.single;
        expect(PolygonOps.pointInPolygon(hole[0], hole[1], placement.outlineM!),
            isTrue);
      }
      final ValidationReport report = validatePlan(job, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
      final Map<String, Object?> altered = plan.toJson();
      final Map<String, Object?> metrics =
          Map<String, Object?>.from(altered['metrics']! as Map<String, Object?>)
            ..['partsM'] = 0.01;
      altered['metrics'] = metrics;
      final ValidationReport tampered =
          validatePlan(job, CutPlanResult.fromJson(altered));
      expect(tampered.ok, isFalse);
      expect(tampered.errors.join('; '), contains('metrics.partsM'));
    });

    test('net area does not depend on hole or outline winding', () {
      const PieceSpec ccw = PieceSpec(
        id: 'w1', label: 'w1',
        polygon: <double>[0, 0, 0.1, 0, 0.1, 0.1, 0, 0.1],
        holes: <List<double>>[
          <double>[0.02, 0.02, 0.02, 0.04, 0.04, 0.04, 0.04, 0.02],
        ],
      );
      const PieceSpec cw = PieceSpec(
        id: 'w2', label: 'w2',
        polygon: <double>[0, 0, 0, 0.1, 0.1, 0.1, 0.1, 0],
        holes: <List<double>>[
          <double>[0.02, 0.02, 0.04, 0.02, 0.04, 0.04, 0.02, 0.04],
        ],
      );
      expect(ccw.netAreaM2, closeTo(0.0096, 1e-12));
      expect(cw.netAreaM2, closeTo(0.0096, 1e-12));
    });

    test('two pieces never overlap and honour the spacing gap', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('a', 0.2, 0.2),
        _rectPiece('b', 0.2, 0.2),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      expect(plan!.placements, hasLength(2));
      final PiecePlacement p0 = plan.placements[0];
      final PiecePlacement p1 = plan.placements[1];
      final bool hit = PolygonOps.collides(
          p0.outlineM!, p1.outlineM!, 0.004 - 1e-9);
      expect(hit, isFalse,
          reason: 'spacingM is a hard clearance, not a suggestion');
    });

    test('grain-marked pieces are not rotated (quarter-turn refusal)',
        () {
      final CutJobInput job = _job(
        pieces: <PieceSpec>[
          _rectPiece('long', 0.4, 0.05, grain: true),
          _rectPiece('block', 0.3, 0.3),
        ],
        constraints: const CutConstraints(
          kerfM: 0.002,
          trimM: 0.01,
          minOffcutM: 0.01,
          guillotine: false,
          rotationAllowed: true,
          grainMarked: true,
          spacingM: 0.004,
        ),
      );
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      for (final PiecePlacement p in plan!.placements) {
        if (p.pieceId == 'long' || p.pieceId.startsWith('long:')) {
          expect(p.rotationRad, 0,
              reason: 'grain keeps the piece at its authored angle');
        }
      }
    });

    test('an impossible piece is reported unplaced, never faked', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('huge', 2.0, 2.0),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      expect(plan!.placements, isEmpty);
      expect(plan.unplaced, hasLength(1));
      expect(plan.unplaced.single.pieceId, contains('huge'));
      expect(plan.complete, isFalse);
    });

    test('conservation error stays inside the published tolerance', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('a', 0.15, 0.1, quantity: 3),
        _rectPiece('b', 0.08, 0.08, quantity: 2),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      expect(plan!.conservationError.abs(), lessThanOrEqualTo(kConservationTol));
    });

    test('identical inputs produce byte-identical plans (determinism)',
        () {
      CutJobInput _fresh() => _job(pieces: <PieceSpec>[
            _rectPiece('a', 0.12, 0.09, quantity: 4),
            _rectPiece('b', 0.07, 0.05, quantity: 6),
          ]);
      final CutPlanResult? one = solvePolygon(_fresh());
      final CutPlanResult? two = solvePolygon(_fresh());
      expect(one, isNotNull);
      expect(two, isNotNull);
      expect(
        _canonical(one!),
        _canonical(two!),
        reason: 'same inputs ⇒ same layout, run after run',
      );
    });

    test('holes ride the placement when the piece carries them', () {
      // Piece with a hole: polygon with a rectangular hole list.
      final PieceSpec holed = PieceSpec(
        id: 'plate',
        label: 'plate',
        lengthM: 0,
        widthM: 0.2,
        heightM: 0.2,
        quantity: 1,
        allowRotation: true,
        polygon: <double>[0, 0, 0.2, 0, 0.2, 0.2, 0, 0.2],
        holes: <List<double>>[
          <double>[0.05, 0.05, 0.15, 0.05, 0.15, 0.15, 0.05, 0.15],
        ],
      );
      final CutJobInput job = _job(pieces: <PieceSpec>[holed]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      expect(plan!.placements, hasLength(1));
      expect(plan.placements.single.holesM, isNotNull);
      expect(plan.placements.single.holesM!.single, hasLength(8));
    });
  });

  group('independent validation', () {
    test('validatePlan accepts a solver-produced layout', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('a', 0.1, 0.1, quantity: 2),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      final ValidationReport rep = validatePlan(job, plan!);
      expect(rep.ok, isTrue, reason: rep.errors.join('; '));
    });

    test('validatePlan rejects a hand-mangled overlap', () {
      final CutJobInput job = _job(pieces: <PieceSpec>[
        _rectPiece('a', 0.2, 0.2),
        _rectPiece('b', 0.2, 0.2),
      ]);
      final CutPlanResult? plan = solvePolygon(job);
      expect(plan, isNotNull);
      // Move piece B on top of piece A — the validator must catch it.
      final List<PiecePlacement> moved = <PiecePlacement>[
        for (final PiecePlacement p in plan!.placements)
          p,
      ];
      moved[1] = PiecePlacement(
        stockSpecId: moved[1].stockSpecId,
        stockOrdinal: moved[1].stockOrdinal,
        pieceId: moved[1].pieceId,
        label: moved[1].label,
        xM: moved[0].xM,
        yM: moved[0].yM,
        wM: moved[1].wM,
        hM: moved[1].hM,
        rotated: moved[1].rotated,
        sequenceIndex: moved[1].sequenceIndex,
        requestIndex: moved[1].requestIndex,
        outlineM: _translate(moved[1].outlineM!,
            moved[0].xM - moved[1].xM, moved[0].yM - moved[1].yM),
        holesM: moved[1].holesM,
        rotationRad: moved[1].rotationRad,
      );
      final CutPlanResult cheated = CutPlanResult(
        mode: plan.mode,
        strategy: plan.strategy,
        solverVersion: plan.solverVersion,
        placements: moved,
        offcuts: plan.offcuts,
        cutSteps: plan.cutSteps,
        unplaced: plan.unplaced,
        metrics: plan.metrics,
        complete: plan.complete,
        limitations: plan.limitations,
        conservationError: plan.conservationError,
      );
      final ValidationReport rep = validatePlan(job, cheated);
      expect(rep.ok, isFalse,
          reason: 'an overlap must never pass the independent check');
    });
  });
}

List<double> _translate(List<double> pts, double dx, double dy) {
  final List<double> out = <double>[];
  for (int i = 0; i < pts.length; i += 2) {
    out.add(pts[i] + dx);
    out.add(pts[i + 1] + dy);
  }
  return out;
}

String _canonical(CutPlanResult plan) {
  final List<String> rows = <String>[
    for (final PiecePlacement p in plan.placements)
      '${p.stockSpecId}#${p.stockOrdinal} ${p.pieceId} '
          '${p.xM.toStringAsFixed(9)} ${p.yM.toStringAsFixed(9)} '
          '${p.wM.toStringAsFixed(9)} ${p.hM.toStringAsFixed(9)} '
          '${p.rotationRad.toStringAsFixed(9)} '
          '${(p.outlineM ?? const <double>[])
              .map((double v) => v.toStringAsFixed(9))
              .join(',')}',
  ]..sort();
  return rows.join('|');
}
