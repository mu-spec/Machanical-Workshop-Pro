/// The append-only stock ledger (Phase 05 extended by Phase 06 metadata):
/// operation-id idempotency, no negative balances, explicit reasons,
/// reversals as new rows, adjust semantics, and the metadata path that
/// never moves stock. Return/transfer are schema-level movement kinds
/// (the table's CHECK accepts them) — no service method claims to create
/// them yet, so nothing here pretends otherwise. Not executed in the
/// authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/cutting/application/stock_service.dart';

void main() {
  late AppDatabase db;
  late StockService stock;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    stock = StockService(db);
  });

  tearDown(() => db.close());

  Future<void> addSheet() async {
    final StockOpResult r = await stock.upsertStock(
      opId: 'recv-seed',
      id: 'sheet-1',
      name: 'Mild steel 1220×2440',
      kind: 'sheet',
      quantity: 5,
    );
    expect(r.ok, isTrue, reason: r.message);
  }

  group('receive / consume', () {
    test('receiveMore adds quantity and records a ledger row', () async {
      await addSheet();
      final StockOpResult r = await stock.receiveMore(
        opId: 'recv-2',
        stockItemId: 'sheet-1',
        qty: 3,
        note: 'second delivery',
      );
      expect(r.ok, isTrue, reason: r.message);
      final StockItemRow row = (await stock.watchStock().first).single;
      expect(row.quantity, 8);

      final List<StockMovementRow> moves =
          await stock.watchMovements(stockItemId: 'sheet-1').first;
      expect(moves.any((StockMovementRow m) => m.id == 'recv-2'), isTrue);
      expect(moves.any((StockMovementRow m) => m.note == 'second delivery'),
          isTrue);
    });

    test('consumeOut requires a reason and cannot go negative', () async {
      await addSheet();
      final StockOpResult refused = await stock.consumeOut(
        opId: 'consume-1',
        stockItemId: 'sheet-1',
        qty: 6,
        reason: 'too much',
      );
      expect(refused.ok, isFalse);
      expect(refused.status, StockOpStatus.insufficient);

      final StockOpResult noReason = await stock.consumeOut(
        opId: 'consume-2',
        stockItemId: 'sheet-1',
        qty: 1,
        reason: '   ',
      );
      expect(noReason.ok, isFalse);

      final StockOpResult ok = await stock.consumeOut(
        opId: 'consume-3',
        stockItemId: 'sheet-1',
        qty: 2,
        reason: 'job JOB-1',
      );
      expect(ok.ok, isTrue, reason: ok.message);
      expect((await stock.watchStock().first).single.quantity, 3);
    });

    test('the same op id never applies twice', () async {
      await addSheet();
      final StockOpResult first = await stock.receiveMore(
          opId: 'dup', stockItemId: 'sheet-1', qty: 1);
      expect(first.ok, isTrue);
      final StockOpResult again = await stock.receiveMore(
          opId: 'dup', stockItemId: 'sheet-1', qty: 1);
      expect(again.status, StockOpStatus.alreadyApplied);
      expect((await stock.watchStock().first).single.quantity, 6,
          reason: 'no double receive');
    });
  });

  group('adjust', () {
    test('sets an absolute quantity with a signed delta row', () async {
      await addSheet();
      final StockOpResult down = await stock.adjust(
        opId: 'adj-1',
        stockItemId: 'sheet-1',
        newQuantity: 2,
        reason: 'stock count',
      );
      expect(down.ok, isTrue, reason: down.message);
      expect((await stock.watchStock().first).single.quantity, 2);

      final StockMovementRow row = (await stock.watchMovements(
              stockItemId: 'sheet-1')
          .first)
          .firstWhere((StockMovementRow m) => m.id == 'adj-1');
      expect(row.deltaQty, -3);
      expect(row.kind, 'adjust');
    });

    test('refuses to drop below the reserved counter', () async {
      await addSheet();
      final StockOpResult reserved =
          await stock.reserve(opId: 'res-1', stockItemId: 'sheet-1', qty: 4);
      expect(reserved.ok, isTrue, reason: reserved.message);

      final StockOpResult down = await stock.adjust(
        opId: 'adj-2',
        stockItemId: 'sheet-1',
        newQuantity: 1,
        reason: 'count',
      );
      expect(down.ok, isFalse);
      expect(down.status, StockOpStatus.insufficient);
      expect((await stock.watchStock().first).single.quantity, 5);
    });

    test('adjust to the same quantity is refused, not a no-op row', () async {
      await addSheet();
      final StockOpResult same = await stock.adjust(
        opId: 'adj-3',
        stockItemId: 'sheet-1',
        newQuantity: 5,
        reason: 'count',
      );
      expect(same.ok, isFalse);
    });
  });

  group('reverse', () {
    test('a reversal is a new row — history is never rewritten', () async {
      await addSheet();
      await stock.consumeOut(
          opId: 'c-1', stockItemId: 'sheet-1', qty: 2, reason: 'job');
      expect((await stock.watchStock().first).single.quantity, 3);

      final StockOpResult rev = await stock.reverse(
        opId: 'c-1',
        newOpId: 'rev-1',
        note: 'wrong job',
      );
      expect(rev.ok, isTrue, reason: rev.message);

      // Quantity restored…
      expect((await stock.watchStock().first).single.quantity, 5);
      // …and both rows still exist (append-only).
      final List<StockMovementRow> moves =
          await stock.watchMovements(stockItemId: 'sheet-1').first;
      expect(moves.any((StockMovementRow m) => m.id == 'c-1'), isTrue);
      expect(moves.any((StockMovementRow m) => m.id == 'rev-1'), isTrue);
      final StockMovementRow original = moves
          .firstWhere((StockMovementRow m) => m.id == 'c-1');
      expect(original.kind, 'consume', reason: 'the original row is untouched');
    });

    test('a reversal with a note still prevents a second reversal', () async {
      await addSheet();
      await stock.consumeOut(
          opId: 'c-note', stockItemId: 'sheet-1', qty: 1, reason: 'job');
      final StockOpResult first = await stock.reverse(
          opId: 'c-note', newOpId: 'rev-note', note: 'wrong job');
      expect(first.status, StockOpStatus.ok);
      final StockOpResult retry = await stock.reverse(
          opId: 'c-note', newOpId: 'rev-note', note: 'wrong job');
      expect(retry.status, StockOpStatus.alreadyApplied);
      final StockOpResult duplicate = await stock.reverse(
          opId: 'c-note', newOpId: 'rev-other');
      expect(duplicate.ok, isFalse);
      expect((await stock.watchStock().first).single.quantity, 5);
    });

    test('idempotent stock-out retry cannot rewrite its original reason', () async {
      await addSheet();
      await stock.consumeOut(opId: 'out-note', stockItemId: 'sheet-1',
          qty: 1, reason: 'original reason');
      final StockOpResult retry = await stock.consumeOut(
          opId: 'out-note', stockItemId: 'sheet-1', qty: 1,
          reason: 'different reason');
      expect(retry.status, StockOpStatus.alreadyApplied);
      final List<StockMovementRow> rows = await stock.watchMovements().first;
      expect(rows.firstWhere((StockMovementRow m) => m.id == 'out-note').note,
          'original reason');
      expect((await stock.watchStock().first).single.quantity, 4);
    });

    test('reversing the same movement twice is refused', () async {
      await addSheet();
      await stock.consumeOut(
          opId: 'c-2', stockItemId: 'sheet-1', qty: 1, reason: 'job');
      final StockOpResult first =
          await stock.reverse(opId: 'c-2', newOpId: 'rev-a');
      expect(first.ok, isTrue, reason: first.message);
      final StockOpResult second =
          await stock.reverse(opId: 'c-2', newOpId: 'rev-b');
      expect(second.ok, isFalse);
      expect((await stock.watchStock().first).single.quantity, 5);
    });
  });

  group('metadata (Phase 06)', () {
    test('updateMetadata never creates a movement', () async {
      await addSheet();
      final int before =
          (await stock.watchMovements(stockItemId: 'sheet-1').first).length;
      final StockOpResult r = await stock.updateMetadata(
        stockItemId: 'sheet-1',
        category: 'raw',
        supplier: 'Steel Co',
        binLocation: 'A-1',
        minStock: 2,
        unit: 'sheet',
        notes: 'kept dry',
      );
      expect(r.ok, isTrue, reason: r.message);
      final StockItemRow row = (await stock.watchStock().first).single;
      expect(row.category, 'raw');
      expect(row.supplier, 'Steel Co');
      expect(row.binLocation, 'A-1');
      expect(row.minStock, 2);
      expect(row.quantity, 5, reason: 'quantity untouched');
      expect(
        (await stock.watchMovements(stockItemId: 'sheet-1').first).length,
        before,
        reason: 'editing metadata is not a stock movement',
      );
    });

    test('low-stock filter needs a configured threshold', () async {
      await addSheet();
      // No threshold yet → never low.
      expect(await stock.watchStock(lowStockOnly: true).first, isEmpty);

      await stock.updateMetadata(stockItemId: 'sheet-1', minStock: 10);
      expect(
          await stock.watchStock(lowStockOnly: true).first, hasLength(1));

      await stock.updateMetadata(
          stockItemId: 'sheet-1', clearMinStock: true);
      expect(await stock.watchStock(lowStockOnly: true).first, isEmpty);
    });

    test('category and search filters narrow the list', () async {
      await addSheet();
      await stock.upsertStock(
        opId: 'recv-tools',
        id: 'blade-1',
        name: 'Saw blade',
        kind: 'other',
        quantity: 2,
      );
      await stock.updateMetadata(stockItemId: 'blade-1', category: 'spare');

      expect(
        await stock.watchStock(category: 'spare').first,
        hasLength(1),
      );
      expect(
        (await stock.watchStock(search: 'blade').first).single.id,
        'blade-1',
      );
      expect(
        await stock.watchStock(search: 'zzz').first,
        isEmpty,
      );
    });
  });

  group('ledger integrity', () {
    test('every movement carries a stable operation id', () async {
      await addSheet();
      await stock.receiveMore(opId: 'x-1', stockItemId: 'sheet-1', qty: 1);
      await stock.consumeOut(
          opId: 'x-2', stockItemId: 'sheet-1', qty: 1, reason: 'use');
      final List<StockMovementRow> moves =
          await stock.watchMovements(stockItemId: 'sheet-1').first;
      expect(moves, hasLength(3)); // seed receive + x-1 + x-2
      for (final StockMovementRow m in moves) {
        expect(m.id, isNotEmpty);
      }
      final Set<String> ids =
          moves.map((StockMovementRow m) => m.id).toSet();
      expect(ids, hasLength(moves.length), reason: 'op ids are unique');
    });

    test('schema-level movement kinds include return and transfer', () async {
      // The CHECK constraint admits them for future explicit actions;
      // no service method claims to create them yet.
      await addSheet();
      await db.into(db.stockMovements).insert(StockMovementsCompanion.insert(
            id: 'kind-return',
            stockItemId: 'sheet-1',
            kind: 'return',
            deltaQty: 1,
            createdAt: DateTime.utc(2026, 1, 1),
          ));
      await db.into(db.stockMovements).insert(StockMovementsCompanion.insert(
            id: 'kind-transfer',
            stockItemId: 'sheet-1',
            kind: 'transfer',
            deltaQty: -1,
            createdAt: DateTime.utc(2026, 1, 2),
          ));
      final List<StockMovementRow> moves =
          await stock.watchMovements(stockItemId: 'sheet-1').first;
      expect(moves.any((StockMovementRow m) => m.kind == 'return'), isTrue);
      expect(moves.any((StockMovementRow m) => m.kind == 'transfer'), isTrue);
    });
  });
}
