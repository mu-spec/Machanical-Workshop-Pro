/// Stock service invariants: atomic operation ids (no double
/// deduction), explicit-only mutations, offcuts only from accepted
/// geometry. Not executed in the authoring workspace (analyze/test are
/// owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/cutting/application/plan_service.dart';
import 'package:mwp_workshop/features/cutting/application/stock_service.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';

void main() {
  late AppDatabase db;
  late StockService stock;
  late PlanService plans;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    stock = StockService(db);
    plans = PlanService(db, stock);
  });

  tearDown(() => db.close());

  Future<void> addBar() async {
    final StockOpResult r = await stock.upsertStock(
      opId: 'recv-1',
      id: 'bar-1',
      name: 'Bar 6 m',
      kind: 'bar',
      lengthM: 6,
      quantity: 4,
    );
    expect(r.ok, isTrue, reason: r.message);
  }

  group('operation-id idempotency', () {
    test('the same op id never applies twice', () async {
      await addBar();
      final StockOpResult again = await stock.upsertStock(
        opId: 'recv-1',
        id: 'bar-1',
        name: 'Bar 6 m',
        kind: 'bar',
        lengthM: 6,
        quantity: 4,
      );
      expect(again.status, StockOpStatus.alreadyApplied);

      final StockItemRow row = (await stock.watchStock().first).single;
      expect(row.quantity, 4, reason: 'no double receive');
    });

    test('reserve is idempotent and cannot over-reserve', () async {
      await addBar();
      final StockOpResult r1 = await stock.reserve(
          opId: 'res-1', stockItemId: 'bar-1', qty: 3);
      expect(r1.ok, isTrue);
      final StockOpResult r1again = await stock.reserve(
          opId: 'res-1', stockItemId: 'bar-1', qty: 3);
      expect(r1again.status, StockOpStatus.alreadyApplied);

      final StockOpResult r2 = await stock.reserve(
          opId: 'res-2', stockItemId: 'bar-1', qty: 2);
      expect(r2.status, StockOpStatus.insufficient);

      final StockItemRow row = (await stock.watchStock().first).single;
      expect(row.reserved, 3);
      expect(row.quantity, 4, reason: 'reserve never changes on-hand');
    });

    test('consume drops on-hand and releases the matching reservation',
        () async {
      await addBar();
      await stock.reserve(opId: 'res-1', stockItemId: 'bar-1', qty: 2);
      final StockOpResult c = await stock.consume(
        opId: 'con-1',
        stockItemId: 'bar-1',
        qty: 2,
        cutJobId: null,
      );
      expect(c.ok, isTrue, reason: c.message);
      final StockItemRow row = (await stock.watchStock().first).single;
      expect(row.quantity, 2);
      expect(row.reserved, 0);
    });

    test('consume without capacity is refused, nothing changes', () async {
      await addBar();
      final StockOpResult c = await stock.consume(
          opId: 'con-1', stockItemId: 'bar-1', qty: 99);
      expect(c.status, StockOpStatus.insufficient);
      final StockItemRow row = (await stock.watchStock().first).first;
      expect(row.quantity, 4);
    });

    test('reverse is compensating and idempotent', () async {
      await addBar();
      await stock.consume(opId: 'con-1', stockItemId: 'bar-1', qty: 1);
      expect((await stock.watchStock().first).single.quantity, 3);

      final StockOpResult rev =
          await stock.reverse(opId: 'con-1', newOpId: 'rev-1');
      expect(rev.ok, isTrue, reason: rev.message);
      expect((await stock.watchStock().first).single.quantity, 4);

      final StockOpResult revAgain =
          await stock.reverse(opId: 'con-1', newOpId: 'rev-2');
      expect(revAgain.status, StockOpStatus.invalid);
      expect((await stock.watchStock().first).single.quantity, 4,
          reason: 'double reverse must not re-add');
    });
  });

  group('plan acceptance', () {
    CutJobInput _input() => CutJobInput(
          name: 'Job',
          mode: CutMode.cut1d,
          constraints: const CutConstraints(
            trimM: 0,
            kerfM: 0.005,
            minOffcutM: 0.1,
            rotationAllowed: false,
            guillotine: true,
            grainMarked: false,
          ),
          stocks: <StockSpec>[
            const StockSpec(
              id: 'bar-1',
              label: 'Bar',
              kind: StockKind.bar,
              lengthM: 6,
              quantity: 4,
            ),
          ],
          pieces: <PieceSpec>[
            const PieceSpec(
                id: 'p1', label: 'Riser', lengthM: 1.5, quantity: 2),
          ],
          units: 'mm',
        );

    CutPlanResult _plan() => CutPlanResult(
          mode: CutMode.cut1d,
          strategy: 'ffd',
          solverVersion: kCutSolverVersion,
          placements: const <PiecePlacement>[
            PiecePlacement(
              pieceId: 'p1',
              label: 'Riser',
              stockSpecId: 'bar-1',
              stockOrdinal: 0,
              xM: 0,
              yM: 0,
              wM: 1.5,
              hM: 0,
              sequenceIndex: 1,
              requestIndex: 0,
            ),
            PiecePlacement(
              pieceId: 'p1',
              label: 'Riser',
              stockSpecId: 'bar-1',
              stockOrdinal: 0,
              xM: 1.505,
              yM: 0,
              wM: 1.5,
              hM: 0,
              sequenceIndex: 2,
              requestIndex: 0,
            ),
          ],
          offcuts: const <OffcutRecord>[
            OffcutRecord(
              stockSpecId: 'bar-1',
              stockOrdinal: 0,
              xM: 3.01,
              yM: 0,
              wM: 2.99,
              hM: 0,
            ),
          ],
          cutSteps: const <CutStep>[
            CutStep(orientation: 'cross', positionM: 0, xM: 0, yM: 0,
                lengthM: 0, stockSpecId: 'bar-1', stockOrdinal: 0),
            CutStep(orientation: 'cross', positionM: 1.5025, xM: 1.5025,
                yM: 0, lengthM: 0, stockSpecId: 'bar-1', stockOrdinal: 0),
            CutStep(orientation: 'cross', positionM: 3.0075, xM: 3.0075,
                yM: 0, lengthM: 0, stockSpecId: 'bar-1', stockOrdinal: 0),
          ],
          unplaced: const <UnplacedPiece>[],
          metrics: const PlanMetrics(
            usedStockCount: 1,
            usedStockM: 6,
            partsM: 3,
            kerfLossM: 0.01,
            trimLossM: 0,
            nonReusableWasteM: 0,
            reusableOffcutM: 2.99,
            untouchedStockM: 18,
            untouchedStockCount: 3,
            unplacedCount: 0,
            utilization: 0.5,
            wasteFraction: 0.01 / 6,
            offcutCount: 1,
          ),
          complete: true,
          limitations: const <String>['fixture'],
          conservationError: 0,
        );

    test('saving never touches stock; accepting consumes it once', () async {
      await addBar();
      final CutJobInput input = _input();
      final CutPlanResult plan = _plan();

      final String planId = await plans.savePlan(
        input: input,
        plan: plan,
        strategy: 'ffd',
      );

      // Optimization + persistence changed nothing about stock.
      StockItemRow row = (await stock.watchStock().first).single;
      expect(row.quantity, 4);
      expect(row.reserved, 0);

      final StockOpResult accepted =
          await plans.acceptPlan(planId: planId, input: input, plan: plan);
      expect(accepted.ok, isTrue, reason: accepted.message);

      row = (await stock.watchStock().first)
          .where((StockItemRow i) => !i.isOffcut).single;
      expect(row.quantity, 3, reason: 'one bar instance consumed');
      expect(row.isOffcut, isFalse);

      // Offcut rows exist ONLY because the plan was accepted against
      // consumed geometry — one offcut from the plan.
      final List<StockItemRow> items = await stock.watchStock().first;
      final List<StockItemRow> offcuts =
          items.where((StockItemRow i) => i.isOffcut).toList();
      expect(offcuts, hasLength(1));
      expect(offcuts.single.lengthM, closeTo(2.99, 1e-9));
      expect(offcuts.single.sourceCutJobId, isNotNull);

      // Accepting again (same plan) reports alreadyApplied — no second
      // deduction ever runs.
      final StockOpResult again =
          await plans.acceptPlan(planId: planId, input: input, plan: plan);
      expect(again.status, StockOpStatus.alreadyApplied);
      expect((await stock.watchStock().first)
          .where((StockItemRow i) => !i.isOffcut)
          .single
          .quantity, 3);

      // Reversing the acceptance restores stock and removes exactly the
      // offcuts this plan created.
      final StockOpResult reversed =
          await plans.reverseAccept(planId: planId, input: input, plan: plan);
      expect(reversed.ok, isTrue, reason: reversed.message);
      final List<StockItemRow> after = await stock.watchStock().first;
      expect(
        after.where((StockItemRow i) => !i.isOffcut).single.quantity,
        4,
      );
      expect(after.where((StockItemRow i) => i.isOffcut), isEmpty);
    });

    test('an incomplete plan can never be accepted', () async {
      await addBar();
      final CutJobInput input = _input();
      final CutPlanResult plan = CutPlanResult(
        mode: CutMode.cut1d,
        strategy: 'ffd',
        solverVersion: kCutSolverVersion,
        placements: const <PiecePlacement>[],
        offcuts: const <OffcutRecord>[],
        cutSteps: const <CutStep>[],
        unplaced: const <UnplacedPiece>[
          UnplacedPiece(
            pieceId: 'p1',
            label: 'Riser',
            missingQty: 2,
            reason: 'Longer than every available compatible stock.',
          ),
        ],
        metrics: const PlanMetrics(
          usedStockCount: 0,
          usedStockM: 0,
          partsM: 0,
          kerfLossM: 0,
          trimLossM: 0,
          nonReusableWasteM: 0,
          reusableOffcutM: 0,
          untouchedStockM: 24,
          untouchedStockCount: 4,
          unplacedCount: 2,
          utilization: 0,
          wasteFraction: 0,
          offcutCount: 0,
        ),
        complete: false,
        limitations: const <String>['fixture'],
        conservationError: 0,
      );
      final String planId = await plans.savePlan(
          input: input, plan: plan, strategy: 'ffd');
      final StockOpResult r =
          await plans.acceptPlan(planId: planId, input: input, plan: plan);
      expect(r.ok, isFalse);
      expect(r.message, contains('incomplete'));
      expect((await stock.watchStock().first).single.quantity, 4);
    });
  });
}
