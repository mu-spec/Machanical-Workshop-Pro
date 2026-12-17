/// 1D solver tests — hand-computed fixtures, independent of the
/// implementation. Not executed in the authoring workspace (analyze/
/// test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';
import 'package:mwp_workshop/features/cutting/domain/solver1d.dart';

CutJobInput _job({
  required List<StockSpec> stocks,
  required List<PieceSpec> pieces,
  double kerfM = 0,
  double trimM = 0,
  double minOffcutM = 100,
}) =>
    CutJobInput(
      name: 'fixture',
      mode: CutMode.cut1d,
      constraints: CutConstraints(
        trimM: trimM,
        kerfM: kerfM,
        minOffcutM: minOffcutM,
        rotationAllowed: false,
        guillotine: true,
        grainMarked: false,
      ),
      stocks: stocks,
      pieces: pieces,
      units: 'mm',
    );

StockSpec _bar(String id, double lengthM,
        {int quantity = 1, double? unitCost, String? currency}) =>
    StockSpec(
      id: id,
      label: 'Bar $id',
      kind: StockKind.bar,
      lengthM: lengthM,
      quantity: quantity,
      unitCost: unitCost,
      currency: currency ?? '',
    );

PieceSpec _piece(String id, double lengthM, {int quantity = 1}) =>
    PieceSpec(id: id, label: 'P$id', lengthM: lengthM, quantity: quantity);

