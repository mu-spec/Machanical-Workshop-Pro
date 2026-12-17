/// 2D solver + independent validator tests — hand-computed fixtures.
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/plan_validator.dart';
import 'package:mwp_workshop/features/cutting/domain/solver2d.dart';

CutJobInput _job({
  required List<StockSpec> stocks,
  required List<PieceSpec> pieces,
  double kerfM = 0,
  double trimM = 0,
  double minOffcutM = 100,
  bool rotationAllowed = true,
  bool grainMarked = false,
  bool guillotine = true,
}) =>
    CutJobInput(
      name: 'fixture',
      mode: CutMode.cut2d,
      constraints: CutConstraints(
        trimM: trimM,
        kerfM: kerfM,
        minOffcutM: minOffcutM,
        rotationAllowed: rotationAllowed,
        guillotine: guillotine,
        grainMarked: grainMarked,
      ),
      stocks: stocks,
      pieces: pieces,
      units: 'mm',
    );

StockSpec _sheet(String id, double w, double h, {int quantity = 1}) =>
    StockSpec(
      id: id,
      label: 'Sheet $id',
      kind: StockKind.sheet,
      widthM: w,
      heightM: h,
      quantity: quantity,
    );

PieceSpec _part(
  String id,
  double w,
  double h, {
  int quantity = 1,
  bool allowRotation = true,
  bool grainSensitive = false,
}) =>
    PieceSpec(
      id: id,
      label: 'P$id',
      widthM: w,
      heightM: h,
      quantity: quantity,
      allowRotation: allowRotation,
      grainSensitive: grainSensitive,
    );

