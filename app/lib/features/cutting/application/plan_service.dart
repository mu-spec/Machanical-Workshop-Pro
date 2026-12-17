/// Persisted cut jobs and plans: save, list, reopen (the ORIGINAL
/// result is restored verbatim from the payload) and the explicit
/// stock-acceptance flow.
///
/// Acceptance is the only path from a plan to stock mutation. It runs
/// in one transaction with deterministic operation ids
/// (`accept:<planId>:<specId>:<ordinal>`), so a retry can never
/// double-deduct, and offcut rows are created from the plan's actual
/// geometry inside that same transaction — never before it.
library;

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../data/database/app_database.dart';
import '../../../data/database/tables.dart';
import '../domain/cut_types.dart';
import '../domain/plan_validator.dart';
import 'stock_service.dart';

class SavedPlan {
  const SavedPlan({required this.row, required this.input, required this.plan});

  final CutPlanRow row;
  final CutJobInput input;
  final CutPlanResult plan;
}

class PlanService {
  PlanService(this._db, this._stock);

  final AppDatabase _db;
  final StockService _stock;

  Stream<List<CutPlanRow>> watchPlans(String jobId) {
    final $CutPlansTable t = _db.cutPlans;
    return (_db.select(t)
          ..where((CutPlans p) => p.cutJobId.equals(jobId))
          ..orderBy([
            (CutPlans p) =>
                OrderingTerm(expression: p.revision, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<CutJobRow>> watchJobs() {
    final $CutJobsTable t = _db.cutJobs;
    return (_db.select(t)
          ..orderBy([
            (CutJobs j) =>
                OrderingTerm(expression: j.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// Jobs linked to [projectId] — what the project detail screen lists.
  Stream<List<CutJobRow>> watchJobsForProject(String projectId) {
    final $CutJobsTable t = _db.cutJobs;
    return (_db.select(t)
          ..where((CutJobs j) => j.projectId.equals(projectId))
          ..orderBy([
            (CutJobs j) =>
                OrderingTerm(expression: j.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<CutJobRow?> jobById(String id) =>
      (_db.select(_db.cutJobs)..where((CutJobs j) => j.id.equals(id)))
          .getSingleOrNull();

  Future<CutPlanRow?> planRowById(String id) =>
      (_db.select(_db.cutPlans)..where((CutPlans p) => p.id.equals(id)))
          .getSingleOrNull();

  /// Save [plan] against its job (created when [jobId] is null).
  /// Returns the plan id. The payload embeds the exact input, so a
  /// reopen restores the original setup AND the original result — not a
  /// recomputation.
  Future<String> savePlan({
    required CutJobInput input,
    required CutPlanResult plan,
    required String strategy,
    String? jobId,
    String? planName,
    String? projectId,
  }) async {
    final DateTime now = DateTime.now();
    String resolvedJobId = jobId ?? '';
    if (jobId == null) {
      resolvedJobId = 'job-${now.microsecondsSinceEpoch}';
      await _db.insertCutJob(CutJobsCompanion.insert(
        id: resolvedJobId,
        name: input.name.trim().isEmpty ? 'Untitled cut job' : input.name.trim(),
        mode: input.mode.name,
        units: Value(input.units),
        constraintsJson: Value(jsonEncode(input.constraints.toJson())),
        piecesJson: Value(jsonEncode(
            <Object?>[for (final PieceSpec p in input.pieces) p.toJson()])),
        stockSpecsJson: Value(jsonEncode(
            <Object?>[for (final StockSpec s in input.stocks) s.toJson()])),
        projectId: Value<String?>(projectId),
        createdAt: now,
        updatedAt: now,
      ));
    } else {
      await _db.updateCutJob(resolvedJobId, CutJobsCompanion(
        updatedAt: Value<DateTime>(now),
      ));
    }

    final CutPlanRow? prior =
        await (_db.select(_db.cutPlans)
              ..where((CutPlans p) => p.cutJobId.equals(resolvedJobId))
              ..orderBy([
                (CutPlans p) =>
                    OrderingTerm(expression: p.revision, mode: OrderingMode.desc),
              ])
              ..limit(1))
            .getSingleOrNull();
    final int revision = (prior?.revision ?? 0) + 1;
    final String planId = 'plan-${now.microsecondsSinceEpoch}';
    final String payload = jsonEncode(<String, Object?>{
      'plan': plan.toJson(),
      'input': input.toJson(),
    });
    await _db.insertCutPlan(CutPlansCompanion.insert(
      id: planId,
      cutJobId: resolvedJobId,
      revision: Value(revision),
      name: Value(planName ?? 'Revision $revision'),
      strategy: strategy,
      payloadJson: Value(payload),
      status: const Value('validated'),
      stockTouched: const Value(false),
      createdAt: now,
      updatedAt: now,
    ));
    return planId;
  }

  /// Reopen: returns the stored input + result exactly as saved.
  Future<SavedPlan?> reopen(String planId) async {
    final CutPlanRow? row = await planRowById(planId);
    if (row == null) return null;
    try {
      final Object? decoded = jsonDecode(row.payloadJson);
      if (decoded is! Map<String, Object?>) return null;
      final Object? planRaw = decoded['plan'];
      final Object? inputRaw = decoded['input'];
      if (planRaw is! Map<String, Object?> || inputRaw is! Map<String, Object?>) {
        return null;
      }
      final CutPlanResult plan = CutPlanResult.fromJson(planRaw);
      final CutJobInput input = CutJobInput.fromJson(inputRaw);
      return SavedPlan(row: row, input: input, plan: plan);
    } on Object {
      return null;
    }
  }

  /// Which stock spec instances (spec id + ordinal) does this plan
  /// actually consume? Derived from placements — never from metrics.
  Map<String, Set<int>> usedInstances(CutPlanResult plan) {
    final Map<String, Set<int>> used = <String, Set<int>>{};
    for (final PiecePlacement p in plan.placements) {
      used.putIfAbsent(p.stockSpecId, () => <int>{}).add(p.stockOrdinal);
    }
    return used;
  }

  /// The one and only path from a plan to stock deduction.
  ///
  /// One transaction: consume each opened stock instance with a
  /// deterministic operation id, create offcut rows from the plan's
  /// actual geometry, flip the plan to `accepted`. A plan whose stock
  /// was already touched by another acceptance is refused — the user
  /// reverses explicitly first (no silent double deduction, ever).
  Future<StockOpResult> acceptPlan({
    required String planId,
    required CutJobInput input,
    required CutPlanResult plan,
  }) async {
    if (plan.unplaced.isNotEmpty) {
      return const StockOpResult(StockOpStatus.invalid,
          message: 'An incomplete plan cannot be accepted — every piece '
              'must be placed or the plan marked incomplete.');
    }
    final ValidationReport validation = validatePlan(input, plan);
    if (!validation.ok) {
      return StockOpResult(StockOpStatus.invalid,
          message: 'Plan failed feasibility validation: ${validation.errors.first}');
    }
    // Another accepted plan for the same job?
    final CutPlanRow? row = await planRowById(planId);
    if (row == null) {
      return const StockOpResult(StockOpStatus.notFound, message: 'Plan not found.');
    }
    if (row.status == 'accepted') {
      // A retry of an already-accepted plan is a no-op, never a second
      // deduction — the deterministic consume op ids would refuse it
      // anyway; reporting this plainly is kinder than a UNIQUE error.
      return const StockOpResult(StockOpStatus.alreadyApplied,
          message: 'Plan already accepted.');
    }
    final CutPlanRow? other = await (_db.select(_db.cutPlans)
          ..where((CutPlans p) =>
              p.cutJobId.equals(row.cutJobId) &
              p.status.equals('accepted') &
              p.id.equals(planId).not())
          ..limit(1))
        .getSingleOrNull();
    if (other != null) {
      return const StockOpResult(StockOpStatus.invalid,
          message: 'Another plan is already accepted for this job — '
              'reverse it before accepting a new one.');
    }

    final Map<String, Set<int>> used = usedInstances(plan);
    try {
      await _db.transaction(() async {
        // Recheck status and competing plans under the same transaction as
        // stock mutations; the earlier UI-friendly checks can race.
        final CutPlanRow? current = await planRowById(planId);
        if (current == null) {
          throw _AcceptFailure(StockOpResult(StockOpStatus.notFound,
              message: 'Plan not found.'));
        }
        if (current.status == 'accepted') {
          throw _AcceptFailure(StockOpResult(StockOpStatus.alreadyApplied,
              message: 'Plan already accepted.'));
        }
        final CutPlanRow? competing = await (_db.select(_db.cutPlans)
              ..where((CutPlans p) => p.cutJobId.equals(current.cutJobId) &
                  p.status.equals('accepted') & p.id.equals(planId).not())
              ..limit(1))
            .getSingleOrNull();
        if (competing != null) {
          throw _AcceptFailure(StockOpResult(StockOpStatus.invalid,
              message: 'Another plan is already accepted for this job.'));
        }
        // Do not accept caller-substituted geometry under an existing id.
        final Object? payload = jsonDecode(current.payloadJson);
        if (payload is! Map<String, Object?> ||
            jsonEncode(payload['input']) != jsonEncode(input.toJson()) ||
            jsonEncode(payload['plan']) != jsonEncode(plan.toJson())) {
          throw _AcceptFailure(StockOpResult(StockOpStatus.invalid,
              message: 'Plan differs from the saved input or layout.'));
        }
        for (final MapEntry<String, Set<int>> e in used.entries) {
          for (final int ordinal in e.value) {
            final String opId = 'accept:$planId:${e.key}:$ordinal';
            final StockOpResult r = await _stock.consume(
              opId: opId,
              stockItemId: e.key,
              qty: 1,
              cutJobId: row.cutJobId,
            );
            if (r.status != StockOpStatus.ok) {
              // An old operation id may be from a reversed acceptance;
              // treating it as a new deduction would fabricate stock use.
              throw _AcceptFailure(r.status == StockOpStatus.alreadyApplied
                  ? StockOpResult(StockOpStatus.invalid,
                      message: r.message ?? 'Stock operation was already applied.')
                  : r);
            }
          }
        }
        await _stock.createOffcuts(_db,
            planId: planId,
            cutJobId: row.cutJobId,
            plan: plan,
            input: input);
        final DateTime now = DateTime.now();
        await _db.updateCutPlan(planId, CutPlansCompanion(
          status: const Value<String>('accepted'),
          stockTouched: const Value<bool>(true),
          updatedAt: Value<DateTime>(now),
        ));
      });
      return const StockOpResult(StockOpStatus.ok);
    } on _AcceptFailure catch (e) {
      return e.result;
    } on Object catch (e) {
      return StockOpResult(StockOpStatus.invalid, message: e.toString());
    }
  }

  /// Undo an acceptance: reverse every consume operation (same
  /// deterministic ids), delete exactly the offcut rows this plan
  /// created, return the plan to `validated`.
  Future<StockOpResult> reverseAccept({
    required String planId,
    required CutJobInput input,
    required CutPlanResult plan,
  }) async {
    final CutPlanRow? row = await planRowById(planId);
    if (row == null) {
      return const StockOpResult(StockOpStatus.notFound, message: 'Plan not found.');
    }
    final Map<String, Set<int>> used = usedInstances(plan);
    try {
      await _db.transaction(() async {
        final CutPlanRow? current = await planRowById(planId);
        if (current == null || current.status != 'accepted') {
          throw _AcceptFailure(const StockOpResult(StockOpStatus.invalid,
              message: 'Plan is not currently accepted.'));
        }
        final Object? payload = jsonDecode(current.payloadJson);
        if (payload is! Map<String, Object?> ||
            jsonEncode(payload['input']) != jsonEncode(input.toJson()) ||
            jsonEncode(payload['plan']) != jsonEncode(plan.toJson())) {
          throw _AcceptFailure(const StockOpResult(StockOpStatus.invalid,
              message: 'Plan differs from the saved input or layout.'));
        }
        for (final MapEntry<String, Set<int>> e in used.entries) {
          for (final int ordinal in e.value) {
            final String opId = 'accept:$planId:${e.key}:$ordinal';
            final StockOpResult r = await _stock.reverse(
              opId: opId,
              newOpId: 'reverse:$planId:${e.key}:$ordinal',
              note: 'plan reversal',
            );
            if (!r.ok) {
              throw _AcceptFailure(r);
            }
          }
        }
        await _stock.deletePlanOffcuts(_db, planId);
        final DateTime now = DateTime.now();
        await _db.updateCutPlan(planId, CutPlansCompanion(
          status: const Value<String>('validated'),
          stockTouched: const Value<bool>(false),
          updatedAt: Value<DateTime>(now),
        ));
      });
      return const StockOpResult(StockOpStatus.ok);
    } on _AcceptFailure catch (e) {
      return e.result;
    } on Object catch (e) {
      return StockOpResult(StockOpStatus.invalid, message: e.toString());
    }
  }

  Future<void> deletePlan(String planId) =>
      (_db.delete(_db.cutPlans)..where((CutPlans p) => p.id.equals(planId)))
          .go();

  Future<void> deleteJob(String jobId) => _db.deleteCutJobCascade(jobId);
}

class _AcceptFailure implements Exception {
  _AcceptFailure(this.result);
  final StockOpResult result;
}
