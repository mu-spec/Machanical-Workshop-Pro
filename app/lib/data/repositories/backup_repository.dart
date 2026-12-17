/// The backup, restore and recovery boundary.
///
/// Everything that reads or replaces the whole database passes through here,
/// and nothing else in the app deletes projects in bulk — the same discipline as
/// `DriftSettingsRepository` being the only thing that touches `app_settings`.
///
/// ## The shape of a restore
///
/// ```
///  choose file → validate → preview → user confirms
///      → write recovery snapshot → verify snapshot
///      → replace everything in ONE transaction → report actual counts
/// ```
///
/// **No database transaction is held while the user is deciding.** Validation
/// and the preview are plain reads; the confirmation dialog does not await inside
/// a transaction. All operations go through one serial queue ([_serial]), so the
/// snapshot is taken of the data exactly as it is immediately before the
/// replacement and two overlapping restores cannot interleave.
///
/// **Failure is always a full stop before any write.** If the snapshot cannot be
/// written, or cannot be read back and parsed, the restore is abandoned and the
/// user's data is untouched. The one case where data changes and then fails is
/// the replacement transaction itself, which SQLite rolls back as a unit.
library;

import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../features/backup/domain/backup_format.dart';
import '../database/app_database.dart';
import '../database/tables.dart' show kAppSettingsRowId;
import 'backup_file_gateway.dart';

/// The name of the pre-restore recovery snapshot. Fixed: there is one recovery
/// point, always the most recent pre-restore state.
const String kRecoverySnapshotFilename = 'recovery-snapshot.mwp';

/// A summary of one backup document — used for the export confirmation, the
/// restore preview, and the recovery-snapshot availability line.
class BackupSummary {
  const BackupSummary({
    required this.createdAt,
    required this.projectCount,
    required this.liveProjectCount,
    required this.deletedProjectCount,
    required this.hasSettings,
    required this.bytes,
    this.savedPartCount = 0,
    this.savedPartsSectionPresent = true,
    this.calculationCount = 0,
    this.presetCount = 0,
    this.formulaCount = 0,
    this.materialLinkCount = 0,
    this.phase03SectionPresent = true,
    this.fabricationDesignCount = 0,
    this.phase04SectionPresent = true,
    this.cutJobCount = 0,
    this.cutPlanCount = 0,
    this.stockItemCount = 0,
    this.stockMovementCount = 0,
    this.phase05SectionPresent = true,
    this.customerCount = 0,
    this.quotationCount = 0,
    this.quoteLineCount = 0,
    this.invoiceCount = 0,
    this.serviceLinkCount = 0,
    this.phase06SectionPresent = true,
    this.machineCount = 0,
    this.investigationCount = 0,
    this.inspectionCount = 0,
    this.serviceRecordCount = 0,
    this.scheduleCount = 0,
    this.phase07SectionPresent = true,
    this.modelDocumentCount = 0,
    this.drawingDocumentCount = 0,
    this.drawingAnnotationCount = 0,
    this.nestingJobCount = 0,
    this.nestingPlanCount = 0,
    this.phase08SectionPresent = true,
    this.mechanicalAssemblyCount = 0,
    this.phase09SectionPresent = true,
  });

  final DateTime createdAt;
  final int projectCount;
  final int liveProjectCount;
  final int deletedProjectCount;
  final bool hasSettings;
  final int bytes;

  /// Saved references recorded in the file (0 for a v1 file).
  final int savedPartCount;

  /// False for a v1 file — restoring it leaves the current favourites alone
  /// rather than replacing them with nothing.
  final bool savedPartsSectionPresent;

  /// Phase 03 sections (0 for v1/v2 files).
  final int calculationCount;
  final int presetCount;
  final int formulaCount;
  final int materialLinkCount;

  /// False for a v1/v2 file — restoring it leaves the current calculation
  /// history, presets, formulas and material links untouched.
  final bool phase03SectionPresent;

  /// Phase 04 section (0 for v1/v2/v3 files).
  final int fabricationDesignCount;

  /// False for a v1/v2/v3 file — restoring it leaves the current
  /// fabrication designs untouched.
  final bool phase04SectionPresent;

  /// Phase 05 sections (0 for v1…v4 files).
  final int cutJobCount;
  final int cutPlanCount;
  final int stockItemCount;
  final int stockMovementCount;

  /// False for a v1…v4 file — restoring it leaves the current cutting
  /// jobs, plans and stock untouched.
  final bool phase05SectionPresent;

  /// Phase 06 sections (0 for v1…v5 files).
  final int customerCount;
  final int quotationCount;
  final int quoteLineCount;
  final int invoiceCount;
  final int serviceLinkCount;

  /// False for a v1…v5 file — restoring it leaves the current customers,
  /// quotations, invoices and service links untouched. Attachment rows are
  /// never part of any backup version (files never enter the archive).
  final bool phase06SectionPresent;

  /// Phase 07 sections (0 for v1…v6 files).
  final int machineCount;
  final int investigationCount;
  final int inspectionCount;
  final int serviceRecordCount;
  final int scheduleCount;

  /// False for a v1…v6 file — restoring it leaves the current machines,
  /// investigations, inspections, service records and schedules untouched.
  final bool phase07SectionPresent;

  /// Phase 08 sections (0 for v1…v7 files). Imported model / drawing
  /// FILES are never archived — only their rows travel, so a restore
  /// discloses missing files instead of hiding the records.
  final int modelDocumentCount;
  final int drawingDocumentCount;
  final int drawingAnnotationCount;
  final int nestingJobCount;
  final int nestingPlanCount;

  /// False for a v1…v7 file — restoring it leaves the current imported
  /// models, drawings, annotations and nesting history untouched.
  final bool phase08SectionPresent;

  /// Mechanical assemblies recorded in the file (0 for pre-v9 files).
  final int mechanicalAssemblyCount;

  /// False for a v1…v8 file — restoring it leaves current saved
  /// assemblies untouched.
  final bool phase09SectionPresent;
}

/// A rejected operation.
///
/// [beforeWrite] is true when nothing in the database was touched — which is
/// every failure except a rolled-back replacement.
class BackupFailure implements Exception {
  const BackupFailure(this.reason, {this.detail, this.beforeWrite = true});

  final BackupFailureReason reason;
  final String? detail;

  /// True when the user's data is provably unchanged.
  final bool beforeWrite;

  @override
  String toString() =>
      'BackupFailure(${reason.name}, beforeWrite: $beforeWrite'
      '${detail == null ? '' : ', $detail'})';
}

enum BackupFailureReason {
  /// The chosen file is not an acceptable backup. See [BackupRejection].
  invalidBackup,

  /// The recovery snapshot could not be written — storage full, provider error.
  snapshotWriteFailed,

  /// The recovery snapshot was written but did not read back as a valid backup.
  snapshotVerifyFailed,

  /// The replacement transaction failed and rolled back. Data is as it was.
  restoreWriteFailed,

  /// The file picker or file access failed. Nothing was read.
  fileAccessFailed,

  /// The current data could not be read to build a backup — for example an
  /// unreadable settings record. Nothing was written: silently omitting a record
  /// from a backup and calling the file complete would be worse than refusing.
  backupReadFailed,
}

/// A parsed and validated backup, ready to restore, with its summary attached.
class ValidatedBackup {
  const ValidatedBackup({required this.parsed, required this.summary});

  final ParsedBackup parsed;
  final BackupSummary summary;
}

/// The outcome of a successful restore — what was actually written, counted from
/// the rows that went in, not from the manifest alone.
class RestoreOutcome {
  const RestoreOutcome({
    required this.restoredProjects,
    required this.restoredLiveProjects,
    required this.restoredDeletedProjects,
    required this.restoredSettings,
    this.restoredSavedParts = 0,
    this.restoredAssociations = 0,
    this.savedPartsSectionPresent = true,
    this.restoredCalculations = 0,
    this.restoredPresets = 0,
    this.restoredFormulas = 0,
    this.restoredMaterialLinks = 0,
    this.phase03SectionPresent = true,
    this.restoredFabricationDesigns = 0,
    this.phase04SectionPresent = true,
    this.restoredCutJobs = 0,
    this.restoredCutPlans = 0,
    this.restoredStockItems = 0,
    this.restoredStockMovements = 0,
    this.phase05SectionPresent = true,
    this.restoredCustomers = 0,
    this.restoredQuotations = 0,
    this.restoredQuoteLines = 0,
    this.restoredInvoices = 0,
    this.restoredServiceLinks = 0,
    this.phase06SectionPresent = true,
    this.restoredMachines = 0,
    this.restoredInvestigations = 0,
    this.restoredInspections = 0,
    this.restoredServiceRecords = 0,
    this.restoredSchedules = 0,
    this.phase07SectionPresent = true,
    this.restoredModelDocuments = 0,
    this.restoredDrawingDocuments = 0,
    this.restoredDrawingAnnotations = 0,
    this.restoredNestingJobs = 0,
    this.restoredNestingPlans = 0,
    this.phase08SectionPresent = true,
    this.restoredMechanicalAssemblies = 0,
    this.phase09SectionPresent = true,
  });

  final int restoredProjects;
  final int restoredLiveProjects;
  final int restoredDeletedProjects;
  final bool restoredSettings;

  /// Saved references written from the file. 0 with
  /// [savedPartsSectionPresent] false means a v1 file: the user's current
  /// favourites were preserved untouched, not wiped.
  final int restoredSavedParts;
  final int restoredAssociations;
  final bool savedPartsSectionPresent;

  /// Phase 03 sections written from the file. 0 with
  /// [phase03SectionPresent] false means a v1/v2 file: the user's current
  /// history, presets, formulas and links were preserved untouched.
  final int restoredCalculations;
  final int restoredPresets;
  final int restoredFormulas;
  final int restoredMaterialLinks;
  final bool phase03SectionPresent;

