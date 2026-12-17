/// Bounded off-main-thread cut runs (PRD acceptance: solver off the UI
/// thread with progress, cancellation and stale-result guards).
///
/// The runner spawns one isolate per run. The isolate listens for
/// `cancel` messages on its own port (flipping a local flag the
/// solver's `shouldStop` polls), streams progress back, and exits with
/// either a validated plan or a refusal. The caller tags every run with
/// a monotonically increasing id and applies a result only when the id
/// is still current — a slow run can never overwrite a newer one.
///
/// Watchdog: a run that exceeds [kRunTimeout] is killed and reported as
/// a refusal; the solver's own work caps (expanded pieces, opened
/// stocks, stop-checks) bound the work itself.
library;

import 'dart:async';
import 'dart:isolate';

import '../domain/cut_types.dart';
import '../domain/plan_validator.dart';
import '../domain/solver1d.dart';
import '../domain/solver2d.dart';
import '../domain/solver_polygon.dart';

const Duration kRunTimeout = Duration(seconds: 60);

enum CutRunStage { preparing, solving, validating, done }

class CutRunProgress {
  const CutRunProgress({required this.stage, this.done = 0, this.total = 0});
  final CutRunStage stage;
  final int done;
  final int total;
}

class CutRunOutcome {
  const CutRunOutcome._({this.plan, this.report, this.refusal, this.cancelled = false});

  /// Reopen path: re-validate a stored plan against its original input
  /// on the spot — a plan that no longer passes is refused, never shown.
  factory CutRunOutcome.revalidated(CutJobInput input, CutPlanResult plan) {
    final ValidationReport report = validatePlan(input, plan);
    if (!report.ok) {
      return CutRunOutcome._(
          refusal: 'Saved plan failed the feasibility check: '
              '${report.errors.first}');
    }
    return CutRunOutcome._(plan: plan, report: report);
  }

  final CutPlanResult? plan;
  final ValidationReport? report;
  final String? refusal;
  final bool cancelled;

  bool get ok => plan != null && report != null && report!.ok;
}

class CutRunHandle {
  CutRunHandle._(this.runId, this._progress, this._done, this._cancel);

  final int runId;
  final Stream<CutRunProgress> _progress;
  final Future<CutRunOutcome> _done;
  final void Function() _cancel;

  Stream<CutRunProgress> get progress => _progress;
  Future<CutRunOutcome> get done => _done;

  /// Signals the isolate to stop at its next check point. The outcome
  /// arrives as `cancelled`.
  void cancel() => _cancel();
}

int _runSeq = 0;