void main() {
  group('guillotine-bssf — known layouts', () {
    test('two 490×490 parts with kerf 10 on a 1 m sheet: exact balance',
        () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0)],
        pieces: <PieceSpec>[_part('p1', 0.49, 0.49, quantity: 2)],
        kerfM: 0.01,
        minOffcutM: 0.1,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      expect(plan.complete, isTrue);
      expect(plan.placements, hasLength(2));
      // Block 1 at (0,0): 0.5×0.5 consumed (490 + kerf 10).
      final PiecePlacement a = plan.placements
          .firstWhere((PiecePlacement p) => p.xM == 0 && p.yM == 0);
      expect(a.wM, closeTo(0.49, 1e-9));
      // Second part sits at the block edge: x = 0.5.
      final PiecePlacement b = plan.placements
          .firstWhere((PiecePlacement p) => p.xM != 0 || p.yM != 0);
      expect(b.xM, closeTo(0.5, 1e-9));
      expect(b.yM, closeTo(0.0, 1e-9));
      // Remainders: two 0.5×0.5 free squares → two reusable offcuts.
      expect(plan.offcuts, hasLength(2));
      expect(plan.metrics.reusableOffcutM, closeTo(0.5, 1e-9));
      expect(plan.metrics.partsM, closeTo(2 * 0.49 * 0.49, 1e-9));
      expect(plan.metrics.kerfLossM, closeTo(0.02, 1e-9));
      expect(plan.metrics.nonReusableWasteM, closeTo(0.0, 1e-9));
      expect(plan.conservationError, lessThan(kConservationTol));
      // The independent validator accepts the solver's own output.
      final ValidationReport report = validatePlan(input, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
    });

    test('independent validator rejects a shortened guillotine cut', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1, 1)],
        pieces: <PieceSpec>[_part('p1', 0.49, 0.49, quantity: 2)],
        kerfM: 0.01,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      final Map<String, Object?> json = plan.toJson();
      final List<Object?> cuts = List<Object?>.from(json['cutSteps']! as List);
      final Map<String, Object?> first =
          Map<String, Object?>.from(cuts.first! as Map<String, Object?>);
      first['lengthM'] = (first['lengthM']! as num).toDouble() / 2;
      cuts[0] = first;
      json['cutSteps'] = cuts;
      final ValidationReport report =
          validatePlan(input, CutPlanResult.fromJson(json));
      expect(report.ok, isFalse);
      expect(report.errors.join('; '), contains('guillotine-feasible'));
    });

    test('a part bigger than every sheet is reported unplaced', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0)],
        pieces: <PieceSpec>[
          _part('p1', 0.4, 0.4),
          _part('p2', 1.2, 0.5),
        ],
        kerfM: 0.01,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      expect(plan.complete, isFalse);
      expect(plan.unplaced.single.pieceId, 'p2');
      expect(plan.unplaced.single.reason, contains('Larger'));
      expect(plan.conservationError, lessThan(kConservationTol));
      final ValidationReport report = validatePlan(input, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
    });

    test('quantities: placed + unplaced always equals requested', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0, quantity: 2)],
        pieces: <PieceSpec>[
          _part('p1', 0.3, 0.3, quantity: 30), // 9 per sheet → 18 max
          _part('p2', 0.9, 0.9, quantity: 1),
        ],
        kerfM: 0.01,
        minOffcutM: 0.05,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      final Map<String, int> placed = <String, int>{};
      for (final PiecePlacement p in plan.placements) {
        placed[p.pieceId] = (placed[p.pieceId] ?? 0) + 1;
      }
      for (final PieceSpec p in input.pieces) {
        final int miss = plan.unplaced
            .where((UnplacedPiece u) => u.pieceId == p.id)
            .fold<int>(0, (int a, UnplacedPiece u) => a + u.missingQty);
        expect((placed[p.id] ?? 0) + miss, p.quantity, reason: p.id);
      }
      expect(plan.conservationError, lessThan(kConservationTol));
      final ValidationReport report = validatePlan(input, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
    });

    test('untouched sheets stay out of every ratio', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0, quantity: 4)],
        pieces: <PieceSpec>[_part('p1', 0.5, 0.5, quantity: 1)],
        kerfM: 0.01,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      expect(plan.metrics.untouchedStockCount, 3);
      expect(plan.metrics.usedStockM, closeTo(1.0, 1e-9));
      expect(plan.metrics.utilization, closeTo(0.25 / 1.0, 1e-9));
      expect(plan.conservationError, lessThan(kConservationTol));
    });

    test('grain-marked stock never rotates a grain-sensitive part', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 0.5)],
        pieces: <PieceSpec>[
          _part('p1', 0.4, 0.9, grainSensitive: true), // fits only rotated
        ],
        kerfM: 0.01,
        grainMarked: true,
        rotationAllowed: true,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      expect(plan.complete, isFalse);
      expect(plan.unplaced, hasLength(1));
      expect(plan.unplaced.single.reason, contains('Grain'));
      // no placement may exist for the refused part
      expect(plan.placements.where((PiecePlacement p) => p.pieceId == 'p1'),
          isEmpty);
    });

    test('rotation restriction is enforced and stated', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 0.5)],
        pieces: <PieceSpec>[
          _part('p1', 0.4, 0.9, allowRotation: false),
        ],
        kerfM: 0.01,
        rotationAllowed: true,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      expect(plan.complete, isFalse);
      expect(plan.unplaced.single.reason, contains('rotation'));
      final ValidationReport report = validatePlan(input, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
    });

    test('validator rejects an overlapping layout (independence check)',
        () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0)],
        pieces: <PieceSpec>[_part('p1', 0.4, 0.4, quantity: 2)],
        kerfM: 0.01,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      // Corrupt: drag the second part on top of the first.
      final List<PiecePlacement> corrupted = <PiecePlacement>[
        for (final PiecePlacement p in plan.placements)
          p.xM == 0 && p.yM == 0
              ? p
              : PiecePlacement(
                  pieceId: p.pieceId,
                  label: p.label,
                  stockSpecId: p.stockSpecId,
                  stockOrdinal: p.stockOrdinal,
                  xM: 0.01,
                  yM: 0.01,
                  wM: p.wM,
                  hM: p.hM,
                  rotated: p.rotated,
                  sequenceIndex: p.sequenceIndex,
                  requestIndex: p.requestIndex,
                ),
      ];
      final CutPlanResult broken = CutPlanResult(
        mode: plan.mode,
        strategy: plan.strategy,
        solverVersion: plan.solverVersion,
        placements: corrupted,
        offcuts: plan.offcuts,
        cutSteps: plan.cutSteps,
        unplaced: plan.unplaced,
        metrics: plan.metrics,
        complete: plan.complete,
        limitations: plan.limitations,
        conservationError: plan.conservationError,
      );
      final ValidationReport report = validatePlan(input, broken);
      expect(report.ok, isFalse);
      expect(report.errors.join(' '), contains('overlap'));
    });

    test('validator rejects a part pushed into the trim band', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0)],
        pieces: <PieceSpec>[_part('p1', 0.4, 0.4)],
        kerfM: 0.01,
        trimM: 0.05,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-bssf')!;
      final List<PiecePlacement> corrupted = <PiecePlacement>[
        for (final PiecePlacement p in plan.placements)
          PiecePlacement(
            pieceId: p.pieceId,
            label: p.label,
            stockSpecId: p.stockSpecId,
            stockOrdinal: p.stockOrdinal,
            xM: 0.0, // inside the 0.05 trim band
            yM: p.yM,
            wM: p.wM,
            hM: p.hM,
            rotated: p.rotated,
            sequenceIndex: p.sequenceIndex,
            requestIndex: p.requestIndex,
          ),
      ];
      final CutPlanResult broken = CutPlanResult(
        mode: plan.mode,
        strategy: plan.strategy,
        solverVersion: plan.solverVersion,
        placements: corrupted,
        offcuts: plan.offcuts,
        cutSteps: plan.cutSteps,
        unplaced: plan.unplaced,
        metrics: plan.metrics,
        complete: plan.complete,
        limitations: plan.limitations,
        conservationError: plan.conservationError,
      );
      final ValidationReport report = validatePlan(input, broken);
      expect(report.ok, isFalse);
      expect(report.errors.join(' '), contains('trim'));
    });

    test('guillotine sequence: recorded cuts split panels feasibly', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0, quantity: 3)],
        pieces: <PieceSpec>[
          _part('p1', 0.3, 0.3, quantity: 12),
          _part('p2', 0.55, 0.2, quantity: 4),
        ],
        kerfM: 0.01,
        minOffcutM: 0.05,
      );
      final CutPlanResult plan = solve2d(input, strategy: 'guillotine-baf')!;
      expect(plan.cutSteps, isNotEmpty);
      final ValidationReport report = validatePlan(input, plan);
      expect(report.ok, isTrue, reason: report.errors.join('; '));
      // cut steps carry v/h orientation and a per-sheet reference
      for (final CutStep s in plan.cutSteps) {
        expect(s.orientation, anyOf('v', 'h'));
        expect(s.stockSpecId, 's1');
      }
    });

    test('baf and bssf both terminate with validated output', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 2.44, 1.22, quantity: 10)],
        pieces: <PieceSpec>[
          _part('p1', 0.6, 0.4, quantity: 7),
          _part('p2', 0.3, 0.25, quantity: 11),
        ],
        kerfM: 0.003,
        minOffcutM: 0.1,
      );
      for (final String strategy in <String>[
        'guillotine-bssf',
        'guillotine-baf',
      ]) {
        final CutPlanResult a = solve2d(input, strategy: strategy)!;
        final CutPlanResult b = solve2d(input, strategy: strategy)!;
        expect(a.conservationError, lessThan(kConservationTol),
            reason: strategy);
        expect(validatePlan(input, a).ok, isTrue, reason: strategy);
        expect(
          a.placements.map((PiecePlacement p) => p.toString()).toList(),
          b.placements.map((PiecePlacement p) => p.toString()).toList(),
          reason: strategy,
        );
      }
    });

    test('cancel is honored and reports no plan', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_sheet('s1', 1.0, 1.0, quantity: 50)],
        pieces: <PieceSpec>[_part('p1', 0.3, 0.3, quantity: 400)],
      );
      expect(
        solve2d(input, strategy: 'guillotine-bssf', shouldStop: () => true),
        isNull,
      );
    });
  });
}