  /// Phase 04 section written from the file. 0 with [phase04SectionPresent]
  /// false means a v1/v2/v3 file: the user's current fabrication designs
  /// were preserved untouched.
  final int restoredFabricationDesigns;
  final bool phase04SectionPresent;

  /// Phase 05 sections written from the file. 0 with
  /// [phase05SectionPresent] false means a v1…v4 file: the user's current
  /// cutting jobs, plans and stock were preserved untouched.
  final int restoredCutJobs;
  final int restoredCutPlans;
  final int restoredStockItems;
  final int restoredStockMovements;
  final bool phase05SectionPresent;

  /// Phase 06 sections written from the file. 0 with
  /// [phase06SectionPresent] false means a v1…v5 file: the user's current
  /// customers, quotations, invoices and links were preserved untouched.
  final int restoredCustomers;
  final int restoredQuotations;
  final int restoredQuoteLines;
  final int restoredInvoices;
  final int restoredServiceLinks;
  final bool phase06SectionPresent;

  /// Phase 07 sections written from the file. 0 with
  /// [phase07SectionPresent] false means a v1…v6 file: the user's current
  /// machines, investigations, inspections, service records and schedules
  /// were preserved untouched.
  final int restoredMachines;
  final int restoredInvestigations;
  final int restoredInspections;
  final int restoredServiceRecords;
  final int restoredSchedules;
  final bool phase07SectionPresent;

  /// Phase 08 sections written from the file. 0 with
  /// [phase08SectionPresent] false means a v1…v7 file: the user's current
  /// imported models, drawings, annotations and nesting history were
  /// preserved untouched. Files themselves are never archived — only
  /// rows travel — so a missing file on disk is disclosed by the UI
  /// rather than hidden.
  final int restoredModelDocuments;
  final int restoredDrawingDocuments;
  final int restoredDrawingAnnotations;
  final int restoredNestingJobs;
  final int restoredNestingPlans;
  final bool phase08SectionPresent;

  /// Phase 09 assembly section written from the file. 0 with
  /// [phase09SectionPresent] false means a v1…v8 file: the user's
  /// current saved assemblies were preserved untouched — historical
  /// documents never discarded for an older backup.
  final int restoredMechanicalAssemblies;
  final bool phase09SectionPresent;
}

/// Whether a verified recovery snapshot exists, and what it holds.
class RecoverySnapshotStatus {
  const RecoverySnapshotStatus({
    required this.available,
    this.summary,
  });

  final bool available;

  /// Null when [available] is false; otherwise the parsed snapshot's summary.
  final BackupSummary? summary;
}

/// Backups, restores and the pre-restore recovery snapshot.
class BackupRepository {
  BackupRepository(this._db, this._files);

  final AppDatabase _db;
  final BackupFileGateway _files;

  /// Serialises the destructive operations.
  ///
  /// Two restores started from a double tap, or a restore and a recovery at the
  /// same time, queue behind each other instead of interleaving their snapshot
  /// and replace steps. Errors do not poison the queue.
  Future<void> _serial = Future<void>.value();

  Future<T> _serialised<T>(Future<T> Function() action) {
    final Completer<T> done = Completer<T>();
    _serial = _serial.then((_) async {
      try {
        done.complete(await action());
      } on Object catch (error, stack) {
        done.completeError(error, stack);
      }
    });
    return done.future;
  }

  // ── Export ────────────────────────────────────────────────────────────────

