/// Off-thread polygon runs through the real Phase 05 runner: progress
/// streams, cancel produces the cancelled outcome, stale run ids are
/// the caller's guard, and validation travels back with the plan.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/cutting/domain/solver_polygon.dart' show kPolygonStrategy;
import 'package:mwp_workshop/features/cutting/application/cut_runner.dart';
import 'package:mwp_workshop/features/cutting/domain/cut_types.dart';

CutJobInput _job({int pieces = 4}) => CutJobInput(
      mode: CutMode.cutPolygon,
      stocks: const <StockSpec>[
        StockSpec(
          id: 's1',
          label: 'Sheet',
          kind: StockKind.sheet,
          widthM: 0.6,
          heightM: 0.6,
          quantity: 2,
        ),
      ],
      pieces: <PieceSpec>[
        PieceSpec(
          id: 'p',
          label: 'P',
          lengthM: 0,
          widthM: 0.1,
          heightM: 0.1,
          quantity: pieces,
          allowRotation: true,
          polygon: <double>[0, 0, 0.1, 0, 0.1, 0.1, 0, 0.1],
        ),
      ],
      constraints: const CutConstraints(
        kerfM: 0.002,
        trimM: 0.01,
        minOffcutM: 0.01,
        guillotine: false,
        rotationAllowed: true,
        grainMarked: false,
        spacingM: 0.004,
      ),
      name: 'runner-test',
    );

void main() {
  test('polygon strategy runs in the isolate and returns a validated plan',
      () async {
    final CutRunHandle handle = startCutRun(_job(), kPolygonStrategy);
    final List<CutRunProgress> progress = <CutRunProgress>[];
    handle.progress.listen(progress.add);
    final CutRunOutcome outcome = await handle.done;
    expect(outcome.ok, isTrue,
        reason: outcome.refusal ?? outcome.report?.errors.toString() ?? '');
    expect(outcome.plan!.mode, CutMode.cutPolygon);
    expect(outcome.plan!.placements, hasLength(4));
    expect(outcome.report!.ok, isTrue);
    expect(progress, isNotEmpty,
        reason: 'the UI must be able to show solver progress');
    expect(
      progress.map((CutRunProgress p) => p.stage),
      contains(CutRunStage.solving),
    );
  }, timeout: const Timeout(Duration(seconds: 45)));

  test('cancel produces the cancelled outcome, not a fake plan', () async {
    final CutRunHandle handle = startCutRun(_job(pieces: 40), kPolygonStrategy);
    handle.cancel();
    final CutRunOutcome outcome = await handle.done;
    expect(outcome.cancelled, isTrue);
    expect(outcome.plan, isNull);
    expect(outcome.ok, isFalse);
  }, timeout: const Timeout(Duration(seconds: 45)));

  test('the plan echoes the strategy label it was started with', () async {
    final CutRunHandle handle =
        startCutRun(_job(pieces: 2), 'polygon-bottom-left-first-fit');
    final CutRunOutcome outcome = await handle.done;
    expect(outcome.ok, isTrue, reason: outcome.refusal ?? '');
    expect(outcome.plan!.strategy, 'polygon-bottom-left-first-fit');
    expect(outcome.plan!.solverVersion, 1);
  }, timeout: const Timeout(Duration(seconds: 45)));
}
