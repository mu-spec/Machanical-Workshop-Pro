/// The cut session: holds the current job input, the running handle
/// (progress + cancel), the last validated outcome, and the stale guard
/// — a setup edit after a result marks it stale so no stale layout is
/// ever saved or exported as current.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/cut_types.dart';
import 'cut_runner.dart';

class CutSessionState {
  const CutSessionState({
    this.input,
    this.strategy,
    this.progress,
    this.outcome,
    this.running = false,
    this.stale = false,
    this.jobId,
    this.savedPlanId,
    this.projectId,
  });

  final CutJobInput? input;
  final String? strategy;
  final CutRunProgress? progress;
  final CutRunOutcome? outcome;
  final bool running;

  /// True when the setup changed after [outcome] was produced — the
  /// result is historical; screens label it and block save/export-as-
  /// current until re-run.
  final bool stale;
  final String? jobId;
  final String? savedPlanId;

  /// Optional project link captured from the setup route's `?project=`
  /// query — stamped onto the job at save time (Phase 06 handoff).
  final String? projectId;

  CutSessionState copyWith({
    CutJobInput? input,
    String? strategy,
    CutRunProgress? progress,
    CutRunOutcome? outcome,
    bool? running,
    bool? stale,
    String? jobId,
    String? savedPlanId,
    String? projectId,
    bool clearOutcome = false,
    bool clearProgress = false,
  }) =>
      CutSessionState(
        input: input ?? this.input,
        strategy: strategy ?? this.strategy,
        progress: clearProgress ? null : (progress ?? this.progress),
        outcome: clearOutcome ? null : (outcome ?? this.outcome),
        running: running ?? this.running,
        stale: stale ?? this.stale,
        jobId: jobId ?? this.jobId,
        savedPlanId: savedPlanId ?? this.savedPlanId,
        projectId: projectId ?? this.projectId,
      );
}

class CutSessionController extends Notifier<CutSessionState> {
  int _runSeq = 0;

  @override
  CutSessionState build() => const CutSessionState();

  /// Start an optimize run for [strategy]. Progress updates land only
  /// while the run is still the newest one; a superseded run's outcome
  /// is dropped (stale guard).
  Future<void> optimize(String strategy) async {
    final int runId = ++_runSeq;
    state = CutSessionState(
      input: state.input,
      strategy: strategy,
      running: true,
      jobId: state.jobId,
      stale: false,
    );
    final CutRunHandle handle = startCutRun(state.input!, strategy);
    handle.progress.listen((CutRunProgress p) {
      if (runId == _runSeq) state = state.copyWith(progress: p);
    });
    final CutRunOutcome outcome = await handle.done;
    if (runId != _runSeq) return; // superseded — drop it
    state = state.copyWith(
      running: false,
      outcome: outcome,
      clearProgress: true,
    );
  }

  /// Cancel the running solve; the outcome arrives as cancelled.
  void cancel() {
    _runSeq++; // invalidate first so the cancelled outcome is dropped
    state = state.copyWith(running: false, clearProgress: true);
  }

  /// Attach a freshly built input (from Optimize or a reopen).
  void attachInput(CutJobInput input, {String? jobId, bool keepOutcome = false}) {
    state = CutSessionState(
      input: input,
      jobId: jobId ?? state.jobId,
      running: false,
      stale: false,
      outcome: keepOutcome ? state.outcome : null,
      savedPlanId: keepOutcome ? state.savedPlanId : null,
      strategy: keepOutcome ? state.strategy : null,
    );
  }

  /// Reopen a saved plan: original input + original result, verbatim.
  void attachSaved({
    required CutJobInput input,
    required CutPlanResult outcome,
    required String strategy,
    required String jobId,
    required String planId,
  }) {
    state = CutSessionState(
      input: input,
      strategy: strategy,
      outcome: CutRunOutcome.revalidated(input, outcome),
      jobId: jobId,
      savedPlanId: planId,
      stale: false,
      running: false,
    );
  }

  /// Setup edited after a result — mark it stale (never silently
  /// current).
  void markStale() {
    if (state.outcome != null && !state.stale) {
      state = state.copyWith(stale: true);
    }
  }

  /// Install an externally produced outcome (comparison "Choose plan").
  /// Builds a fresh state so the previous saved-plan id is dropped —
  /// copyWith cannot express "clear this field".
  void adopt(CutRunOutcome outcome, String strategy) {
    state = CutSessionState(
      input: state.input,
      strategy: strategy,
      outcome: outcome,
      jobId: state.jobId,
      running: false,
      stale: false,
    );
  }

  void setProject(String? projectId) {
    state = CutSessionState(
      input: state.input,
      strategy: state.strategy,
      outcome: state.outcome,
      running: state.running,
      stale: state.stale,
      jobId: state.jobId,
      savedPlanId: state.savedPlanId,
      projectId: projectId,
    );
  }

  void markSaved(String planId) =>
      state = state.copyWith(savedPlanId: planId);

  void clearSavedPlan() => state = state.copyWith(savedPlanId: null);
}

final NotifierProvider<CutSessionController, CutSessionState>
    cutSessionProvider =
    NotifierProvider<CutSessionController, CutSessionState>(
        CutSessionController.new);

/// Run [strategy] on [input] without touching the session — used by
/// the comparison screen for candidates A and B.
Future<CutRunOutcome> runAlone(CutJobInput input, String strategy) {
  final CutRunHandle handle = startCutRun(input, strategy);
  return handle.done;
}