  /// Builds a complete backup of the current data. Pure read.
  ///
  /// TD-011: an unreadable settings record is **not** quietly skipped. If the
  /// settings row cannot be read, this throws [BackupFailure] with
  /// [BackupFailureReason.backupReadFailed] and no file is produced — a backup
  /// that silently omitted the preferences would be a backup that lies about
  /// being complete, and would later "restore" the user into defaults they never
  /// chose.
  Future<({Uint8List bytes, BackupSummary summary})> buildBackup() async {
    final List<ProjectRow> rows;
    final AppSettingsRow? settings;
    final List<SavedPartRow> saved;
    final List<ProjectPartLinkRow> links;
    final List<CalculationHistoryRow> calculations;
    final List<CalcPresetRow> presets;
    final List<CustomFormulaRow> formulas;
    final List<MaterialLinkRow> materialLinks;
    final List<FabricationDesignRow> fabricationDesigns;
    final List<CutJobRow> cutJobs;
    final List<CutPlanRow> cutPlans;
    final List<StockItemRow> stockItems;
    final List<StockMovementRow> stockMovements;
    final List<CustomerRow> customers;
    final List<QuotationRow> quotations;
    final List<QuoteLineRow> quoteLines;
    final List<InvoiceRow> invoices;
    final List<ProjectServiceLinkRow> serviceLinks;
    final List<MachineRow> machines;
    final List<InvestigationRow> investigations;
    final List<InspectionRow> inspections;
    final List<InspectionItemRow> inspectionItems;
    final List<ServiceRecordRow> serviceRecords;
    final List<ServicePartRow> serviceParts;
    final List<MaintenanceScheduleRow> schedules;
    final List<ModelDocumentRow> modelDocuments;
    final List<DrawingDocumentRow> drawingDocuments;
    final List<DrawingAnnotationRow> drawingAnnotations;
    final List<NestingJobRow> nestingJobs;
    final List<NestingPlanRow> nestingPlans;
    final List<MechanicalAssemblyRow> mechanicalAssemblies;
    try {
      rows = await _db.readAllProjectsForBackup();
      settings = await _db.readSettingsRowForBackup();
      saved = await _db.readAllSavedPartsForBackup();
      links = await _db.readAllProjectPartsForBackup();
      calculations = await _db.readAllCalculationsForBackup();
      presets = await _db.readAllPresetsForBackup();
      formulas = await _db.readAllCustomFormulasForBackup();
      materialLinks = await _db.readAllMaterialLinksForBackup();
      fabricationDesigns = await _db.readAllFabricationDesignsForBackup();
      cutJobs = await _db.readAllCutJobsForBackup();
      cutPlans = await _db.readAllCutPlansForBackup();
      stockItems = await _db.readAllStockItemsForBackup();
      stockMovements = await _db.readAllStockMovementsForBackup();
      customers = await _db.readAllCustomersForBackup();
      quotations = await _db.readAllQuotationsForBackup();
      quoteLines = await _db.readAllQuoteLinesForBackup();
      invoices = await _db.readAllInvoicesForBackup();
      serviceLinks = await _db.readAllServiceLinksForBackup();
      machines = await _db.readAllMachinesForBackup();
      investigations = await _db.readAllInvestigationsForBackup();
      inspections = await _db.readAllInspectionsForBackup();
      inspectionItems = await _db.readAllInspectionItemsForBackup();
      serviceRecords = await _db.readAllServiceRecordsForBackup();
      serviceParts = await _db.readAllServicePartsForBackup();
      schedules = await _db.readAllSchedulesForBackup();
      modelDocuments = await _db.readAllModelDocumentsForBackup();
      drawingDocuments = await _db.readAllDrawingDocumentsForBackup();
      drawingAnnotations = await _db.readAllDrawingAnnotationsForBackup();
      nestingJobs = await _db.readAllNestingJobsForBackup();
      nestingPlans = await _db.readAllNestingPlansForBackup();
      mechanicalAssemblies =
          await _db.readAllMechanicalAssembliesForBackup();
    } on Object catch (e) {
      throw BackupFailure(
        BackupFailureReason.backupReadFailed,
        detail: e.toString(),
      );
    }
    final DateTime now = DateTime.now().toUtc();

    final Map<String, Object?> document = BackupFormat.build(
      projects: <BackupProject>[
        for (final ProjectRow r in rows)
          BackupProject(
            id: r.id,
            name: r.name,
            createdAt: r.createdAt,
            updatedAt: r.updatedAt,
            deletedAt: r.deletedAt,
          ),
      ],
      settings: settings == null
          ? null
          : BackupSettings(
              unitSystem: settings.unitSystem,
              onboardingCompleted: settings.onboardingCompleted,
              createdAt: settings.createdAt,
              updatedAt: settings.updatedAt,
            ),
      savedParts: <BackupSavedPart>[
        for (final SavedPartRow s in saved)
          BackupSavedPart(
            id: s.id,
            partId: s.partId,
            designation: s.designation,
            family: s.family,
            description: s.description,
            // `saved_parts` has no manufacturer column — the manufacturer is
            // inside the snapshot JSON, which round-trips byte-identical.
            note: s.note,
            catalogueVersion: s.catalogueVersion,
            snapshotJson: s.specSnapshotJson,
            createdAt: s.createdAt,
            updatedAt: s.updatedAt,
          ),
      ],
      projectParts: <BackupProjectPart>[
        for (final ProjectPartLinkRow l in links)
          BackupProjectPart(
            savedPartId: l.savedPartId,
            projectId: l.projectId,
            createdAt: l.createdAt,
          ),
      ],
      calculationHistory: <BackupCalculation>[
        for (final CalculationHistoryRow c in calculations)
          BackupCalculation(
            id: c.id,
            calculatorId: c.calculatorId,
            title: c.title,
            formulaVersion: c.formulaVersion,
            inputsJson: c.inputsJson,
            selectsJson: c.selectsJson,
            outputsJson: c.outputsJson,
            projectId: c.projectId,
            createdAt: c.createdAt,
          ),
      ],
      calcPresets: <BackupPreset>[
        for (final CalcPresetRow pr in presets)
          BackupPreset(
            id: pr.id,
            calculatorId: pr.calculatorId,
            name: pr.name,
            inputsJson: pr.inputsJson,
            selectsJson: pr.selectsJson,
            createdAt: pr.createdAt,
            updatedAt: pr.updatedAt,
          ),
      ],
      customFormulas: <BackupCustomFormula>[
        for (final CustomFormulaRow f in formulas)
          BackupCustomFormula(
            id: f.id,
            name: f.name,
            expression: f.expression,
            variablesJson: f.variablesJson,
            outputLabel: f.outputLabel,
            outputUnit: f.outputUnit,
            createdAt: f.createdAt,
            updatedAt: f.updatedAt,
          ),
      ],
      materialLinks: <BackupMaterialLink>[
        for (final MaterialLinkRow l in materialLinks)
          BackupMaterialLink(
            materialId: l.materialId,
            kind: l.kind,
            refId: l.refId,
            note: l.note,
            createdAt: l.createdAt,
          ),
      ],
      fabricationDesigns: <BackupFabricationDesign>[
        for (final FabricationDesignRow d in fabricationDesigns)
          BackupFabricationDesign(
            id: d.id,
            projectId: d.projectId,
            name: d.name,
            familyId: d.familyId,
            engineId: d.engineId,
            engineVersion: d.engineVersion,
            revision: d.revision,
            status: d.status,
            quantity: d.quantity,
            thicknessM: d.thicknessM,
            inputsJson: d.inputsJson,
            patternJson: d.patternJson,
            fingerprint: d.fingerprint,
            createdAt: d.createdAt,
            updatedAt: d.updatedAt,
          ),
      ],
      cutJobs: <BackupCutJob>[
        for (final CutJobRow j in cutJobs)
          BackupCutJob(
            id: j.id,
            name: j.name,
            mode: j.mode,
            units: j.units,
            constraintsJson: j.constraintsJson,
            piecesJson: j.piecesJson,
            stockSpecsJson: j.stockSpecsJson,
            projectId: j.projectId,
            createdAt: j.createdAt,
            updatedAt: j.updatedAt,
          ),
      ],
      cutPlans: <BackupCutPlan>[
        for (final CutPlanRow pl in cutPlans)
          BackupCutPlan(
            id: pl.id,
            cutJobId: pl.cutJobId,
            revision: pl.revision,
            name: pl.name,
            strategy: pl.strategy,
            payloadJson: pl.payloadJson,
            status: pl.status,
            stockTouched: pl.stockTouched,
            createdAt: pl.createdAt,
            updatedAt: pl.updatedAt,
          ),
      ],
      stockItems: <BackupStockItem>[
        for (final StockItemRow si in stockItems)
          BackupStockItem(
            id: si.id,
            name: si.name,
            kind: si.kind,
            materialId: si.materialId,
            widthM: si.widthM,
            heightM: si.heightM,
            lengthM: si.lengthM,
            quantity: si.quantity,
            reserved: si.reserved,
            unitCost: si.unitCost,
            currency: si.currency,
            isOffcut: si.isOffcut,
            sourceStockItemId: si.sourceStockItemId,
            sourceCutJobId: si.sourceCutJobId,
            projectId: si.projectId,
            createdAt: si.createdAt,
          ),
      ],
      stockMovements: <BackupStockMovement>[
        for (final StockMovementRow mv in stockMovements)
          BackupStockMovement(
            id: mv.id,
            stockItemId: mv.stockItemId,
            kind: mv.kind,
            deltaQty: mv.deltaQty,
            cutJobId: mv.cutJobId,
            note: mv.note,
            createdAt: mv.createdAt,
          ),
      ],
      customers: <BackupCustomer>[
        for (final CustomerRow c in customers)
          BackupCustomer(
            id: c.id,
            name: c.name,
            businessName: c.businessName,
            phone: c.phone,
            email: c.email,
            address: c.address,
            notes: c.notes,
            createdAt: c.createdAt,
            updatedAt: c.updatedAt,
            archivedAt: c.archivedAt,
          ),
      ],
      quotations: <BackupQuotation>[
        for (final QuotationRow q in quotations)
          BackupQuotation(
            id: q.id,
            projectId: q.projectId,
            customerId: q.customerId,
            groupId: q.groupId,
            supersedesId: q.supersedesId,
            number: q.number,
            revision: q.revision,
            status: q.status,
            title: q.title,
            currency: q.currency,
            taxRatePpm: q.taxRatePpm,
            discountRatePpm: q.discountRatePpm,
            overheadMinor: q.overheadMinor,
            markupPpm: q.markupPpm,
            validityDays: q.validityDays,
            terms: q.terms,
            subtotalMinor: q.subtotalMinor,
            discountMinor: q.discountMinor,
            taxMinor: q.taxMinor,
            totalMinor: q.totalMinor,
            costMinor: q.costMinor,
            sourceOutdated: q.sourceOutdated,
            issuedAt: q.issuedAt,
            customerSnapshotJson: q.customerSnapshotJson,
            workshopSnapshotJson: q.workshopSnapshotJson,
            projectSnapshotJson: q.projectSnapshotJson,
            createdAt: q.createdAt,
            updatedAt: q.updatedAt,
          ),
      ],
      quoteLines: <BackupQuoteLine>[
        for (final QuoteLineRow l in quoteLines)
          BackupQuoteLine(
            id: l.id,
            quoteId: l.quoteId,
            kind: l.kind,
            description: l.description,
            quantityMicros: l.quantityMicros,
            unit: l.unit,
            unitPriceMinor: l.unitPriceMinor,
            unitCostMinor: l.unitCostMinor,
            discountRatePpm: l.discountRatePpm,
            currency: l.currency,
            sourceKind: l.sourceKind,
            sourceRefId: l.sourceRefId,
            sourceRevision: l.sourceRevision,
            sortOrder: l.sortOrder,
            createdAt: l.createdAt,
            updatedAt: l.updatedAt,
          ),
      ],
      invoices: <BackupInvoice>[
        for (final InvoiceRow v in invoices)
          BackupInvoice(
            id: v.id,
            kind: v.kind,
            number: v.number,
            quoteId: v.quoteId,
            projectId: v.projectId,
            customerId: v.customerId,
            status: v.status,
            amountMinor: v.amountMinor,
            currency: v.currency,
            issuedDate: v.issuedDate,
            dueDate: v.dueDate,
            paidDate: v.paidDate,
            reference: v.reference,
            notes: v.notes,
            sourceQuoteSnapshotJson: v.sourceQuoteSnapshotJson,
            customerSnapshotJson: v.customerSnapshotJson,
            workshopSnapshotJson: v.workshopSnapshotJson,
            createdAt: v.createdAt,
            updatedAt: v.updatedAt,
          ),
      ],
      serviceLinks: <BackupServiceLink>[
        for (final ProjectServiceLinkRow l in serviceLinks)
          BackupServiceLink(
            id: l.id,
            projectId: l.projectId,
            kind: l.kind,
            label: l.label,
            refId: l.refId,
            createdAt: l.createdAt,
          ),
      ],
      machines: <BackupMachine>[
        for (final MachineRow m in machines)
          BackupMachine(
            id: m.id,
            assetId: m.assetId,
            name: m.name,
            family: m.family,
            manufacturer: m.manufacturer,
            model: m.model,
            serialNumber: m.serialNumber,
            location: m.location,
            installDate: m.installDate,
            ratedRpm: m.ratedRpm,
            ratedPower: m.ratedPower,
            nameplateJson: m.nameplateJson,
            defaultIntervalDays: m.defaultIntervalDays,
            notes: m.notes,
            archivedAt: m.archivedAt,
            createdAt: m.createdAt,
            updatedAt: m.updatedAt,
          ),
      ],
      investigations: <BackupInvestigation>[
        for (final InvestigationRow i in investigations)
          BackupInvestigation(
            id: i.id,
            machineId: i.machineId,
            family: i.family,
            symptom: i.symptom,
            component: i.component,
            title: i.title,
            answersJson: i.answersJson,
            status: i.status,
            createdAt: i.createdAt,
            updatedAt: i.updatedAt,
          ),
      ],
      inspections: <BackupInspection>[
        for (final InspectionRow i in inspections)
          BackupInspection(
            id: i.id,
            machineId: i.machineId,
            checklistKey: i.checklistKey,
            status: i.status,
            startedAt: i.startedAt,
            completedAt: i.completedAt,
            items: <BackupInspectionItem>[
              for (final InspectionItemRow it in inspectionItems)
                if (it.inspectionId == i.id)
                  BackupInspectionItem(
                    id: it.id,
                    itemKey: it.itemKey,
                    outcome: it.outcome,
                    note: it.note,
                    attachmentId: it.attachmentId,
                    unresolved: it.unresolved,
                    sortOrder: it.sortOrder,
                  ),
            ],
            createdAt: i.createdAt,
            updatedAt: i.updatedAt,
          ),
      ],
      serviceRecords: <BackupServiceRecord>[
        for (final ServiceRecordRow r in serviceRecords)
          BackupServiceRecord(
            id: r.id,
            machineId: r.machineId,
            serviceDate: r.serviceDate,
            serviceType: r.serviceType,
            reportedIssue: r.reportedIssue,
            workPerformed: r.workPerformed,
            observations: r.observations,
            findings: r.findings,
            unresolved: r.unresolved,
            nextServiceDate: r.nextServiceDate,
            projectId: r.projectId,
            technician: r.technician,
            notes: r.notes,
            labourMinor: r.labourMinor,
            partsMinor: r.partsMinor,
            otherMinor: r.otherMinor,
            currency: r.currency,
            parts: <BackupServicePart>[
              for (final ServicePartRow pt in serviceParts)
                if (pt.serviceId == r.id)
                  BackupServicePart(
                    id: pt.id,
                    stockItemId: pt.stockItemId,
                    quantity: pt.quantity,
                    unitCostMinor: pt.unitCostMinor,
                    note: pt.note,
                    createdAt: pt.createdAt,
                  ),
            ],
            createdAt: r.createdAt,
            updatedAt: r.updatedAt,
          ),
      ],
      schedules: <BackupMaintenanceSchedule>[
        for (final MaintenanceScheduleRow sc in schedules)
          BackupMaintenanceSchedule(
            id: sc.id,
            machineId: sc.machineId,
            name: sc.name,
            kind: sc.kind,
            dueDate: sc.dueDate,
            intervalDays: sc.intervalDays,
            status: sc.status,
            notifyEnabled: sc.notifyEnabled,
            lastNotifiedDate: sc.lastNotifiedDate,
            completedAt: sc.completedAt,
            createdAt: sc.createdAt,
            updatedAt: sc.updatedAt,
          ),
      ],
      modelDocuments: <BackupModelDocument>[
        for (final ModelDocumentRow m in modelDocuments)
          BackupModelDocument(
            id: m.id,
            projectId: m.projectId,
            name: m.name,
            family: m.family,
            sourceKind: m.sourceKind,
            filePath: m.filePath,
            originalFileName: m.originalFileName,
            licence: m.licence,
            attribution: m.attribution,
            geometryRevision: m.geometryRevision,
            triangleCount: m.triangleCount,
            byteSize: m.byteSize,
            componentCount: m.componentCount,
            technicalReviewStatus: m.technicalReviewStatus,
            lastExportPath: m.lastExportPath,
            createdAt: m.createdAt,
            updatedAt: m.updatedAt,
          ),
      ],
      drawingDocuments: <BackupDrawingDocument>[
        for (final DrawingDocumentRow d in drawingDocuments)
          BackupDrawingDocument(
            id: d.id,
            projectId: d.projectId,
            title: d.title,
            sourceKind: d.sourceKind,
            originalPath: d.originalPath,
            originalBytes: d.originalBytes,
            pageIndex: d.pageIndex,
            pageCount: d.pageCount,
            widthPt: d.widthPt,
            heightPt: d.heightPt,
            calibrationJson: d.calibrationJson,
            lastExportPath: d.lastExportPath,
            createdAt: d.createdAt,
            updatedAt: d.updatedAt,
          ),
      ],
      drawingAnnotations: <BackupDrawingAnnotation>[
        for (final DrawingAnnotationRow a in drawingAnnotations)
          BackupDrawingAnnotation(
            id: a.id,
            documentId: a.documentId,
            projectId: a.projectId,
            kind: a.kind,
            dataJson: a.dataJson,
            createdAt: a.createdAt,
            updatedAt: a.updatedAt,
          ),
      ],
      nestingJobs: <BackupNestingJob>[
        for (final NestingJobRow j in nestingJobs)
          BackupNestingJob(
            id: j.id,
            projectId: j.projectId,
            name: j.name,
            units: j.units,
            inputJson: j.inputJson,
            provenanceJson: j.provenanceJson,
            createdAt: j.createdAt,
            updatedAt: j.updatedAt,
          ),
      ],
      nestingPlans: <BackupNestingPlan>[
        for (final NestingPlanRow pl in nestingPlans)
          BackupNestingPlan(
            id: pl.id,
            jobId: pl.jobId,
            planJson: pl.planJson,
            strategy: pl.strategy,
            complete: pl.complete,
            unplacedCount: pl.unplacedCount,
            utilization: pl.utilization,
            createdAt: pl.createdAt,
          ),
      ],
      mechanicalAssemblies: <BackupMechanicalAssembly>[
        for (final MechanicalAssemblyRow m in mechanicalAssemblies)
          BackupMechanicalAssembly(
            id: m.id,
            projectId: m.projectId,
            name: m.name,
            revision: m.revision,
            documentJson: m.documentJson,
            createdAt: m.createdAt,
            updatedAt: m.updatedAt,
          ),
      ],
      createdAt: now,
    );

    final Uint8List bytes = Uint8List.fromList(
      utf8.encode(BackupFormat.encode(document)),
    );
    final int live = rows.where((ProjectRow r) => r.deletedAt == null).length;

    return (
      bytes: bytes,
      summary: BackupSummary(
        createdAt: now,
        projectCount: rows.length,
        liveProjectCount: live,
        deletedProjectCount: rows.length - live,
        hasSettings: settings != null,
        bytes: bytes.length,
        savedPartCount: saved.length,
        savedPartsSectionPresent: true,
        calculationCount: calculations.length,
        presetCount: presets.length,
        formulaCount: formulas.length,
        materialLinkCount: materialLinks.length,
        phase03SectionPresent: true,
        fabricationDesignCount: fabricationDesigns.length,
        phase04SectionPresent: true,
        cutJobCount: cutJobs.length,
        cutPlanCount: cutPlans.length,
        stockItemCount: stockItems.length,
        stockMovementCount: stockMovements.length,
        phase05SectionPresent: true,
        customerCount: customers.length,
        quotationCount: quotations.length,
        quoteLineCount: quoteLines.length,
        invoiceCount: invoices.length,
        serviceLinkCount: serviceLinks.length,
        phase06SectionPresent: true,
        machineCount: machines.length,
        investigationCount: investigations.length,
        inspectionCount: inspections.length,
        serviceRecordCount: serviceRecords.length,
        scheduleCount: schedules.length,
        phase07SectionPresent: true,
        modelDocumentCount: modelDocuments.length,
        drawingDocumentCount: drawingDocuments.length,
        drawingAnnotationCount: drawingAnnotations.length,
        nestingJobCount: nestingJobs.length,
        nestingPlanCount: nestingPlans.length,
        phase08SectionPresent: true,
        mechanicalAssemblyCount: mechanicalAssemblies.length,
        phase09SectionPresent: true,
      ),
    );
  }

