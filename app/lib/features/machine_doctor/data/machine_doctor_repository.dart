/// Machine Doctor repository — the only writer of the Phase 07 tables
/// (machines, investigations, inspections, inspection items, service
/// records, service parts, maintenance schedules).
///
/// Rules enforced here, not in the UI:
///   * `assetId` is unique — a duplicate is refused, never silently renamed;
///   * archive is soft (`archivedAt`) so history keeps its machine;
///   * inspections are never auto-completed — completion is an explicit
///     call after the user confirms every item;
///   * service parts reference real stock rows; consuming stock is a
///     separate explicit StockService action, never implied by a save;
///   * money stays in minor units with an explicit currency (Phase 06
///     engine rules).
library;

import 'package:drift/drift.dart';

import '../../../core/utils/id.dart';
import '../../../data/database/app_database.dart';

/// Thrown when an asset id already exists.
class DuplicateAssetIdException implements Exception {
  const DuplicateAssetIdException(this.assetId);

  final String assetId;

  @override
  String toString() => 'DuplicateAssetIdException($assetId)';
}

abstract interface class MachineDoctorRepository {
  // ── Machines ──
  Stream<List<MachineRow>> watchMachines({
    String search = '',
    bool includeArchived = false,
  });

  Stream<MachineRow?> watchMachine(String id);

  Future<MachineRow?> findById(String id);

  /// By the stable asset id (the QR payload key).
  Future<MachineRow?> findByAssetId(String assetId);

  Future<MachineRow> createMachine({
    required String assetId,
    required String name,
    required String family,
    String manufacturer = '',
    String model = '',
    String serialNumber = '',
    String location = '',
    DateTime? installDate,
    int? ratedRpm,
    String ratedPower = '',
    String nameplateJson = '',
    int? defaultIntervalDays,
    String notes = '',
  });

  Future<void> updateMachine(
    String id, {
    required String assetId,
    required String name,
    required String family,
    String manufacturer = '',
    String model = '',
    String serialNumber = '',
    String location = '',
    DateTime? installDate,
    int? ratedRpm,
    String ratedPower = '',
    String nameplateJson = '',
    int? defaultIntervalDays,
    String notes = '',
  });

  Future<void> archiveMachine(String id);

  Future<void> unarchiveMachine(String id);

  // ── Investigations ──
  Stream<List<InvestigationRow>> watchInvestigations({String? machineId});

  Stream<InvestigationRow?> watchInvestigation(String id);

  Future<InvestigationRow> createInvestigation({
    String? machineId,
    required String family,
    required String symptom,
    String component = '',
    String title = '',
    String answersJson = '[]',
  });

  /// Replaces the preserved answers (backtracking re-saves the map).
  Future<void> saveAnswers(String id, {required String answersJson});

  Future<void> closeInvestigation(String id);

  // ── Inspections ──
  Stream<List<InspectionRow>> watchInspections({String? machineId});

  Stream<InspectionRow?> watchInspection(String id);

  Stream<List<InspectionItemRow>> watchInspectionItems(String inspectionId);

  /// Starts a run: one row per checklist item, [itemKeys] in order.
  Future<InspectionRow> startInspection({
    required String machineId,
    required String checklistKey,
    required List<String> itemKeys,
  });

  /// Records one item's outcome; `unresolved` mirrors requires_attention.
  Future<void> setInspectionItem({
    required String inspectionId,
    required String itemKey,
    required String outcome,
    String note = '',
    String? attachmentId,
  });

  /// Explicit completion only — the caller has confirmed the run.
  Future<void> completeInspection(String inspectionId);

  // ── Service records ──
  Stream<List<ServiceRecordRow>> watchServiceRecords({String? machineId});

  Stream<ServiceRecordRow?> watchServiceRecord(String id);

  Stream<List<ServicePartRow>> watchServiceParts(String serviceId);

  Future<ServiceRecordRow> createServiceRecord({
    required String machineId,
    required DateTime serviceDate,
    String serviceType = 'other',
    String reportedIssue = '',
    String workPerformed = '',
    String observations = '',
    String findings = '',
    String unresolved = '',
    DateTime? nextServiceDate,
    String? projectId,
    String technician = '',
    String notes = '',
    int labourMinor = 0,
    int partsMinor = 0,
    int otherMinor = 0,
    String currency = '',
    List<ServicePartInput> parts = const <ServicePartInput>[],
  });

