/// Reusable stock inventory with atomic, idempotent mutations.
///
/// Invariants enforced here (never by the UI):
///  * **Optimization never deducts stock.** Solving, comparing and even
///    saving a plan do not touch this service at all — only the explicit
///    actions below mutate rows, each inside one drift transaction;
///  * **No double deductions.** Every mutation carries a caller-supplied
///    stable operation id (the `stock_movements.id` primary key). A
///    retried operation hits the unique constraint and is reported as
///    `alreadyApplied` instead of running twice;
///  * **Offcuts only from consumed geometry.** [createOffcuts] is the
///    only way an offcut row appears, and callers reach it only from
///    inside the same transaction that consumed real stock — never from
///    a candidate plan;
///  * **Untouched stock is not waste, offcuts are not both.** None of
///    those quantities are computed here at all — they live in the
///    plan metrics with their own denominators.
library;

import 'package:drift/drift.dart';

import '../../../data/database/app_database.dart';
import '../domain/cut_types.dart';

enum StockOpStatus { ok, alreadyApplied, insufficient, notFound, invalid }

class StockOpResult {
  const StockOpResult(this.status, {this.message});
  final StockOpStatus status;
  final String? message;
  bool get ok => status == StockOpStatus.ok || status == StockOpStatus.alreadyApplied;
}

class StockService {
  StockService(this._db);

  final AppDatabase _db;

  Stream<List<StockItemRow>> watchStock({String? projectId}) {
    final $StockItemsTable t = _db.stockItems;
    return (_db.select(t)
          ..where(($StockItemsTable s) =>
              projectId == null ? const Constant(true) : s.projectId.equals(projectId))
          ..orderBy([
            ($StockItemsTable s) =>
                OrderingTerm(expression: s.kind, mode: OrderingMode.asc),
            ($StockItemsTable s) =>
                OrderingTerm(expression: s.name, mode: OrderingMode.asc),
          ]))
        .watch();
  }