  /// The suggested filename for an exported backup, from the moment it was built.
  ///
  /// UTC and digits only, so the name is valid on every filesystem the picker
  /// might write to.
  static String suggestedFilename(DateTime createdAt) {
    final DateTime t = createdAt.toUtc();
    String two(int v) => v.toString().padLeft(2, '0');
    return 'workshop-backup-${t.year}${two(t.month)}${two(t.day)}'
        '-${two(t.hour)}${two(t.minute)}${two(t.second)}'
        '.$kBackupExtension';
  }

  /// Builds a backup and asks the user where to save it.
  ///
  /// Returns the summary of what was written, or null if the user cancelled.
  Future<BackupSummary?> exportBackup() async {
    final ({Uint8List bytes, BackupSummary summary}) built = await buildBackup();
    try {
      await _files.exportBackup(
        bytes: built.bytes,
        suggestedName: suggestedFilename(built.summary.createdAt),
      );
    } on BackupFileException catch (e) {
      if (e.failure == BackupFileFailure.cancelled) return null;
      throw BackupFailure(
        BackupFailureReason.fileAccessFailed,
        detail: e.detail,
      );
    }
    return built.summary;
  }

  // ── Validation (for the preview) ──────────────────────────────────────────

  /// Validates a document without touching the database.
  ///
  /// Throws [BackupFailure] with [BackupFailureReason.invalidBackup] carrying the
  /// [BackupRejection] — the UI maps each rejection to specific wording.
  ValidatedBackup validate(Uint8List bytes) {
    final ParsedBackup parsed;
    try {
      parsed = BackupFormat.parse(bytes);
    } on BackupFormatException catch (e) {
      throw BackupFailure(
        BackupFailureReason.invalidBackup,
        detail: e.reason.name,
      );
    }
    return ValidatedBackup(
      parsed: parsed,
      summary: summarise(parsed, bytes.length),
    );
  }

  static BackupSummary summarise(ParsedBackup parsed, int byteLength) {
    final int live = parsed.projects.where((BackupProject p) => p.deletedAt == null).length;
    return BackupSummary(
      createdAt: parsed.createdAt,
      projectCount: parsed.projects.length,
      liveProjectCount: live,
      deletedProjectCount: parsed.projects.length - live,
      hasSettings: parsed.settings != null,
      bytes: byteLength,
      savedPartCount: parsed.savedPartCount,
      savedPartsSectionPresent: parsed.savedParts != null,
      calculationCount: parsed.calculationCount,
      presetCount: parsed.calcPresets?.length ?? 0,
      formulaCount: parsed.customFormulas?.length ?? 0,
      materialLinkCount: parsed.materialLinks?.length ?? 0,
      phase03SectionPresent: parsed.calculationHistory != null,
      fabricationDesignCount: parsed.fabricationDesignCount,
      phase04SectionPresent: parsed.fabricationDesigns != null,
      cutJobCount: parsed.cutJobCount,
      cutPlanCount: parsed.cutPlanCount,
      stockItemCount: parsed.stockItemCount,
      stockMovementCount: parsed.stockMovementCount,
      phase05SectionPresent: parsed.cutJobs != null,
      customerCount: parsed.customerCount,
      quotationCount: parsed.quotationCount,
      quoteLineCount: parsed.quoteLineCount,
      invoiceCount: parsed.invoiceCount,
      serviceLinkCount: parsed.serviceLinkCount,
      phase06SectionPresent: parsed.customers != null,
      machineCount: parsed.machineCount,
      investigationCount: parsed.investigationCount,
      inspectionCount: parsed.inspectionCount,
      serviceRecordCount: parsed.serviceRecordCount,
      scheduleCount: parsed.scheduleCount,
      phase07SectionPresent: parsed.machines != null,
      modelDocumentCount: parsed.modelDocumentCount,
      drawingDocumentCount: parsed.drawingDocumentCount,
      drawingAnnotationCount: parsed.drawingAnnotationCount,
      nestingJobCount: parsed.nestingJobCount,
      nestingPlanCount: parsed.nestingPlanCount,
      phase08SectionPresent: parsed.modelDocuments != null,
      mechanicalAssemblyCount: parsed.mechanicalAssemblyCount,
      phase09SectionPresent: parsed.mechanicalAssemblies != null,
    );
  }