/// Starts [strategy] on [input] in a fresh isolate. Progress is
/// coalesced (the solver reports every 256 units) — the stream is
/// single-subscription and buffered until the first listener attaches.
CutRunHandle startCutRun(CutJobInput input, String strategy) {
  final int runId = ++_runSeq;
  final StreamController<CutRunProgress> progress =
      StreamController<CutRunProgress>();
  final ReceivePort toParent = ReceivePort();
  final Completer<CutRunOutcome> completer = Completer<CutRunOutcome>();

  bool cancelled = false;
  bool finished = false;

  Isolate? isolate;
  Timer? watchdog;

  void finish(CutRunOutcome outcome) {
    if (finished) return;
    finished = true;
    watchdog?.cancel();
    toParent.close();
    if (!completer.isCompleted) completer.complete(outcome);
    if (!progress.isClosed) {
      progress.add(const CutRunProgress(stage: CutRunStage.done));
      progress.close();
    }
    isolate?.kill(priority: Isolate.beforeNextEvent);
  }

  watchdog = Timer(kRunTimeout, () {
    finish(const CutRunOutcome._(
        refusal: 'The solver exceeded its time bound. Narrow the job '
            'or raise the piece/stock counts limit.'));
  });

  toParent.listen((Object? msg) {
    if (msg is Map) {
      switch (msg['type']) {
        case 'progress':
          if (!progress.isClosed) {
            progress.add(CutRunProgress(
              stage: CutRunStage.values[(msg['stage'] as int?) ?? 1],
              done: (msg['done'] as int?) ?? 0,
              total: (msg['total'] as int?) ?? 0,
            ));
          }
        case 'result':
          final CutPlanResult? plan = msg['plan'] as CutPlanResult?;
          final String? refusal = msg['refusal'] as String?;
          if (plan == null) {
            finish(CutRunOutcome._(refusal: refusal ?? 'No feasible layout.'));
            return;
          }
          // Validation runs in the isolate (it is pure computation) and
          // the report travels back with the plan.
          final ValidationReport? report = msg['report'] as ValidationReport?;
          if (report == null || !report.ok) {
            finish(CutRunOutcome._(
                refusal: 'The layout failed the independent feasibility '
                    'check${report == null ? '' : ': ${report.errors.first}'}'));
            return;
          }
          finish(CutRunOutcome._(plan: plan, report: report));
      }
    }
  });

  Isolate.spawn(_runEntry, _RunTask(input, strategy, toParent.sendPort, runId))
      .then((Isolate iso) {
    isolate = iso;
    if (cancelled || finished) {
      // Cancel arrived before spawn completed.
      iso.kill(priority: Isolate.beforeNextEvent);
      if (cancelled && !finished) {
        finish(const CutRunOutcome._(cancelled: true));
      }
    }
  }).onError((Object e, StackTrace st) {
    finish(CutRunOutcome._(refusal: 'Could not start the solver: $e'));
  });

  return CutRunHandle._(runId, progress.stream, completer.future, () {
    cancelled = true;
    // The isolate polls its own flag; also stop it if it is wedged —
    // the watchdog handles that case.
    isolate?.kill(priority: Isolate.beforeNextEvent);
    if (!finished) {
      finish(const CutRunOutcome._(cancelled: true));
    }
  });
}

class _RunTask {
  const _RunTask(this.input, this.strategy, this.toParent, this.runId);
  final CutJobInput input;
  final String strategy;
  final SendPort toParent;
  final int runId;
}

@pragma('vm:entry-point')
void _runEntry(_RunTask task) {
  final ReceivePort cmd = ReceivePort();
  bool stop = false;
  cmd.listen((Object? msg) {
    if (msg == 'cancel') stop = true;
  });

  void sendProgress(CutRunStage stage, {int done = 0, int total = 0}) {
    task.toParent.send(<String, Object?>{
      'type': 'progress',
      'stage': stage.index,
      'done': done,
      'total': total,
    });
  }

  sendProgress(CutRunStage.solving);

  final CutJobInput input = task.input;
  final int total = input.pieces.fold<int>(
      0, (int a, PieceSpec p) => a + p.quantity);

  // Progress: the solvers poll `shouldStop` every 256 units; mirror a
  // similar cadence here so the bar moves without hammering the port.
  int ticks = 0;
  final bool Function() poll = () {
    if (stop) return true;
    if ((++ticks & 0x3F) == 0) {
      sendProgress(CutRunStage.solving, done: ticks.clamp(0, total), total: total);
    }
    return false;
  };

  final CutPlanResult? plan = switch (input.mode) {
    CutMode.cut1d => solve1d(input, strategy: task.strategy, shouldStop: poll),
    CutMode.cut2d => solve2d(input, strategy: task.strategy, shouldStop: poll),
    CutMode.cutPolygon =>
      solvePolygon(input, strategy: task.strategy, shouldStop: poll),
  };

  if (stop) {
    task.toParent
        .send(<String, Object?>{'type': 'result', 'refusal': 'cancelled'});
    cmd.close();
    return;
  }
  if (plan == null) {
    task.toParent.send(<String, Object?>{
      'type': 'result',
      'refusal': 'No feasible layout within the solver bounds '
          '(piece or stock caps, or an oversized job).',
    });
    cmd.close();
    return;
  }

  sendProgress(CutRunStage.validating);
  final ValidationReport report = validatePlan(input, plan);

  task.toParent.send(<String, Object?>{
    'type': 'result',
    'plan': plan,
    'report': report,
  });
  cmd.close();
}
