/// Reconciles maintenance-schedule rows with the notification port:
/// read the rows, build the reminder targets, hand them over. Called on
/// app start and after every schedule mutation, so the platform queue
/// always mirrors the database (the design's "reconcile on start").
library;

import 'package:drift/drift.dart';

import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/database/tables.dart' show MaintenanceSchedules;
import 'package:mwp_workshop/features/machine_doctor/domain/maintenance_notifier.dart';

class MaintenanceScheduleService {
  const MaintenanceScheduleService({
    required AppDatabase db,
    required MaintenanceNotifierPort notifier,
  })  : _db = db,
        _notifier = notifier;

  final AppDatabase _db;
  final MaintenanceNotifierPort _notifier;

  /// Rebuilds the whole reminder queue from the current rows.
  Future<void> reconcile() async {
    await _notifier.ensureReady();
    final List<MaintenanceScheduleRow> rows =
        await _db.readAllSchedulesForBackup();
    final Map<String, String> machineNames = <String, String>{
      for (final MachineRow m in await _db.readAllMachinesForBackup())
        m.id: m.name,
    };
    final List<ReminderTarget> targets = <ReminderTarget>[];
    for (final MaintenanceScheduleRow row in rows) {
      if (row.status != 'pending' || !row.notifyEnabled) {
        await _notifier.cancel(row.id);
        continue;
      }
      targets.add(
        ReminderTarget(
          id: row.id,
          machineName: machineNames[row.machineId] ?? 'Unknown machine',
          scheduleName: row.name,
          dueDate: row.dueDate,
        ),
      );
      // Bookkeeping: the reminder for this due date is queued. Kept per
      // due date so a changed due date queues again (design-notes Phase 07).
      if (row.lastNotifiedDate != row.dueDate) {
        await (_db.update(_db.maintenanceSchedules)
              ..where((MaintenanceSchedules tbl) => tbl.id.equals(row.id)))
            .write(
          MaintenanceSchedulesCompanion(
            lastNotifiedDate: Value<DateTime>(row.dueDate),
          ),
        );
      }
    }
    await _notifier.replaceQueue(targets);
  }

  /// A single schedule left the pending+notify set (completed, cancelled,
  /// disabled, deleted) — drop just its reminder.
  Future<void> cancelReminder(String scheduleId) =>
      _notifier.cancel(scheduleId);
}