  /// Asks the user for a file and validates it, without writing anything.
  ///
  /// Returns null when the user cancels. Throws [BackupFailure] for an
  /// unacceptable file or a file-access failure.
  Future<ValidatedBackup?> pickAndValidateBackup() async {
    final PickedBackupFile? picked;
    try {
      picked = await _files.importBackup();
    } on BackupFileException catch (e) {
      if (e.failure == BackupFileFailure.cancelled) return null;
      // A file that is simply too big is a rejection, not a provider failure.
      if (e.failure == BackupFileFailure.tooLarge) {
        throw const BackupFailure(
          BackupFailureReason.invalidBackup,
          detail: 'tooLarge',
        );
      }
      throw BackupFailure(
        BackupFailureReason.fileAccessFailed,
        detail: e.detail,
      );
    }
    if (picked == null) return null;
    return validate(picked.bytes);
  }

  /// How many live projects are there right now — what a restore would replace.
  Future<int> currentLiveProjectCount() async {
    final List<ProjectRow> rows = await _db.readAllProjectsForBackup();
    return rows.where((ProjectRow r) => r.deletedAt == null).length;
  }

  // ── Restore ───────────────────────────────────────────────────────────────

  /// Restores [backup], creating and verifying the pre-restore snapshot first.
  ///
  /// The order is fixed and each step aborts the whole thing on failure:
  ///
  /// 1. snapshot the current database;
  /// 2. write it to app-private storage;
  /// 3. read it back and parse it — it must be a valid backup;
  /// 4. replace everything in one transaction.
  ///
  /// Nothing is written to the database before step 4, and step 4 is atomic.
  Future<RestoreOutcome> restore(ValidatedBackup backup) {
    return _serialised(() async {
      final Uint8List snapshotBytes;
      try {
        snapshotBytes = (await buildBackup()).bytes;
      } on BackupFailure catch (e) {
        // The data could not be read to snapshot it — so the replacement must
        // not happen: there would be nothing to recover from.
        throw BackupFailure(
          BackupFailureReason.snapshotWriteFailed,
          detail: e.detail,
        );
      } on Object catch (e) {
        throw BackupFailure(
          BackupFailureReason.snapshotWriteFailed,
          detail: e.toString(),
        );
      }

      try {
        await _files.writeRecoverySnapshot(
          bytes: snapshotBytes,
          filename: kRecoverySnapshotFilename,
        );
      } on BackupFileException catch (e) {
        throw BackupFailure(
          BackupFailureReason.snapshotWriteFailed,
          detail: e.detail,
        );
      } on Object catch (e) {
        throw BackupFailure(
          BackupFailureReason.snapshotWriteFailed,
          detail: e.toString(),
        );
      }

      // Verify by reading the file back from storage, not by trusting the write.
      try {
        final Uint8List readBack =
            await _files.readRecoverySnapshot(kRecoverySnapshotFilename);
        if (readBack.length != snapshotBytes.length) {
          throw const BackupFailure(
            BackupFailureReason.snapshotVerifyFailed,
            detail: 'length',
          );
        }
        BackupFormat.parse(readBack);
      } on BackupFailure {
        rethrow;
      } on Object catch (e) {
        throw BackupFailure(
          BackupFailureReason.snapshotVerifyFailed,
          detail: e.toString(),
        );
      }

      return _replaceAll(backup.parsed);
    });
  }

  /// Restores the recovery snapshot itself, through the same transaction.
  Future<RestoreOutcome> recoverFromSnapshot() {
    return _serialised(() async {
      final Uint8List bytes;
      try {
        bytes = await _files.readRecoverySnapshot(kRecoverySnapshotFilename);
      } on Object catch (e) {
        throw BackupFailure(
          BackupFailureReason.fileAccessFailed,
          detail: e.toString(),
        );
      }

      final ValidatedBackup validated;
      try {
        validated = validate(bytes);
      } on BackupFailure catch (e) {
        throw BackupFailure(
          BackupFailureReason.invalidBackup,
          detail: e.detail,
        );
      }

      // Recovery does not take a snapshot of the broken state it is replacing:
      // that state is the thing being abandoned, and overwriting the only usable
      // snapshot with it would destroy the recovery point. It replaces in one
      // transaction like any other restore.
      return _replaceAll(validated.parsed);
    });
  }

  /// Whether a recovery snapshot is present, readable and valid.
  Future<RecoverySnapshotStatus> recoveryStatus() async {
    try {
      if (!await _files.hasRecoverySnapshot(kRecoverySnapshotFilename)) {
        return const RecoverySnapshotStatus(available: false);
      }
      final Uint8List bytes =
          await _files.readRecoverySnapshot(kRecoverySnapshotFilename);
      final ParsedBackup parsed = BackupFormat.parse(bytes);
      return RecoverySnapshotStatus(
        available: true,
        summary: summarise(parsed, bytes.length),
      );
    } on Object {
      return const RecoverySnapshotStatus(available: false);
    }
  }