  Future<void> deleteServiceRecord(String id);

  // ── Maintenance schedules ──
  Stream<List<MaintenanceScheduleRow>> watchSchedules({String? machineId});

  Future<MaintenanceScheduleRow> createSchedule({
    required String machineId,
    required String name,
    required DateTime dueDate,
    String kind = 'once',
    int? intervalDays,
    bool notifyEnabled = true,
  });

  /// Moves a pending schedule forward (recurring → next due date; once →
  /// completed with the completion timestamp).
  Future<void> completeSchedule(String id);

  Future<void> cancelSchedule(String id);

  Future<void> reschedule(String id, {required DateTime dueDate});

  Future<void> setNotifyEnabled(String id, {required bool enabled});
}

/// One part line as the form supplies it (stock reference + quantity).
class ServicePartInput {
  const ServicePartInput({
    required this.stockItemId,
    required this.quantity,
    this.unitCostMinor,
    this.note = '',
  });

  final String stockItemId;
  final int quantity;
  final int? unitCostMinor;
  final String note;
}

class DriftMachineDoctorRepository implements MachineDoctorRepository {
  DriftMachineDoctorRepository(this._db);

  final AppDatabase _db;

  // ── Machines ──

  @override
  Stream<List<MachineRow>> watchMachines({
    String search = '',
    bool includeArchived = false,
  }) {
    final q = _db.select(_db.machines);
    if (!includeArchived) {
      q.where((Machines tbl) => tbl.archivedAt.isNull());
    }
    final String needle = search.trim();
    if (needle.isNotEmpty) {
      // Bounded LIKE with the escape character the Phase 06 repos use.
      final String pattern =
          '%${needle.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_')}%';
      q.where(
        (Machines tbl) =>
            tbl.name.like(pattern, escapeChar: r'\') |
            tbl.assetId.like(pattern, escapeChar: r'\') |
            tbl.model.like(pattern, escapeChar: r'\') |
            tbl.serialNumber.like(pattern, escapeChar: r'\') |
            tbl.location.like(pattern, escapeChar: r'\'),
      );
    }
    q.orderBy(<OrderingTerm>[OrderingTerm.asc(_db.machines.name)]);
    return q.watch();
  }

  @override
  Stream<MachineRow?> watchMachine(String id) {
    return (_db.select(_db.machines)
          ..where((Machines tbl) => tbl.id.equals(id))
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Future<MachineRow?> findById(String id) {
    return (_db.select(_db.machines)
          ..where((Machines tbl) => tbl.id.equals(id))
          ..limit(1))
        .getSingleOrNull();
  }

  @override
  Future<MachineRow?> findByAssetId(String assetId) {
    return (_db.select(_db.machines)
          ..where((Machines tbl) => tbl.assetId.equals(assetId))
          ..limit(1))
        .getSingleOrNull();
  }

  @override
  Future<MachineRow> createMachine({
    required String assetId,
    required String name,
    required String family,
    String manufacturer = '',
    String model = '',
    String serialNumber = '',
    String location = '',
    DateTime? installDate,
    int? ratedRpm,
    String ratedPower = '',
    String nameplateJson = '',
    int? defaultIntervalDays,
    String notes = '',
  }) async {
    if (await findByAssetId(assetId) != null) {
      throw DuplicateAssetIdException(assetId);
    }
    final DateTime now = DateTime.now();
    final MachineRow row = MachineRow(
      id: newUuidV4(),
      assetId: assetId,
      name: name,
      family: family,
      manufacturer: manufacturer,
      model: model,
      serialNumber: serialNumber,
      location: location,
      installDate: installDate,
      ratedRpm: ratedRpm,
      ratedPower: ratedPower,
      nameplateJson: nameplateJson,
      defaultIntervalDays: defaultIntervalDays,
      notes: notes,
      archivedAt: null,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.machines).insert(row);
    return row;
  }

  @override
  Future<void> updateMachine(
    String id, {
    required String assetId,
    required String name,
    required String family,
    String manufacturer = '',
    String model = '',
    String serialNumber = '',
    String location = '',
    DateTime? installDate,
    int? ratedRpm,
    String ratedPower = '',
    String nameplateJson = '',
    int? defaultIntervalDays,
    String notes = '',
  }) async {
    final MachineRow? existing = await findById(id);
    if (existing == null) {
      return;
    }
    if (existing.assetId != assetId && await findByAssetId(assetId) != null) {
      throw DuplicateAssetIdException(assetId);
    }
    await (_db.update(_db.machines)
          ..where((Machines tbl) => tbl.id.equals(id)))
        .write(
      MachinesCompanion(
        assetId: Value<String>(assetId),
        name: Value<String>(name),
        family: Value<String>(family),
        manufacturer: Value<String>(manufacturer),
        model: Value<String>(model),
        serialNumber: Value<String>(serialNumber),
        location: Value<String>(location),
        installDate: Value<DateTime?>(installDate),
        ratedRpm: Value<int?>(ratedRpm),
        ratedPower: Value<String>(ratedPower),
        nameplateJson: Value<String>(nameplateJson),
        defaultIntervalDays: Value<int?>(defaultIntervalDays),
        notes: Value<String>(notes),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> archiveMachine(String id) async {
    await (_db.update(_db.machines)
          ..where((Machines tbl) => tbl.id.equals(id)))
        .write(
      MachinesCompanion(
        archivedAt: Value<DateTime>(DateTime.now()),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> unarchiveMachine(String id) async {
    await (_db.update(_db.machines)
          ..where((Machines tbl) => tbl.id.equals(id)))
        .write(
      MachinesCompanion(
        archivedAt: Value<DateTime?>.absent(),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  // ── Investigations ──

  @override
  Stream<List<InvestigationRow>> watchInvestigations({String? machineId}) {
    final q =
        _db.select(_db.investigations);
    if (machineId != null) {
      q.where((Investigations tbl) => tbl.machineId.equals(machineId));
    }
    q.orderBy(<OrderingTerm>[
      OrderingTerm.desc(_db.investigations.updatedAt),
    ]);
    return q.watch();
  }

  @override
  Stream<InvestigationRow?> watchInvestigation(String id) {
    return (_db.select(_db.investigations)
          ..where((Investigations tbl) => tbl.id.equals(id))
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Future<InvestigationRow> createInvestigation({
    String? machineId,
    required String family,
    required String symptom,
    String component = '',
    String title = '',
    String answersJson = '[]',
  }) async {
    final DateTime now = DateTime.now();
    final InvestigationRow row = InvestigationRow(
      id: newUuidV4(),
      machineId: machineId,
      family: family,
      symptom: symptom,
      component: component,
      title: title,
      answersJson: answersJson,
      status: 'open',
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.investigations).insert(row);
    return row;
  }

  @override
  Future<void> saveAnswers(String id, {required String answersJson}) async {
    await (_db.update(_db.investigations)
          ..where((Investigations tbl) => tbl.id.equals(id)))
        .write(
      InvestigationsCompanion(
        answersJson: Value<String>(answersJson),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> closeInvestigation(String id) async {
    await (_db.update(_db.investigations)
          ..where((Investigations tbl) => tbl.id.equals(id)))
        .write(
      InvestigationsCompanion(
        status: Value<String>('closed'),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  // ── Inspections ──

  @override
  Stream<List<InspectionRow>> watchInspections({String? machineId}) {
    final q =
        _db.select(_db.inspections);
    if (machineId != null) {
      q.where((Inspections tbl) => tbl.machineId.equals(machineId));
    }
    q.orderBy(<OrderingTerm>[OrderingTerm.desc(_db.inspections.startedAt)]);
    return q.watch();
  }

  @override
  Stream<InspectionRow?> watchInspection(String id) {
    return (_db.select(_db.inspections)
          ..where((Inspections tbl) => tbl.id.equals(id))
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Stream<List<InspectionItemRow>> watchInspectionItems(String inspectionId) {
    final q =
        _db.select(_db.inspectionItems)
          ..where((InspectionItems tbl) => tbl.inspectionId.equals(inspectionId));
    q.orderBy(<OrderingTerm>[
      OrderingTerm.asc(_db.inspectionItems.sortOrder),
    ]);
    return q.watch();
  }

  @override
  Future<InspectionRow> startInspection({
    required String machineId,
    required String checklistKey,
    required List<String> itemKeys,
  }) async {
    final DateTime now = DateTime.now();
    final String inspectionId = newUuidV4();
    final InspectionRow row = InspectionRow(
      id: inspectionId,
      machineId: machineId,
      checklistKey: checklistKey,
      status: 'in_progress',
      startedAt: now,
      completedAt: null,
      createdAt: now,
      updatedAt: now,
    );
    await _db.transaction(() async {
      await _db.into(_db.inspections).insert(row);
      var int order = 0;
      for (final String key in itemKeys) {
        await _db.into(_db.inspectionItems).insert(
              InspectionItemRow(
                id: newUuidV4(),
                inspectionId: inspectionId,
                itemKey: key,
                outcome: 'not_inspected',
                note: '',
                attachmentId: null,
                unresolved: false,
                sortOrder: order,
              ),
            );
        order += 1;
      }
    });
    return row;
  }

  @override
  Future<void> setInspectionItem({
    required String inspectionId,
    required String itemKey,
    required String outcome,
    String note = '',
    String? attachmentId,
  }) async {
    await (_db.update(_db.inspectionItems)
          ..where((InspectionItems tbl) =>
              tbl.inspectionId.equals(inspectionId) &
              tbl.itemKey.equals(itemKey)))
        .write(
      InspectionItemsCompanion(
        outcome: Value<String>(outcome),
        note: Value<String>(note),
        attachmentId: Value<String?>(attachmentId),
        unresolved: Value<bool>(outcome == 'requires_attention'),
      ),
    );
    await (_db.update(_db.inspections)
          ..where((Inspections tbl) => tbl.id.equals(inspectionId)))
        .write(
      InspectionsCompanion(updatedAt: Value<DateTime>(DateTime.now())),
    );
  }

  @override
  Future<void> completeInspection(String inspectionId) async {
    // Explicit only: the caller confirms the run; nothing here inspects
    // item states for the user or closes an unfinished checklist.
    final DateTime now = DateTime.now();
    await (_db.update(_db.inspections)
          ..where((Inspections tbl) => tbl.id.equals(inspectionId)))
        .write(
      InspectionsCompanion(
        status: Value<String>('complete'),
        completedAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  // ── Service records ──

  @override
  Stream<List<ServiceRecordRow>> watchServiceRecords({String? machineId}) {
    final q =
        _db.select(_db.serviceRecords);
    if (machineId != null) {
      q.where((ServiceRecords tbl) => tbl.machineId.equals(machineId));
    }
    q.orderBy(<OrderingTerm>[
      OrderingTerm.desc(_db.serviceRecords.serviceDate),
    ]);
    return q.watch();
  }

  @override
  Stream<ServiceRecordRow?> watchServiceRecord(String id) {
    return (_db.select(_db.serviceRecords)
          ..where((ServiceRecords tbl) => tbl.id.equals(id))
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Stream<List<ServicePartRow>> watchServiceParts(String serviceId) {
    final q =
        _db.select(_db.serviceParts)
          ..where((ServiceParts tbl) => tbl.serviceId.equals(serviceId));
    q.orderBy(<OrderingTerm>[OrderingTerm.asc(_db.serviceParts.createdAt)]);
    return q.watch();
  }

  @override
  Future<ServiceRecordRow> createServiceRecord({
    required String machineId,
    required DateTime serviceDate,
    String serviceType = 'other',
    String reportedIssue = '',
    String workPerformed = '',
    String observations = '',
    String findings = '',
    String unresolved = '',
    DateTime? nextServiceDate,
    String? projectId,
    String technician = '',
    String notes = '',
    int labourMinor = 0,
    int partsMinor = 0,
    int otherMinor = 0,
    String currency = '',
    List<ServicePartInput> parts = const <ServicePartInput>[],
  }) async {
    final DateTime now = DateTime.now();
    final String recordId = newUuidV4();
    final ServiceRecordRow row = ServiceRecordRow(
      id: recordId,
      machineId: machineId,
      serviceDate: serviceDate,
      serviceType: serviceType,
      reportedIssue: reportedIssue,
      workPerformed: workPerformed,
      observations: observations,
      findings: findings,
      unresolved: unresolved,
      nextServiceDate: nextServiceDate,
      projectId: projectId,
      technician: technician,
      notes: notes,
      labourMinor: labourMinor,
      partsMinor: partsMinor,
      otherMinor: otherMinor,
      currency: currency,
      createdAt: now,
      updatedAt: now,
    );
    await _db.transaction(() async {
      await _db.into(_db.serviceRecords).insert(row);
      for (final ServicePartInput part in parts) {
        await _db.into(_db.serviceParts).insert(
              ServicePartRow(
                id: newUuidV4(),
                serviceId: recordId,
                stockItemId: part.stockItemId,
                quantity: part.quantity,
                unitCostMinor: part.unitCostMinor,
                note: part.note,
                createdAt: now,
              ),
            );
      }
    });
    return row;
  }

  @override
  Future<void> deleteServiceRecord(String id) async {
    await _db.transaction(() async {
      await (_db.delete(_db.serviceParts)
            ..where((ServiceParts tbl) => tbl.serviceId.equals(id)))
          .go();
      await (_db.delete(_db.serviceRecords)
            ..where((ServiceRecords tbl) => tbl.id.equals(id)))
          .go();
    });
  }

  // ── Maintenance schedules ──

  @override
  Stream<List<MaintenanceScheduleRow>> watchSchedules({String? machineId}) {
    final q =
        _db.select(_db.maintenanceSchedules);
    if (machineId != null) {
      q.where((MaintenanceSchedules tbl) => tbl.machineId.equals(machineId));
    }
    q.orderBy(<OrderingTerm>[
      OrderingTerm.asc(_db.maintenanceSchedules.dueDate),
    ]);
    return q.watch();
  }

  @override
  Future<MaintenanceScheduleRow> createSchedule({
    required String machineId,
    required String name,
    required DateTime dueDate,
    String kind = 'once',
    int? intervalDays,
    bool notifyEnabled = true,
  }) async {
    final DateTime now = DateTime.now();
    final MaintenanceScheduleRow row = MaintenanceScheduleRow(
      id: newUuidV4(),
      machineId: machineId,
      name: name,
      kind: kind,
      dueDate: dueDate,
      intervalDays: intervalDays,
      status: 'pending',
      notifyEnabled: notifyEnabled,
      lastNotifiedDate: null,
      completedAt: null,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.maintenanceSchedules).insert(row);
    return row;
  }

  @override
  Future<void> completeSchedule(String id) async {
    final MaintenanceScheduleRow? row = await (_db
            .select(_db.maintenanceSchedules)
          ..where((MaintenanceSchedules tbl) => tbl.id.equals(id))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) {
      return;
    }
    final DateTime now = DateTime.now();
    if (row.kind == 'recurring' && row.intervalDays != null) {
      // Recurring schedules move forward — never marked completed.
      await (_db.update(_db.maintenanceSchedules)
            ..where((MaintenanceSchedules tbl) => tbl.id.equals(id)))
          .write(
        MaintenanceSchedulesCompanion(
          dueDate: Value<DateTime>(
            now.add(Duration(days: row.intervalDays!)),
          ),
          lastNotifiedDate: Value<DateTime?>.absent(),
          updatedAt: Value<DateTime>(now),
        ),
      );
      return;
    }
    await (_db.update(_db.maintenanceSchedules)
          ..where((MaintenanceSchedules tbl) => tbl.id.equals(id)))
        .write(
      MaintenanceSchedulesCompanion(
        status: Value<String>('completed'),
        completedAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  @override
  Future<void> cancelSchedule(String id) async {
    final DateTime now = DateTime.now();
    await (_db.update(_db.maintenanceSchedules)
          ..where((MaintenanceSchedules tbl) => tbl.id.equals(id)))
        .write(
      MaintenanceSchedulesCompanion(
        status: Value<String>('cancelled'),
        notifyEnabled: Value<bool>(false),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  @override
  Future<void> reschedule(String id, {required DateTime dueDate}) async {
    await (_db.update(_db.maintenanceSchedules)
          ..where((MaintenanceSchedules tbl) => tbl.id.equals(id)))
        .write(
      MaintenanceSchedulesCompanion(
        dueDate: Value<DateTime>(dueDate),
        lastNotifiedDate: Value<DateTime?>.absent(),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> setNotifyEnabled(String id, {required bool enabled}) async {
    await (_db.update(_db.maintenanceSchedules)
          ..where((MaintenanceSchedules tbl) => tbl.id.equals(id)))
        .write(
      MaintenanceSchedulesCompanion(
        notifyEnabled: Value<bool>(enabled),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }
}
