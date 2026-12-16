/// Service records: persistence, part links, machine filtering and the
/// delete rule that takes the part links with it. Creating a record never
/// touches stock.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/machine_doctor/data/machine_doctor_repository.dart';

void main() {
  late AppDatabase db;
  late DriftMachineDoctorRepository repo;
  late String machineId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftMachineDoctorRepository(db);
    final row = await repo.createMachine(
      assetId: 'M-1',
      name: 'Pump A',
      family: 'pump',
    );
    machineId = row.id;
  });

  tearDown(() async => db.close());

  group('service records', () {
    test('create persists fields and part links', () async {
      final ServiceRecordRow record = await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 3, 1),
        serviceType: 'corrective',
        reportedIssue: 'Noise at coupling',
        workPerformed: 'Realigned coupling',
        unresolved: 'Watch bearing temperature',
        technician: 'Typed by user',
        labourMinor: 1500,
        currency: 'PKR',
        parts: const <ServicePartInput>[
          ServicePartInput(stockItemId: 'st-1', quantity: 2, note: 'seal'),
        ],
      );
      final ServiceRecordRow? loaded =
          await repo.watchServiceRecord(record.id).first;
      expect(loaded, isNotNull);
      expect(loaded!.workPerformed, 'Realigned coupling');
      expect(loaded.labourMinor, 1500);
      final List<ServicePartRow> parts =
          await repo.watchServiceParts(record.id).first;
      expect(parts, hasLength(1));
      expect(parts.single.stockItemId, 'st-1');
      expect(parts.single.quantity, 2);
    });

    test('history is preserved per machine', () async {
      await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 1, 1),
        workPerformed: 'First',
      );
      await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 6, 1),
        workPerformed: 'Second',
      );
      final List<ServiceRecordRow> rows =
          await repo.watchServiceRecords(machineId: machineId).first;
      expect(rows, hasLength(2));
      expect(rows.first.workPerformed, 'Second',
          reason: 'newest first');
    });

    test('delete removes the record and its part links together', () async {
      final ServiceRecordRow record = await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 2, 1),
        workPerformed: 'x',
        parts: const <ServicePartInput>[
          ServicePartInput(stockItemId: 'st-1', quantity: 1),
        ],
      );
      await repo.deleteServiceRecord(record.id);
      expect(await repo.watchServiceRecords(machineId: machineId).first,
          isEmpty);
      expect(await repo.watchServiceParts(record.id).first, isEmpty);
    });

    test('creating a record does not move stock', () async {
      await db.into(db.stockItems).insert(
            StockItemsCompanion.insert(
              id: 'st-1',
              name: 'Shaft seal',
              kind: 'component',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
          );
      await repo.createServiceRecord(
        machineId: machineId,
        serviceDate: DateTime.utc(2026, 3, 1),
        workPerformed: 'Replaced seal',
        parts: const <ServicePartInput>[
          ServicePartInput(stockItemId: 'st-1', quantity: 1),
        ],
      );
      final List<QueryRow> rows =
          await db.customSelect('SELECT quantity FROM stock_items WHERE id = \'st-1\'').get();
      expect(rows.single.read<int>('quantity'), 1,
          reason: 'a linked part is a record, not a consumption');
    });
  });
}