  /// The single-transaction replacement shared by restore and recovery.
  Future<RestoreOutcome> _replaceAll(ParsedBackup backup) async {
    final List<ProjectsCompanion> projectRows = <ProjectsCompanion>[
      for (final BackupProject p in backup.projects)
        ProjectsCompanion(
          id: Value<String>(p.id),
          name: Value<String>(p.name),
          createdAt: Value<DateTime>(p.createdAt),
          updatedAt: Value<DateTime>(p.updatedAt),
          deletedAt: Value<DateTime?>(p.deletedAt),
        ),
    ];

    // Workshop profile merge: a v1…v5 file carries no profile keys
    // (workshopPresent false) → the current profile survives the restore
    // untouched. A v6 file carries them all → they replace, including an
    // explicitly cleared logo/address. Missing non-null columns fall back
    // to the current row, then the schema default — never to an invented
    // identity.
    final AppSettingsRow? currentSettings =
        backup.settings == null ? null : await _db.readSettingsRowForBackup();
    final BackupSettings? bset = backup.settings;
    final AppSettingsCompanion? settings;
    if (bset == null) {
      settings = null;
    } else if (!bset.workshopPresent) {
      settings = AppSettingsCompanion(
        id: const Value<String>(kAppSettingsRowId),
        unitSystem: Value<String>(bset.unitSystem),
        onboardingCompleted: Value<bool>(bset.onboardingCompleted),
        createdAt: Value<DateTime>(bset.createdAt),
        updatedAt: Value<DateTime>(bset.updatedAt),
        workshopName: Value<String>(currentSettings?.workshopName ?? ''),
        workshopLogoPath: Value<String?>(currentSettings?.workshopLogoPath),
        workshopAddress: Value<String?>(currentSettings?.workshopAddress),
        workshopPhone: Value<String?>(currentSettings?.workshopPhone),
        workshopEmail: Value<String?>(currentSettings?.workshopEmail),
        workshopTaxId: Value<String?>(currentSettings?.workshopTaxId),
        defaultCurrency: Value<String>(currentSettings?.defaultCurrency ?? ''),
        quotationTerms: Value<String>(currentSettings?.quotationTerms ?? ''),
        quoteValidityDays:
            Value<int>(currentSettings?.quoteValidityDays ?? 30),
        paymentInstructions:
            Value<String>(currentSettings?.paymentInstructions ?? ''),
        docQuotePrefix: Value<String>(currentSettings?.docQuotePrefix ?? 'Q'),
        docInvoicePrefix:
            Value<String>(currentSettings?.docInvoicePrefix ?? 'INV'),
        docReceiptPrefix:
            Value<String>(currentSettings?.docReceiptPrefix ?? 'RC'),
        docQuoteSeq: Value<int>(currentSettings?.docQuoteSeq ?? 0),
        docInvoiceSeq: Value<int>(currentSettings?.docInvoiceSeq ?? 0),
        docReceiptSeq: Value<int>(currentSettings?.docReceiptSeq ?? 0),
      );
    } else {
      settings = AppSettingsCompanion(
        id: const Value<String>(kAppSettingsRowId),
        unitSystem: Value<String>(bset.unitSystem),
        onboardingCompleted: Value<bool>(bset.onboardingCompleted),
        createdAt: Value<DateTime>(bset.createdAt),
        updatedAt: Value<DateTime>(bset.updatedAt),
        workshopName: Value<String>(bset.workshopName ?? ''),
        workshopLogoPath: Value<String?>(bset.workshopLogoPath),
        workshopAddress: Value<String?>(bset.workshopAddress),
        workshopPhone: Value<String?>(bset.workshopPhone),
        workshopEmail: Value<String?>(bset.workshopEmail),
        workshopTaxId: Value<String?>(bset.workshopTaxId),
        defaultCurrency: Value<String>(bset.defaultCurrency ?? ''),
        quotationTerms: Value<String>(bset.quotationTerms ?? ''),
        quoteValidityDays: Value<int>(bset.quoteValidityDays ?? 30),
        paymentInstructions: Value<String>(bset.paymentInstructions ?? ''),
        docQuotePrefix: Value<String>(bset.docQuotePrefix ?? 'Q'),
        docInvoicePrefix: Value<String>(bset.docInvoicePrefix ?? 'INV'),
        docReceiptPrefix: Value<String>(bset.docReceiptPrefix ?? 'RC'),
        docQuoteSeq: Value<int>(bset.docQuoteSeq ?? 0),
        docInvoiceSeq: Value<int>(bset.docInvoiceSeq ?? 0),
        docReceiptSeq: Value<int>(bset.docReceiptSeq ?? 0),
      );
    }

    // Phase 02 sections: null only for a v1 file — then favourites are left
    // untouched (never silently discarded). A v2 file replaces wholesale, in
    // the same transaction as everything else.
    final List<SavedPartsCompanion>? savedRows = backup.savedParts == null
        ? null
        : <SavedPartsCompanion>[
            for (final BackupSavedPart s in backup.savedParts!)
              SavedPartsCompanion(
                id: Value<String>(s.id),
                partId: Value<String>(s.partId),
                designation: Value<String>(s.designation),
                family: Value<String>(s.family),
                description: Value<String>(s.description),
                note: Value<String?>(s.note),
                catalogueVersion: Value<int>(s.catalogueVersion),
                specSnapshotJson: Value<String>(s.snapshotJson),
                createdAt: Value<DateTime>(s.createdAt),
                updatedAt: Value<DateTime>(s.updatedAt),
              ),
          ];
    final List<ProjectPartsCompanion>? linkRows =
        backup.projectParts == null
            ? null
            : <ProjectPartsCompanion>[
                for (final BackupProjectPart a in backup.projectParts!)
                  ProjectPartsCompanion(
                    savedPartId: Value<String>(a.savedPartId),
                    projectId: Value<String>(a.projectId),
                    createdAt: Value<DateTime>(a.createdAt),
                  ),
              ];

    // Phase 03 sections: null only for a v1/v2 file — then history, presets,
    // formulas and links are left untouched (never silently discarded). A v3
    // file replaces wholesale, in the same transaction as everything else.
    final List<CalculationHistoryCompanion>? calculationRows =
        backup.calculationHistory == null
            ? null
            : <CalculationHistoryCompanion>[
                for (final BackupCalculation c in backup.calculationHistory!)
                  CalculationHistoryCompanion(
                    id: Value<String>(c.id),
                    calculatorId: Value<String>(c.calculatorId),
                    title: Value<String>(c.title),
                    formulaVersion: Value<String>(c.formulaVersion),
                    inputsJson: Value<String>(c.inputsJson),
                    selectsJson: Value<String>(c.selectsJson),
                    outputsJson: Value<String>(c.outputsJson),
                    projectId: Value<String?>(c.projectId),
                    createdAt: Value<DateTime>(c.createdAt),
                  ),
              ];
    final List<CalcPresetsCompanion>? presetRows = backup.calcPresets == null
        ? null
        : <CalcPresetsCompanion>[
            for (final BackupPreset pr in backup.calcPresets!)
              CalcPresetsCompanion(
                id: Value<String>(pr.id),
                calculatorId: Value<String>(pr.calculatorId),
                name: Value<String>(pr.name),
                inputsJson: Value<String>(pr.inputsJson),
                selectsJson: Value<String>(pr.selectsJson),
                createdAt: Value<DateTime>(pr.createdAt),
                updatedAt: Value<DateTime>(pr.updatedAt),
              ),
          ];
    final List<CustomFormulasCompanion>? formulaRows =
        backup.customFormulas == null
            ? null
            : <CustomFormulasCompanion>[
                for (final BackupCustomFormula f in backup.customFormulas!)
                  CustomFormulasCompanion(
                    id: Value<String>(f.id),
                    name: Value<String>(f.name),
                    expression: Value<String>(f.expression),
                    variablesJson: Value<String>(f.variablesJson),
                    outputLabel: Value<String>(f.outputLabel),
                    outputUnit: Value<String>(f.outputUnit),
                    createdAt: Value<DateTime>(f.createdAt),
                    updatedAt: Value<DateTime>(f.updatedAt),
                  ),
              ];
    final List<MaterialLinksCompanion>? materialLinkRows =
        backup.materialLinks == null
            ? null
            : <MaterialLinksCompanion>[
                for (final BackupMaterialLink l in backup.materialLinks!)
                  MaterialLinksCompanion(
                    materialId: Value<String>(l.materialId),
                    kind: Value<String>(l.kind),
                    refId: Value<String>(l.refId),
                    note: Value<String?>(l.note),
                    createdAt: Value<DateTime>(l.createdAt),
                  ),
              ];

    final List<FabricationDesignsCompanion>? fabricationDesignRows =
        backup.fabricationDesigns == null
            ? null
            : <FabricationDesignsCompanion>[
                for (final BackupFabricationDesign d in backup.fabricationDesigns!)
                  FabricationDesignsCompanion(
                    id: Value<String>(d.id),
                    projectId: Value<String?>(d.projectId),
                    name: Value<String>(d.name),
                    familyId: Value<String>(d.familyId),
                    engineId: Value<String>(d.engineId),
                    engineVersion: Value<int>(d.engineVersion),
                    revision: Value<int>(d.revision),
                    status: Value<String>(d.status),
                    quantity: Value<int>(d.quantity),
                    thicknessM: Value<double>(d.thicknessM),
                    inputsJson: Value<String>(d.inputsJson),
                    patternJson: Value<String>(d.patternJson),
                    fingerprint: Value<String>(d.fingerprint),
                    createdAt: Value<DateTime>(d.createdAt),
                    updatedAt: Value<DateTime>(d.updatedAt),
                  ),
              ];

    final List<CutJobsCompanion>? cutJobRows = backup.cutJobs == null
        ? null
        : <CutJobsCompanion>[
            for (final BackupCutJob j in backup.cutJobs!)
              CutJobsCompanion(
                id: Value<String>(j.id),
                name: Value<String>(j.name),
                mode: Value<String>(j.mode),
                units: Value<String>(j.units),
                constraintsJson: Value<String>(j.constraintsJson),
                piecesJson: Value<String>(j.piecesJson),
                stockSpecsJson: Value<String>(j.stockSpecsJson),
                projectId: Value<String?>(j.projectId),
                createdAt: Value<DateTime>(j.createdAt),
                updatedAt: Value<DateTime>(j.updatedAt),
              ),
          ];

    final List<CutPlansCompanion>? cutPlanRows = backup.cutPlans == null
        ? null
        : <CutPlansCompanion>[
            for (final BackupCutPlan pl in backup.cutPlans!)
              CutPlansCompanion(
                id: Value<String>(pl.id),
                cutJobId: Value<String>(pl.cutJobId),
                revision: Value<int>(pl.revision),
                name: Value<String>(pl.name),
                strategy: Value<String>(pl.strategy),
                payloadJson: Value<String>(pl.payloadJson),
                status: Value<String>(pl.status),
                stockTouched: Value<bool>(pl.stockTouched),
                createdAt: Value<DateTime>(pl.createdAt),
                updatedAt: Value<DateTime>(pl.updatedAt),
              ),
          ];

    final List<StockItemsCompanion>? stockItemRows = backup.stockItems == null
        ? null
        : <StockItemsCompanion>[
            for (final BackupStockItem si in backup.stockItems!)
              StockItemsCompanion(
                id: Value<String>(si.id),
                name: Value<String>(si.name),
                kind: Value<String>(si.kind),
                materialId: Value<String>(si.materialId),
                widthM: Value<double>(si.widthM),
                heightM: Value<double>(si.heightM),
                lengthM: Value<double>(si.lengthM),
                quantity: Value<int>(si.quantity),
                reserved: Value<int>(si.reserved),
                unitCost: Value<double?>(si.unitCost),
                currency: Value<String>(si.currency),
                isOffcut: Value<bool>(si.isOffcut),
                sourceStockItemId: Value<String?>(si.sourceStockItemId),
                sourceCutJobId: Value<String?>(si.sourceCutJobId),
                projectId: Value<String?>(si.projectId),
                createdAt: Value<DateTime>(si.createdAt),
              ),
          ];

    final List<StockMovementsCompanion>? stockMovementRows =
        backup.stockMovements == null
            ? null
            : <StockMovementsCompanion>[
                for (final BackupStockMovement mv in backup.stockMovements!)
                  StockMovementsCompanion(
                    id: Value<String>(mv.id),
                    stockItemId: Value<String>(mv.stockItemId),
                    kind: Value<String>(mv.kind),
                    deltaQty: Value<int>(mv.deltaQty),
                    cutJobId: Value<String?>(mv.cutJobId),
                    note: Value<String>(mv.note),
                    createdAt: Value<DateTime>(mv.createdAt),
                  ),
              ];

    final List<CustomersCompanion>? customerRows = backup.customers == null
        ? null
        : <CustomersCompanion>[
            for (final BackupCustomer c in backup.customers!)
              CustomersCompanion(
                id: Value<String>(c.id),
                name: Value<String>(c.name),
                businessName: Value<String?>(c.businessName),
                phone: Value<String?>(c.phone),
                email: Value<String?>(c.email),
                address: Value<String?>(c.address),
                notes: Value<String>(c.notes),
                createdAt: Value<DateTime>(c.createdAt),
                updatedAt: Value<DateTime>(c.updatedAt),
                archivedAt: Value<DateTime?>(c.archivedAt),
              ),
          ];

    final List<QuotationsCompanion>? quotationRows = backup.quotations == null
        ? null
        : <QuotationsCompanion>[
            for (final BackupQuotation q in backup.quotations!)
              QuotationsCompanion(
                id: Value<String>(q.id),
                projectId: Value<String?>(q.projectId),
                customerId: Value<String?>(q.customerId),
                groupId: Value<String>(q.groupId),
                supersedesId: Value<String?>(q.supersedesId),
                number: Value<String?>(q.number),
                revision: Value<int>(q.revision),
                status: Value<String>(q.status),
                title: Value<String>(q.title),
                currency: Value<String>(q.currency),
                taxRatePpm: Value<int>(q.taxRatePpm),
                discountRatePpm: Value<int>(q.discountRatePpm),
                overheadMinor: Value<int>(q.overheadMinor),
                markupPpm: Value<int>(q.markupPpm),
                validityDays: Value<int>(q.validityDays),
                terms: Value<String>(q.terms),
                subtotalMinor: Value<int>(q.subtotalMinor),
                discountMinor: Value<int>(q.discountMinor),
                taxMinor: Value<int>(q.taxMinor),
                totalMinor: Value<int>(q.totalMinor),
                costMinor: Value<int>(q.costMinor),
                sourceOutdated: Value<bool>(q.sourceOutdated),
                issuedAt: Value<DateTime?>(q.issuedAt),
                customerSnapshotJson: Value<String?>(q.customerSnapshotJson),
                workshopSnapshotJson: Value<String?>(q.workshopSnapshotJson),
                projectSnapshotJson: Value<String?>(q.projectSnapshotJson),
                createdAt: Value<DateTime>(q.createdAt),
                updatedAt: Value<DateTime>(q.updatedAt),
              ),
          ];

    final List<QuoteLinesCompanion>? quoteLineRows = backup.quoteLines == null
        ? null
        : <QuoteLinesCompanion>[
            for (final BackupQuoteLine l in backup.quoteLines!)
              QuoteLinesCompanion(
                id: Value<String>(l.id),
                quoteId: Value<String>(l.quoteId),
                kind: Value<String>(l.kind),
                description: Value<String>(l.description),
                quantityMicros: Value<int>(l.quantityMicros),
                unit: Value<String>(l.unit),
                unitPriceMinor: Value<int>(l.unitPriceMinor),
                unitCostMinor: Value<int?>(l.unitCostMinor),
                discountRatePpm: Value<int>(l.discountRatePpm),
                currency: Value<String>(l.currency),
                sourceKind: Value<String?>(l.sourceKind),
                sourceRefId: Value<String?>(l.sourceRefId),
                sourceRevision: Value<String?>(l.sourceRevision),
                sortOrder: Value<int>(l.sortOrder),
                createdAt: Value<DateTime>(l.createdAt),
                updatedAt: Value<DateTime>(l.updatedAt),
              ),
          ];

    final List<InvoicesCompanion>? invoiceRows = backup.invoices == null
        ? null
        : <InvoicesCompanion>[
            for (final BackupInvoice v in backup.invoices!)
              InvoicesCompanion(
                id: Value<String>(v.id),
                kind: Value<String>(v.kind),
                number: Value<String>(v.number),
                quoteId: Value<String?>(v.quoteId),
                projectId: Value<String?>(v.projectId),
                customerId: Value<String?>(v.customerId),
                status: Value<String>(v.status),
                amountMinor: Value<int>(v.amountMinor),
                currency: Value<String>(v.currency),
                issuedDate: Value<DateTime>(v.issuedDate),
                dueDate: Value<DateTime?>(v.dueDate),
                paidDate: Value<DateTime?>(v.paidDate),
                reference: Value<String>(v.reference),
                notes: Value<String>(v.notes),
                sourceQuoteSnapshotJson:
                    Value<String?>(v.sourceQuoteSnapshotJson),
                customerSnapshotJson: Value<String?>(v.customerSnapshotJson),
                workshopSnapshotJson: Value<String?>(v.workshopSnapshotJson),
                createdAt: Value<DateTime>(v.createdAt),
                updatedAt: Value<DateTime>(v.updatedAt),
              ),
          ];

    final List<ProjectServiceLinksCompanion>? serviceLinkRows =
        backup.serviceLinks == null
            ? null
            : <ProjectServiceLinksCompanion>[
                for (final BackupServiceLink l in backup.serviceLinks!)
                  ProjectServiceLinksCompanion(
                    id: Value<String>(l.id),
                    projectId: Value<String>(l.projectId),
                    kind: Value<String>(l.kind),
                    label: Value<String>(l.label),
                    refId: Value<String?>(l.refId),
                    createdAt: Value<DateTime>(l.createdAt),
                  ),
              ];

    final List<MachinesCompanion>? machineRows = backup.machines == null
        ? null
        : <MachinesCompanion>[
            for (final BackupMachine m in backup.machines!)
              MachinesCompanion(
                id: Value<String>(m.id),
                assetId: Value<String>(m.assetId),
                name: Value<String>(m.name),
                family: Value<String>(m.family),
                manufacturer: Value<String>(m.manufacturer),
                model: Value<String>(m.model),
                serialNumber: Value<String>(m.serialNumber),
                location: Value<String>(m.location),
                installDate: Value<DateTime?>(m.installDate),
                ratedRpm: Value<int?>(m.ratedRpm),
                ratedPower: Value<String>(m.ratedPower),
                nameplateJson: Value<String>(m.nameplateJson),
                defaultIntervalDays: Value<int?>(m.defaultIntervalDays),
                notes: Value<String>(m.notes),
                archivedAt: Value<DateTime?>(m.archivedAt),
                createdAt: Value<DateTime>(m.createdAt),
                updatedAt: Value<DateTime>(m.updatedAt),
              ),
          ];

    final List<InvestigationsCompanion>? investigationRows =
        backup.investigations == null
            ? null
            : <InvestigationsCompanion>[
                for (final BackupInvestigation i in backup.investigations!)
                  InvestigationsCompanion(
                    id: Value<String>(i.id),
                    machineId: Value<String?>(i.machineId),
                    family: Value<String>(i.family),
                    symptom: Value<String>(i.symptom),
                    component: Value<String>(i.component),
                    title: Value<String>(i.title),
                    answersJson: Value<String>(i.answersJson),
                    status: Value<String>(i.status),
                    createdAt: Value<DateTime>(i.createdAt),
                    updatedAt: Value<DateTime>(i.updatedAt),
                  ),
              ];

    final List<InspectionsCompanion>? inspectionRows =
        backup.inspections == null
            ? null
            : <InspectionsCompanion>[
                for (final BackupInspection i in backup.inspections!)
                  InspectionsCompanion(
                    id: Value<String>(i.id),
                    machineId: Value<String>(i.machineId),
                    checklistKey: Value<String>(i.checklistKey),
                    status: Value<String>(i.status),
                    startedAt: Value<DateTime>(i.startedAt),
                    completedAt: Value<DateTime?>(i.completedAt),
                    createdAt: Value<DateTime>(i.createdAt),
                    updatedAt: Value<DateTime>(i.updatedAt),
                  ),
              ];

    final List<InspectionItemsCompanion>? inspectionItemRows =
        backup.inspections == null
            ? null
            : <InspectionItemsCompanion>[
                for (final BackupInspection i in backup.inspections!)
                  for (final BackupInspectionItem it in i.items)
                    InspectionItemsCompanion(
                      id: Value<String>(it.id),
                      inspectionId: Value<String>(i.id),
                      itemKey: Value<String>(it.itemKey),
                      outcome: Value<String>(it.outcome),
                      note: Value<String>(it.note),
                      attachmentId: Value<String?>(it.attachmentId),
                      unresolved: Value<bool>(it.unresolved),
                      sortOrder: Value<int>(it.sortOrder),
                    ),
              ];

    final List<ServiceRecordsCompanion>? serviceRecordRows =
        backup.serviceRecords == null
            ? null
            : <ServiceRecordsCompanion>[
                for (final BackupServiceRecord r in backup.serviceRecords!)
                  ServiceRecordsCompanion(
                    id: Value<String>(r.id),
                    machineId: Value<String>(r.machineId),
                    serviceDate: Value<DateTime>(r.serviceDate),
                    serviceType: Value<String>(r.serviceType),
                    reportedIssue: Value<String>(r.reportedIssue),
                    workPerformed: Value<String>(r.workPerformed),
                    observations: Value<String>(r.observations),
                    findings: Value<String>(r.findings),
                    unresolved: Value<String>(r.unresolved),
                    nextServiceDate: Value<DateTime?>(r.nextServiceDate),
                    projectId: Value<String?>(r.projectId),
                    technician: Value<String>(r.technician),
                    notes: Value<String>(r.notes),
                    labourMinor: Value<int>(r.labourMinor),
                    partsMinor: Value<int>(r.partsMinor),
                    otherMinor: Value<int>(r.otherMinor),
                    currency: Value<String>(r.currency),
                    createdAt: Value<DateTime>(r.createdAt),
                    updatedAt: Value<DateTime>(r.updatedAt),
                  ),
              ];

    final List<ServicePartsCompanion>? servicePartRows =
        backup.serviceRecords == null
            ? null
            : <ServicePartsCompanion>[
                for (final BackupServiceRecord r in backup.serviceRecords!)
                  for (final BackupServicePart pt in r.parts)
                    ServicePartsCompanion(
                      id: Value<String>(pt.id),
                      serviceId: Value<String>(r.id),
                      stockItemId: Value<String>(pt.stockItemId),
                      quantity: Value<int>(pt.quantity),
                      unitCostMinor: Value<int?>(pt.unitCostMinor),
                      note: Value<String>(pt.note),
                      createdAt: Value<DateTime>(pt.createdAt),
                    ),
              ];

    final List<MaintenanceSchedulesCompanion>? scheduleRows =
        backup.schedules == null
            ? null
            : <MaintenanceSchedulesCompanion>[
                for (final BackupMaintenanceSchedule sc in backup.schedules!)
                  MaintenanceSchedulesCompanion(
                    id: Value<String>(sc.id),
                    machineId: Value<String>(sc.machineId),
                    name: Value<String>(sc.name),
                    kind: Value<String>(sc.kind),
                    dueDate: Value<DateTime>(sc.dueDate),
                    intervalDays: Value<int?>(sc.intervalDays),
                    status: Value<String>(sc.status),
                    notifyEnabled: Value<bool>(sc.notifyEnabled),
                    lastNotifiedDate: Value<DateTime?>(sc.lastNotifiedDate),
                    completedAt: Value<DateTime?>(sc.completedAt),
                    createdAt: Value<DateTime>(sc.createdAt),
                    updatedAt: Value<DateTime>(sc.updatedAt),
                  ),
              ];

    final List<ModelDocumentsCompanion>? modelDocumentRows =
        backup.modelDocuments == null
            ? null
            : <ModelDocumentsCompanion>[
                for (final BackupModelDocument m in backup.modelDocuments!)
                  ModelDocumentsCompanion(
                    id: Value<String>(m.id),
                    projectId: Value<String?>(m.projectId),
                    name: Value<String>(m.name),
                    family: Value<String>(m.family),
                    sourceKind: Value<String>(m.sourceKind),
                    filePath: Value<String>(m.filePath),
                    originalFileName: Value<String?>(m.originalFileName),
                    licence: Value<String>(m.licence),
                    attribution: Value<String>(m.attribution),
                    geometryRevision: Value<String>(m.geometryRevision),
                    triangleCount: Value<int>(m.triangleCount),
                    byteSize: Value<int>(m.byteSize),
                    componentCount: Value<int>(m.componentCount),
                    technicalReviewStatus:
                        Value<String>(m.technicalReviewStatus),
                    lastExportPath: Value<String?>(m.lastExportPath),
                    createdAt: Value<DateTime>(m.createdAt),
                    updatedAt: Value<DateTime>(m.updatedAt),
                  ),
              ];

    final List<DrawingDocumentsCompanion>? drawingDocumentRows =
        backup.drawingDocuments == null
            ? null
            : <DrawingDocumentsCompanion>[
                for (final BackupDrawingDocument d in backup.drawingDocuments!)
                  DrawingDocumentsCompanion(
                    id: Value<String>(d.id),
                    projectId: Value<String?>(d.projectId),
                    title: Value<String>(d.title),
                    sourceKind: Value<String>(d.sourceKind),
                    originalPath: Value<String>(d.originalPath),
                    originalBytes: Value<int>(d.originalBytes),
                    pageIndex: Value<int>(d.pageIndex),
                    pageCount: Value<int>(d.pageCount),
                    widthPt: Value<double>(d.widthPt),
                    heightPt: Value<double>(d.heightPt),
                    calibrationJson: Value<String?>(d.calibrationJson),
                    lastExportPath: Value<String?>(d.lastExportPath),
                    createdAt: Value<DateTime>(d.createdAt),
                    updatedAt: Value<DateTime>(d.updatedAt),
                  ),
              ];

    final List<DrawingAnnotationsCompanion>? drawingAnnotationRows =
        backup.drawingAnnotations == null
            ? null
            : <DrawingAnnotationsCompanion>[
                for (final BackupDrawingAnnotation a
                    in backup.drawingAnnotations!)
                  DrawingAnnotationsCompanion(
                    id: Value<String>(a.id),
                    documentId: Value<String>(a.documentId),
                    projectId: Value<String?>(a.projectId),
                    kind: Value<String>(a.kind),
                    dataJson: Value<String>(a.dataJson),
                    createdAt: Value<DateTime>(a.createdAt),
                    updatedAt: Value<DateTime>(a.updatedAt),
                  ),
              ];

    final List<NestingJobsCompanion>? nestingJobRows =
        backup.nestingJobs == null
            ? null
            : <NestingJobsCompanion>[
                for (final BackupNestingJob j in backup.nestingJobs!)
                  NestingJobsCompanion(
                    id: Value<String>(j.id),
                    projectId: Value<String?>(j.projectId),
                    name: Value<String>(j.name),
                    units: Value<String>(j.units),
                    inputJson: Value<String>(j.inputJson),
                    provenanceJson: Value<String?>(j.provenanceJson),
                    createdAt: Value<DateTime>(j.createdAt),
                    updatedAt: Value<DateTime>(j.updatedAt),
                  ),
              ];

    final List<NestingPlansCompanion>? nestingPlanRows =
        backup.nestingPlans == null
            ? null
            : <NestingPlansCompanion>[
                for (final BackupNestingPlan pl in backup.nestingPlans!)
                  NestingPlansCompanion(
                    id: Value<String>(pl.id),
                    jobId: Value<String>(pl.jobId),
                    planJson: Value<String>(pl.planJson),
                    strategy: Value<String>(pl.strategy),
                    complete: Value<bool>(pl.complete),
                    unplacedCount: Value<int>(pl.unplacedCount),
                    utilization: Value<double>(pl.utilization),
                    createdAt: Value<DateTime>(pl.createdAt),
                  ),
              ];

    final List<MechanicalAssembliesCompanion>? mechanicalAssemblyRows =
        backup.mechanicalAssemblies == null
            ? null
            : <MechanicalAssembliesCompanion>[
                for (final BackupMechanicalAssembly m
                    in backup.mechanicalAssemblies!)
                  MechanicalAssembliesCompanion(
                    id: Value<String>(m.id),
                    projectId: Value<String?>(m.projectId),
                    name: Value<String>(m.name),
                    revision: Value<int>(m.revision),
                    documentJson: Value<String>(m.documentJson),
                    createdAt: Value<DateTime>(m.createdAt),
                    updatedAt: Value<DateTime>(m.updatedAt),
                  ),
              ];

    try {
      await _db.replaceAllForRestore(
        projectRows: projectRows,
        settings: settings,
        savedPartRows: savedRows,
        projectPartRows: linkRows,
        calculationRows: calculationRows,
        presetRows: presetRows,
        formulaRows: formulaRows,
        materialLinkRows: materialLinkRows,
        fabricationDesignRows: fabricationDesignRows,
        cutJobRows: cutJobRows,
        cutPlanRows: cutPlanRows,
        stockItemRows: stockItemRows,
        stockMovementRows: stockMovementRows,
        customerRows: customerRows,
        quotationRows: quotationRows,
        quoteLineRows: quoteLineRows,
        invoiceRows: invoiceRows,
        serviceLinkRows: serviceLinkRows,
        machineRows: machineRows,
        investigationRows: investigationRows,
        inspectionRows: inspectionRows,
        inspectionItemRows: inspectionItemRows,
        serviceRecordRows: serviceRecordRows,
        servicePartRows: servicePartRows,
        scheduleRows: scheduleRows,
        modelDocumentRows: modelDocumentRows,
        drawingDocumentRows: drawingDocumentRows,
        drawingAnnotationRows: drawingAnnotationRows,
        nestingJobRows: nestingJobRows,
        nestingPlanRows: nestingPlanRows,
        mechanicalAssemblyRows: mechanicalAssemblyRows,
      );
    } on Object catch (e) {
      throw BackupFailure(
        BackupFailureReason.restoreWriteFailed,
        detail: e.toString(),
        beforeWrite: false,
      );
    }

    // Count what is actually in the database now, so the confirmation reports
    // reality rather than what the file claimed.
    final List<ProjectRow> written = await _db.readAllProjectsForBackup();
    final int live = written.where((ProjectRow r) => r.deletedAt == null).length;

    return RestoreOutcome(
      restoredProjects: written.length,
      restoredLiveProjects: live,
      restoredDeletedProjects: written.length - live,
      restoredSettings: await _db.readSettingsRowForBackup() != null,
      restoredSavedParts: backup.savedParts?.length ?? 0,
      restoredAssociations: backup.projectParts?.length ?? 0,
      savedPartsSectionPresent: backup.savedParts != null,
      restoredCalculations: backup.calculationHistory?.length ?? 0,
      restoredPresets: backup.calcPresets?.length ?? 0,
      restoredFormulas: backup.customFormulas?.length ?? 0,
      restoredMaterialLinks: backup.materialLinks?.length ?? 0,
      phase03SectionPresent: backup.calculationHistory != null,
      restoredFabricationDesigns: backup.fabricationDesigns?.length ?? 0,
      phase04SectionPresent: backup.fabricationDesigns != null,
      restoredCutJobs: backup.cutJobs?.length ?? 0,
      restoredCutPlans: backup.cutPlans?.length ?? 0,
      restoredStockItems: backup.stockItems?.length ?? 0,
      restoredStockMovements: backup.stockMovements?.length ?? 0,
      phase05SectionPresent: backup.cutJobs != null,
      restoredCustomers: backup.customers?.length ?? 0,
      restoredQuotations: backup.quotations?.length ?? 0,
      restoredQuoteLines: backup.quoteLines?.length ?? 0,
      restoredInvoices: backup.invoices?.length ?? 0,
      restoredServiceLinks: backup.serviceLinks?.length ?? 0,
      phase06SectionPresent: backup.customers != null,
      restoredMachines: backup.machines?.length ?? 0,
      restoredInvestigations: backup.investigations?.length ?? 0,
      restoredInspections: backup.inspections?.length ?? 0,
      restoredServiceRecords: backup.serviceRecords?.length ?? 0,
      restoredSchedules: backup.schedules?.length ?? 0,
      phase07SectionPresent: backup.machines != null,
      restoredModelDocuments: backup.modelDocuments?.length ?? 0,
      restoredDrawingDocuments: backup.drawingDocuments?.length ?? 0,
      restoredDrawingAnnotations: backup.drawingAnnotations?.length ?? 0,
      restoredNestingJobs: backup.nestingJobs?.length ?? 0,
      restoredNestingPlans: backup.nestingPlans?.length ?? 0,
      phase08SectionPresent: backup.modelDocuments != null,
      restoredMechanicalAssemblies:
          backup.mechanicalAssemblies?.length ?? 0,
      phase09SectionPresent: backup.mechanicalAssemblies != null,
    );
  }
}
