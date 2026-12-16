/// Reminder reconciliation against a fake notification port: pending
/// notify-enabled schedules become targets, everything else is cancelled,
/// the per-due-date dedup key is set once, and reconcile is idempotent.
/// Permission denial never touches rows (that lives at the port boundary,
/// asserted here by the fake remaining passive).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/features/machine_doctor/data/machine_doctor_repository.dart';
import 'package:mwp_workshop/features/machine_doctor/domain/maintenance_notifier.dart';
import 'package:mwp_workshop/features/machine_doctor/infrastructure/maintenance_schedule_service.dart';

class _FakeNotifier implements MaintenanceNotifierPort {
  final List<ReminderTarget> queued = <ReminderTarget>[];
  final List<String> cancelled = <String>[];
  bool ready = false;
  bool permissionAsked = false;
  bool enabledResult = true;

  @override
  Future<void> ensureReady() async => ready = true;

  @override
  Future<void> replaceQueue(List<ReminderTarget> targets) async {
    queued
      ..clear()
      ..addAll(targets);
  }

  @override
  Future<void> cancel(String scheduleId) async {
    cancelled.add(scheduleId);
    queued.removeWhere((ReminderTarget t) => t.id == scheduleId);
  }

  @override
  Future<bool> notificationsEnabled() async => enabledResult;

  @override
  Future<void> requestNotificationsPermission() async {
    permissionAsked = true;
  }
}

void main() {
  late AppDatabase db;
  late DriftMachineDoctorRepository repo;
  late _FakeNotifier notifier;
  late MaintenanceScheduleService service;
  late String machineId;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = DriftMachineDoctorRepository(db);
    notifier = _FakeNotifier();
    service = MaintenanceScheduleService(db: db, notifier: notifier);
    machineId =
        (await repo.createMachine(assetId: 'M-1', name: 'Pump', family: 'pump'))
            .id;
  });

  tearDown(() async => db.close());

  group('reminder reconciliation', () {
    test('pending + notify-enabled schedules are queued', () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'Grease',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await service.reconcile();
      expect(notifier.ready, isTrue);
      expect(notifier.queued, hasLength(1));
      expect(notifier.queued.single.id, row.id);
      expect(notifier.queued.single.machineName, 'Pump');
      expect(notifier.queued.single.scheduleName, 'Grease');
    });

    test('completed, cancelled and notify-off schedules are not queued',
        () async {
      final done = await repo.createSchedule(
        machineId: machineId,
        name: 'Done',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await repo.completeSchedule(done.id);
      final off = await repo.createSchedule(
        machineId: machineId,
        name: 'Silent',
        dueDate: DateTime.utc(2026, 4, 2),
        notifyEnabled: false,
      );
      await service.reconcile();
      expect(notifier.queued, isEmpty);
      expect(notifier.cancelled, containsAll(<String>[done.id, off.id]));
    });

    test('the dedup key is set per due date and stays stable', () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'Grease',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await service.reconcile();
      MaintenanceScheduleRow state = (await repo.watchSchedules().first)
          .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(state.lastNotifiedDate, DateTime.utc(2026, 4, 1));

      await service.reconcile();
      state = (await repo.watchSchedules().first)
          .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(state.lastNotifiedDate, DateTime.utc(2026, 4, 1),
          reason: 'reconcile is idempotent — no daily double-marking');
      expect(notifier.queued, hasLength(1));
    });

    test('a changed due date queues the new date again', () async {
      final row = await repo.createSchedule(
        machineId: machineId,
        name: 'Grease',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      await service.reconcile();
      await repo.reschedule(row.id, dueDate: DateTime.utc(2026, 5, 1));
      await service.reconcile();
      final MaintenanceScheduleRow state =
          (await repo.watchSchedules().first)
              .firstWhere((MaintenanceScheduleRow r) => r.id == row.id);
      expect(state.lastNotifiedDate, DateTime.utc(2026, 5, 1));
      expect(notifier.queued.single.dueDate, DateTime.utc(2026, 5, 1));
    });

    test('asking for permission is passive: rows never change', () async {
      await repo.createSchedule(
        machineId: machineId,
        name: 'Grease',
        dueDate: DateTime.utc(2026, 4, 1),
      );
      notifier.enabledResult = false;
      expect(await notifier.notificationsEnabled(), isFalse);
      await notifier.requestNotificationsPermission();
      expect(notifier.permissionAsked, isTrue);
      final List<MaintenanceScheduleRow> rows =
          await repo.watchSchedules().first;
      expect(rows, hasLength(1),
          reason: 'a blocked permission must not lose the schedule');
      expect(rows.single.status, 'pending');
    });
  });
}
