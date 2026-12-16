/// Stock integration rule: service parts LINK to real stock rows, but a
/// saved service record never moves stock — consumption is a separate
/// explicit StockService action, and the reversal double-guard restores it.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/cutting/application/stock_service.dart';
import 'package:mwp_workshop/features/machine_doctor/data/machine_doctor_repository.dart';

void main() {
  late AppDatabase db;
  late DriftMachineDoctorRepository repo;
  late StockService stock;
  late String machineId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftMachineDoctorRepository(db);
    stock = StockService(db);
    machineId = (await repo.createMachine(
      assetId: 'M-1',
      name: 'Pump',
      family: 'pump',
    ))
        .id;
    final StockOpResult seeded = await stock.upsertStock(
      opId: 'seed-1',
      id: 'st-1',
      name: 'Shaft seal',
      kind: 'component',
      quantity: 5,
    );
    expect(seeded.ok, isTrue);
  });

  tearDown(() async => db.close());

  group('stock × service integration', () {
    test('a linked part leaves the quantity untouched', () async {
      await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 3, 1),
        workPerformed: 'Replaced seal',
        parts: const <ServicePartInput>[
          ServicePartInput(stockItemId: 'st-1', quantity: 2),
        ],
      );
      final List<QueryRow> rows = await db
          .customSelect('SELECT quantity FROM stock_items WHERE id = \'st-1\'')
          .get();
      expect(rows.single.read<int>('quantity'), 5,
          reason: 'drafts/records never move stock by themselves');
    });

    test('explicit consumption then reversal restores the quantity',
        () async {
      final StockOpResult consumed = await stock.consume(
        opId: 'op-consume-1',
        stockItemId: 'st-1',
        qty: 2,
      );
      expect(consumed.ok, isTrue);
      var rows = await db
          .customSelect('SELECT quantity FROM stock_items WHERE id = \'st-1\'')
          .get();
      expect(rows.single.read<int>('quantity'), 3);

      final StockOpResult reversed = await stock.reverse(
        opId: 'op-consume-1',
        newOpId: 'op-reverse-1',
      );
      expect(reversed.ok, isTrue);
      rows = await db
          .customSelect('SELECT quantity FROM stock_items WHERE id = \'st-1\'')
          .get();
      expect(rows.single.read<int>('quantity'), 5);

      // The reverse double-guard: a second reversal is refused.
      final StockOpResult again = await stock.reverse(
        opId: 'op-consume-1',
        newOpId: 'op-reverse-2',
      );
      expect(again.ok, isFalse);
    });
  });
}