  Stream<List<StockMovementRow>> watchMovements({int limit = 100}) {
    final $StockMovementsTable t = _db.stockMovements;
    return (_db.select(t)
          ..orderBy([
            ($StockMovementsTable m) => OrderingTerm(
                expression: m.createdAt, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .watch();
  }

  /// Create or replace a stock row (receive/adjust). Idempotent on
  /// [opId].
  Future<StockOpResult> upsertStock({
    required String opId,
    required String id,
    required String name,
    required String kind,
    String materialId = '',
    double widthM = 0,
    double heightM = 0,
    double lengthM = 0,
    int quantity = 1,
    double? unitCost,
    String? currency,
    String? projectId,
    bool isOffcut = false,
    String? sourceStockItemId,
    String? sourceCutJobId,
  }) =>
        _mutate(opId, (AppDatabase db) async {
          final StockItemRow? existing =
              await (db.select(_db.stockItems)
                    ..where((StockItems t) => t.id.equals(id)))
                  .getSingleOrNull();
          final DateTime now = DateTime.now();
          if (existing == null) {
            await db.into(_db.stockItems).insert(StockItemsCompanion.insert(
                  id: id,
                  name: name,
                  kind: kind,
                  materialId: materialId,
                  widthM: widthM,
                  heightM: heightM,
                  lengthM: lengthM,
                  quantity: quantity,
                  unitCost: Value<double?>(unitCost),
                  currency: currency ?? '',
                  isOffcut: isOffcut,
                  sourceStockItemId: Value<String?>(sourceStockItemId),
                  sourceCutJobId: Value<String?>(sourceCutJobId),
                  projectId: Value<String?>(projectId),
                  createdAt: now,
                ));
          } else {
            await (db.update(_db.stockItems)
                  ..where((StockItems t) => t.id.equals(id)))
                .write(StockItemsCompanion(
              name: Value<String>(name),
              kind: Value<String>(kind),
              materialId: Value<String>(materialId),
              widthM: Value<double>(widthM),
              heightM: Value<double>(heightM),
              lengthM: Value<double>(lengthM),
              quantity: Value<int>(quantity),
              unitCost: Value<double?>(unitCost),
              currency: Value<String>(currency ?? ''),
              projectId: Value<String?>(projectId),
            ));
          }
          await db.into(_db.stockMovements).insert(StockMovementsCompanion
              .insert(
                  id: opId,
                  stockItemId: id,
                  kind: 'receive',
                  deltaQty: quantity,
                  createdAt: now));
        });

  /// Reserve [qty] units of [stockItemId] for [cutJobId]. Does not
  /// change on-hand quantity — only the reserved counter.
  Future<StockOpResult> reserve({
    required String opId,
    required String stockItemId,
    required int qty,
    String? cutJobId,
  }) =>
        _mutate(opId, (AppDatabase db) async {
          final StockItemRow? item = await _forUpdate(db, stockItemId);
          if (item == null) {
            throw const _StockError(StockOpStatus.notFound, 'Stock not found.');
          }
          if (qty < 1) {
            throw const _StockError(StockOpStatus.invalid, 'Quantity must be ≥ 1.');
          }
          if (item.quantity - item.reserved < qty) {
            throw _StockError(StockOpStatus.insufficient,
                'Only ${item.quantity - item.reserved} units are available '
                '(of ${item.quantity}).');
          }
          await (db.update(_db.stockItems)
                ..where((StockItems t) => t.id.equals(stockItemId)))
              .write(StockItemsCompanion(reserved: Value<int>(item.reserved + qty)));
          await db.into(_db.stockMovements).insert(StockMovementsCompanion
              .insert(
                  id: opId,
                  stockItemId: stockItemId,
                  kind: 'reserve',
                  deltaQty: qty,
                  cutJobId: Value<String?>(cutJobId),
                  createdAt: DateTime.now()));
        });

  /// Release a reservation made by [reserve].
  Future<StockOpResult> release({
    required String opId,
    required String stockItemId,
    required int qty,
    String? cutJobId,
  }) =>
        _mutate(opId, (AppDatabase db) async {
          final StockItemRow? item = await _forUpdate(db, stockItemId);
          if (item == null) {
            throw const _StockError(StockOpStatus.notFound, 'Stock not found.');
          }
          if (qty < 1 || item.reserved < qty) {
            throw _StockError(StockOpStatus.invalid,
                'Cannot release $qty — only ${item.reserved} reserved.');
          }
          await (db.update(_db.stockItems)
                ..where((StockItems t) => t.id.equals(stockItemId)))
              .write(StockItemsCompanion(reserved: Value<int>(item.reserved - qty)));
          await db.into(_db.stockMovements).insert(StockMovementsCompanion
              .insert(
                  id: opId,
                  stockItemId: stockItemId,
                  kind: 'release',
                  deltaQty: -qty,
                  cutJobId: Value<String?>(cutJobId),
                  createdAt: DateTime.now()));
        });

  /// Consume [qty] units: on-hand drops by [qty]; a reservation for the
  /// same job is released first when one covers the quantity.
  Future<StockOpResult> consume({
    required String opId,
    required String stockItemId,
    required int qty,
    String? cutJobId,
  }) =>
        _mutate(opId, (AppDatabase db) async {
          final StockItemRow? item = await _forUpdate(db, stockItemId);
          if (item == null) {
            throw const _StockError(StockOpStatus.notFound, 'Stock not found.');
          }
          if (qty < 1 || item.quantity < qty) {
            throw _StockError(
                StockOpStatus.invalid, 'Only ${item.quantity} units on hand.');
          }
          int reserved = item.reserved;
          if (cutJobId != null && reserved >= qty) {
            // The reservation that authorized this consumption goes away
            // with it — never counted twice.
            reserved -= qty;
          } else if (reserved > item.quantity - qty) {
            reserved = item.quantity - qty;
          }
          await (db.update(_db.stockItems)
                ..where((StockItems t) => t.id.equals(stockItemId)))
              .write(StockItemsCompanion(
            quantity: Value<int>(item.quantity - qty),
            reserved: Value<int>(reserved),
          ));
          await db.into(_db.stockMovements).insert(StockMovementsCompanion
              .insert(
                  id: opId,
                  stockItemId: stockItemId,
                  kind: 'consume',
                  deltaQty: -qty,
                  cutJobId: Value<String?>(cutJobId),
                  createdAt: DateTime.now()));
        });

  /// Reverse a previous movement by its operation id — compensating
  /// entry, never a deletion. Idempotent: a second reverse of the same
  /// op is reported `alreadyApplied`.
  Future<StockOpResult> reverse({
    required String opId,
    required String newOpId,
    String note = '',
  }) =>
        _mutate(newOpId, (AppDatabase db) async {
          final StockMovementRow? original =
              await (db.select(_db.stockMovements)
                    ..where((StockMovements m) => m.id.equals(opId)))
                  .getSingleOrNull();
          if (original == null) {
            throw const _StockError(
                StockOpStatus.notFound, 'Movement not found.');
          }
          final StockMovementRow? already =
              await (db.select(_db.stockMovements)
                    ..where((StockMovements m) =>
                        m.kind.equals('reverse') &
                        m.note.equals('reverse:$opId')))
                  .getSingleOrNull();
          if (already != null) {
            throw const _StockError(
                StockOpStatus.alreadyApplied, 'Already reversed.');
          }
          final StockItemRow? item =
              await _forUpdate(db, original.stockItemId);
          if (item == null) {
            throw const _StockError(StockOpStatus.notFound, 'Stock not found.');
          }
          final int delta = original.deltaQty;
          if (original.kind == 'reserve') {
            await (db.update(_db.stockItems)
                  ..where((StockItems t) => t.id.equals(item.id)))
                .write(StockItemsCompanion(
                    reserved: Value<int>((item.reserved - delta)
                        .clamp(0, 1 << 30))));
          } else if (original.kind == 'release') {
            await (db.update(_db.stockItems)
                  ..where((StockItems t) => t.id.equals(item.id)))
                .write(StockItemsCompanion(
                    reserved: Value<int>((item.reserved - delta)
                        .clamp(0, item.quantity))));
          } else if (original.kind == 'receive') {
            await (db.update(_db.stockItems)
                  ..where((StockItems t) => t.id.equals(item.id)))
                .write(StockItemsCompanion(
                    quantity: Value<int>((item.quantity - delta)
                        .clamp(0, 1 << 30))));
          } else if (original.kind == 'consume') {
            await (db.update(_db.stockItems)
                  ..where((StockItems t) => t.id.equals(item.id)))
                .write(StockItemsCompanion(
                    quantity: Value<int>(item.quantity - delta)));
          } else {
            throw const _StockError(
                StockOpStatus.invalid, 'This movement cannot be reversed.');
          }
          await db.into(_db.stockMovements).insert(StockMovementsCompanion
              .insert(
                  id: newOpId,
                  stockItemId: original.stockItemId,
                  kind: 'reverse',
                  deltaQty: -delta,
                  cutJobId: Value<String?>(original.cutJobId),
                  note: note.isEmpty ? 'reverse:$opId' : 'reverse:$opId $note',
                  createdAt: DateTime.now()));
        });

  /// Create offcut rows from **actual consumed geometry** — called only
  /// from inside the transaction that consumed the parent stock, with
  /// [planId] prefixing every id so a plan reversal can remove exactly
  /// the rows this acceptance created. Candidate plans never reach here.
  Future<void> createOffcuts(
    AppDatabase db, {
    required String planId,
    required String cutJobId,
    required CutPlanResult plan,
    required CutJobInput input,
    String? projectId,
  }) async {
    if (plan.offcuts.isEmpty) return;
    final Map<String, StockSpec> specs = <String, StockSpec>{
      for (final StockSpec s in input.stocks) s.id: s,
    };
    int i = 0;
    for (final OffcutRecord o in plan.offcuts) {
      final StockSpec? spec = specs[o.stockSpecId];
      if (spec == null) continue;
      await db.into(_db.stockItems).insert(StockItemsCompanion.insert(
            id: 'offcut:$planId:${i++}',
            name: plan.mode == CutMode.cut1d
                ? 'Offcut ${o.wM.toStringAsFixed(3)} m'
                : 'Offcut ${o.wM.toStringAsFixed(3)}×${o.hM.toStringAsFixed(3)} m',
            kind: plan.mode == CutMode.cut1d ? 'bar' : 'sheet',
            materialId: spec.materialId,
            widthM: plan.mode == CutMode.cut2d ? o.wM : 0,
            heightM: plan.mode == CutMode.cut2d ? o.hM : 0,
            lengthM: plan.mode == CutMode.cut1d ? o.wM : 0,
            quantity: 1,
            isOffcut: true,
            sourceStockItemId: Value<String?>(spec.id),
            sourceCutJobId: Value<String?>(cutJobId),
            projectId: Value<String?>(projectId),
            createdAt: DateTime.now(),
          ));
    }
  }

  /// Remove the offcut rows an acceptance created for [planId].
  Future<void> deletePlanOffcuts(AppDatabase db, String planId) async {
    await (db.delete(_db.stockItems)
          ..where((StockItems t) => t.id.like('offcut:$planId:%')))
        .go();
  }

  Future<StockItemRow?> _forUpdate(AppDatabase db, String id) =>
      (db.select(_db.stockItems)
            ..where((StockItems t) => t.id.equals(id))
            ..limit(1))
          .getSingleOrNull();

  /// One transaction: unique-op-id insert first (a duplicate means a
  /// retry of an already-applied operation), then the mutation.
  Future<StockOpResult> _mutate(
    String opId,
    Future<void> Function(AppDatabase db) body,
  ) async {
    if (opId.trim().isEmpty || opId.length > 64) {
      return const StockOpResult(StockOpStatus.invalid,
          message: 'Operation id must be 1–64 characters.');
    }
    try {
      await _db.transaction(() async {
        // Probe for the operation id first: a retry must not re-run.
        final StockMovementRow? prior =
            await (_db.select(_db.stockMovements)
                  ..where((StockMovements m) => m.id.equals(opId))
                  ..limit(1))
                .getSingleOrNull();
        if (prior != null) {
          throw const _StockError(
              StockOpStatus.alreadyApplied, 'Operation already applied.');
        }
        await body(_db);
      });
      return const StockOpResult(StockOpStatus.ok);
    } on _StockError catch (e) {
      return StockOpResult(e.status, message: e.message);
    } catch (e) {
      // Unique-constraint race on the operation id: the other writer won.
      final String msg = e.toString();
      if (msg.contains('UNIQUE') && msg.contains('stock_movements')) {
        return const StockOpResult(StockOpStatus.alreadyApplied,
            message: 'Operation already applied.');
      }
      return StockOpResult(StockOpStatus.invalid, message: msg);
    }
  }
}

class _StockError implements Exception {
  const _StockError(this.status, this.message);
  final StockOpStatus status;
  final String message;
}