void main() {
  group('ffd — known layouts', () {
    test('three 1990 pieces on one 6 m bar: exact conservation', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_bar('b1', 6.0)],
        pieces: <PieceSpec>[_piece('p1', 1.99, quantity: 3)],
        kerfM: 0.005,
        minOffcutM: 0.1,
      );
      final CutPlanResult plan = solve1d(input, strategy: 'ffd')!;

      expect(plan.complete, isTrue);
      expect(plan.placements, hasLength(3));
      expect(plan.unplaced, isEmpty);
      // 3 × 1.99 = 5.97 parts, kerf 3 × 0.005 = 0.015, remainder
      // 6 − 5.985 = 0.015 < 0.1 → sliver waste (not an offcut).
      expect(plan.metrics.usedStockM, closeTo(6.0, 1e-9));
      expect(plan.metrics.partsM, closeTo(5.97, 1e-9));
      expect(plan.metrics.kerfLossM, closeTo(0.015, 1e-9));
      expect(plan.metrics.trimLossM, closeTo(0.0, 1e-9));
      expect(plan.metrics.nonReusableWasteM, closeTo(0.015, 1e-9));
      expect(plan.metrics.reusableOffcutM, closeTo(0.0, 1e-9));
      expect(plan.metrics.utilization, closeTo(5.97 / 6.0, 1e-9));
      expect(plan.metrics.wasteFraction, closeTo(0.03 / 6.0, 1e-9));
      expect(plan.conservationError, lessThan(kConservationTol));
      // bar = parts + kerf + trim + waste + offcut
      expect(
        plan.metrics.partsM +
            plan.metrics.kerfLossM +
            plan.metrics.trimLossM +
            plan.metrics.nonReusableWasteM +
            plan.metrics.reusableOffcutM,
        closeTo(6.0, 1e-9),
      );
    });

    test('trim bands are counted and pieces stay inside the usable span',
        () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_bar('b1', 6.0)],
        pieces: <PieceSpec>[_piece('p1', 1.5, quantity: 2)],
        trimM: 0.05,
        minOffcutM: 0.1,
      );
      final CutPlanResult plan = solve1d(input, strategy: 'ffd')!;
      expect(plan.complete, isTrue);
      expect(plan.metrics.trimLossM, closeTo(0.1, 1e-9));
      for (final PiecePlacement p in plan.placements) {
        expect(p.xM, greaterThanOrEqualTo(0.05 - 1e-9));
        expect(p.xM + p.wM, lessThanOrEqualTo(6.0 - 0.05 + 1e-9));
      }
      // usable 5.9, parts 3.0 → remnant 2.9 ≥ 0.1 → reusable offcut.
      expect(plan.metrics.reusableOffcutM, closeTo(2.9, 1e-9));
      expect(plan.offcuts, hasLength(1));
      expect(plan.conservationError, lessThan(kConservationTol));
    });

    test('an oversized piece is reported unplaced, never silently dropped',
        () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_bar('b1', 6.0)],
        pieces: <PieceSpec>[
          _piece('p1', 1.0, quantity: 2),
          _piece('p2', 7.0),
        ],
        kerfM: 0.005,
      );
      final CutPlanResult plan = solve1d(input, strategy: 'ffd')!;
      expect(plan.complete, isFalse);
      expect(plan.unplaced, hasLength(1));
      expect(plan.unplaced.single.pieceId, 'p2');
      expect(plan.unplaced.single.missingQty, 1);
      expect(plan.placements, hasLength(2));
      // placed + missing == requested for every piece
      final Map<String, int> placed = <String, int>{};
      for (final PiecePlacement p in plan.placements) {
        placed[p.pieceId] = (placed[p.pieceId] ?? 0) + 1;
      }
      expect((placed['p1'] ?? 0) + 0, 2);
      expect(placed.containsKey('p2'), isFalse);
    });

    test('untouched stock is excluded from every ratio', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[
          _bar('b1', 6.0),
          _bar('b2', 6.0, quantity: 5),
        ],
        pieces: <PieceSpec>[_piece('p1', 1.0, quantity: 2)],
        kerfM: 0.005,
      );
      final CutPlanResult plan = solve1d(input, strategy: 'ffd')!;
      expect(plan.metrics.untouchedStockCount, 5);
      expect(plan.metrics.untouchedStockM, closeTo(30.0, 1e-9));
      expect(plan.metrics.usedStockM, closeTo(6.0, 1e-9));
      // utilization = parts / used (2.01? parts = 2.0) — untouched NOT in
      // the denominator.
      expect(plan.metrics.utilization, closeTo(2.0 / 6.0, 1e-9));
      expect(plan.conservationError, lessThan(kConservationTol));
    });

    test('cost only when every opened stock has a cost in one currency',
        () {
      final CutPlanResult priced = solve1d(
        _job(
          stocks: <StockSpec>[
            _bar('b1', 6.0, unitCost: 100, currency: 'PKR'),
          ],
          pieces: <PieceSpec>[_piece('p1', 1.0, quantity: 2)],
          kerfM: 0.005,
        ),
        strategy: 'ffd',
      )!;
      expect(priced.metrics.estimatedCost, closeTo(100, 1e-9));

      final CutPlanResult mixed = solve1d(
        _job(
          stocks: <StockSpec>[
            _bar('b1', 6.0, unitCost: 100, currency: 'PKR'),
            _bar('b2', 3.0, unitCost: 50, currency: 'USD'),
          ],
          pieces: <PieceSpec>[_piece('p1', 1.0, quantity: 8)],
          kerfM: 0.005,
        ),
        strategy: 'ffd',
      )!;
      // 8 pieces of 1.0 + kerf need more than one bar → two opened, two
      // currencies → no cost is quoted.
      expect(mixed.metrics.usedStockCount, greaterThan(1));
      expect(mixed.metrics.estimatedCost, isNull);
    });

    test('alternative strategies stay deterministic and feasible', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_bar('b1', 6.0, quantity: 3)],
        pieces: <PieceSpec>[
          _piece('p1', 1.7, quantity: 3),
          _piece('p2', 0.9, quantity: 4),
        ],
        kerfM: 0.005,
        minOffcutM: 0.1,
      );
      for (final String strategy in <String>['ffd', 'bfd', 'nf']) {
        final CutPlanResult a = solve1d(input, strategy: strategy)!;
        final CutPlanResult b = solve1d(input, strategy: strategy)!;
        expect(a.complete, isTrue, reason: strategy);
        expect(a.conservationError, lessThan(kConservationTol),
            reason: strategy);
        // same inputs → byte-identical placements (stable ids + order)
        expect(
          a.placements.map((PiecePlacement p) => p.toString()).toList(),
          b.placements.map((PiecePlacement p) => p.toString()).toList(),
          reason: strategy,
        );
      }
    });

    test('cancel is honored and reports no plan', () {
      final CutJobInput input = _job(
        stocks: <StockSpec>[_bar('b1', 6.0, quantity: 50)],
        pieces: <PieceSpec>[_piece('p1', 1.0, quantity: 200)],
      );
      expect(solve1d(input, strategy: 'ffd', shouldStop: () => true),
          isNull);
    });
  });
}
