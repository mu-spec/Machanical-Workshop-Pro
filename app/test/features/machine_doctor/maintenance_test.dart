/// Maintenance schedules: due states from real dates, complete semantics
/// (once completes, recurring moves forward), cancel and reschedule.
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

  group('maintenance schedules', () {
    test('create a once reminder that is pending', () async {
      final MaintenanceScheduleRow row = await repo.createSchedule(
        machineId: machineId,
        name: 'Seal check',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      expect(row.status, 'pending');
      expect(row.kind, 'once');
      expect(row.notifyEnabled, isTrue);
      expect(row.lastNotifiedDate, isNull);
    });

    test('completing a once schedule stamps completedAt', () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'One-off',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await repo.completeSchedule(row.id);
      final MaintenanceScheduleRow? after =
          await repo.watchSchedules(machineId: machineId).first
              .then((List<MaintenanceScheduleRow> l) =>
                  l.firstWhere((MaintenanceScheduleRow r) => r.id == row.id));
      expect(after!.status, 'completed');
      expect(after.completedAt, isNotNull);
    });

    test('completing a recurring schedule advances the due date instead',
        () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'Grease bearings',
        dueDate: DateTime.utc(2026, 4, 1),
        kind: 'recurring',
        intervalDays: 30,
      );
      await repo.completeSchedule(row.id);
      final MaintenanceScheduleRow after =
          (await repo.watchSchedules(machineId: machineId).first)
              .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(after.status, 'pending',
          reason: 'a recurring reminder never completes away');
      expect(
        after.dueDate.isAfter(DateTime.utc(2026, 4, 1)),
        isTrue,
      );
      expect(after.intervalDays, 30);
    });

    test('cancel disables notifications; reschedule clears the dedup key',
        () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'Due soon',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await db
          .update(db.maintenanceSchedules)
          .write(MaintenanceSchedulesCompanion(
            lastNotifiedDate: Value<DateTime>(DateTime.utc(2026, 4, 1)),
          ));
      await repo.reschedule(row.id, dueDate: DateTime.utc(2026, 5, 1));
      MaintenanceScheduleRow state = (await repo
              .watchSchedules(machineId: machineId).first)
          .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(state.dueDate, DateTime.utc(2026, 5, 1));
      expect(state.lastNotifiedDate, isNull,
          reason: 'a new due date must be able to notify again');

      await repo.cancelSchedule(row.id);
      state = (await repo.watchSchedules(machineId: machineId).first)
          .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(state.status, 'cancelled');
      expect(state.notifyEnabled, isFalse);
    });

    test('watchSchedules orders by due date ascending', () async {
      await repo.createSchedule(
        machineId: machineId,
        name: 'Later',
        dueDate: DateTime.utc(2026, 8, 1),
      );
      await repo.createSchedule(
        machineId: machineId,
        name: 'Sooner',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      final List<MaintenanceScheduleRow> rows =
          await repo.watchSchedules(machineId: machineId).first;
      expect(rows.first.name, 'Sooner');
    });
  });
}
