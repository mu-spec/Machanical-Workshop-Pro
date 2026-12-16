/// The `.mwp` backup format: what a backup is, what it may contain, and what can
/// go wrong with one.
///
/// **This file is pure validation and serialisation — it touches no database and
/// no file.** Every rejection path is decided before any data is written, which
/// is what makes "a bad file cannot change your data" a property of the design
/// rather than a promise. The restore service cannot be reached with anything
/// this file has not accepted.
///
/// ## What a backup contains
///
/// Exactly the two things the app stores, and nothing else:
///
///  * **Projects** — every row, including soft-deleted ones. A deleted project is
///    still the user's record; dropping it during a backup would be data loss.
///  * **Settings** — the single `app_settings` row, or an explicit `null` when the
///    row does not exist. A backup taken before the user ever changed anything
///    has **no settings row**, and the file says so via `"settings": null` rather
///    than inventing a default to make a count line up.
///
///  * **Calculation history / presets / custom formulas / material links** —
///    the Phase 03 user data. v3 files always carry all four sections; v1 and
///    v2 files never had them, and their absence is what "leave the current
///    history alone" means on restore.
///
/// Deliberately absent: attachments, engineering artefacts, catalogue records.
/// None of them exist in the database, so a format that listed them would be
/// describing data the app cannot produce. The `contents` object is keyed so a
/// future version can add a real category without changing the shape of this
/// one.
///
/// ## What a checksum does and does not prove
///
/// The SHA-256 covers the whole payload (metadata, counts and contents) so an
/// accidental corruption — a truncated download, a bad SD card write, a text
/// editor that "fixed" a character — is detected. It does **not** make the file
/// authentic: anyone editing the file can recompute the hash. It does not encrypt
/// it, and it is not a password. The UI must not say "verified safe" or imply
/// otherwise.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The format identifier written into every backup.
const String kBackupFormat = 'mwp-backup';

/// The format version this build **writes**.
///
/// v2 (Phase 02) added the `savedParts` and `projectParts` contents sections.
/// v3 (Phase 03) adds the calculation-history, preset, custom-formula and
/// material-link sections. v4 (Phase 04) adds `fabricationDesigns`.
/// v5 (Phase 05) adds the cutting sections — `cutJobs`, `cutPlans`,
/// `stockItems` and `stockMovements` — user data that must never be
/// silently discarded. Reading still accepts v1…v4: every file ever
/// released must stay restorable, and refusing one would delete the
/// user's ability to restore their own history. Each accepted version
/// pins the exact schema it was written from: v5 files →
/// [kBackupSchemaVersion] (schema 6), v4 files → schema 5, v3 files →
/// schema 4, v2 files → schema 3, v1 files →
/// [kBackupLegacyV1SchemaVersion] (schema 2).
const int kBackupFormatVersion = 5;

/// The database schema a **version-5** backup was written from (drift
/// `schemaVersion 6`: the Phase 05 cutting tables). Version-4 files
/// record schema 5, version-3 files schema 4, version-2 files schema 3
/// and version-1 files schema 2 — see [kBackupFormatVersion].
const int kBackupSchemaVersion = 6;

/// Schema recorded in every v4 file this build still accepts.
const int kBackupLegacyV4SchemaVersion = 5;

/// Schema recorded in every v3 file this build still accepts.
const int kBackupLegacyV3SchemaVersion = 4;

/// Schema recorded in every v1 file this build still accepts.
const int kBackupLegacyV1SchemaVersion = 2;

/// Schema recorded in every v2 file this build still accepts.
const int kBackupLegacyV2SchemaVersion = 3;

/// The application identifier recorded in the file.
const String kBackupAppId = 'com.mwp.workshop';

/// The extension and MIME type the file is created with.
const String kBackupExtension = 'mwp';

/// Upper bound on the size of a backup that will be read, in bytes.
///
/// Conservative on purpose: the readable content today is a handful of project
/// rows, so 8 MB is far more than any genuine backup from this app, and small
/// enough that a wrongly-selected 2 GB video is rejected by a `stat` rather than
/// by running out of memory. The limit is checked **before** the file is read.
const int kBackupMaxBytes = 8 * 1024 * 1024;

/// Why a file was refused. Every variant maps to one honest sentence in the UI;
/// none of them may say the existing data was touched, because it never is.
enum BackupRejection {
  /// Not a readable file at all — the picker returned nothing, or the read failed.
  unreadable,

  /// Larger than [kBackupMaxBytes]. Checked before reading the file.
  tooLarge,

  /// Empty, or not valid UTF-8.
  notText,

  /// Not JSON.
  malformedJson,

  /// JSON, but not a `mwp-backup` — someone else's file, or the wrong one.
  notABackup,

  /// A format version this build does not write or read.
  unsupportedFormatVersion,

  /// Written from a database schema this build does not have.
  unsupportedSchemaVersion,

  /// A required field is missing, or has the wrong type.
  invalidStructure,

  /// Two projects with the same id. A backup cannot be a source of ambiguity
  /// about which record is which.
  duplicateProjectId,

  /// A project id is empty or otherwise unusable.
  invalidProjectId,

  /// A project name is empty or longer than the column allows.
  invalidProjectName,

  /// A timestamp is missing, unparseable, or not a plausible date.
  invalidTimestamp,

  /// Settings do not satisfy the single-row rule, or carry an unknown unit system.
  invalidSettings,

  /// The record counts disagree with the manifest.
  countMismatch,

  /// A saved part id repeats. The id is the identity of a saved reference.
  duplicateSavedId,

  /// The same project association appears twice.
  duplicateAssociation,

  /// A saved-part entry fails field validation (id, family, snapshot…).
  invalidSavedPart,

  /// A project-part association entry fails field validation.
  invalidAssociation,

  /// A calculation history id repeats.
  duplicateCalculationId,

  /// A calculation history entry fails field validation.
  invalidCalculation,

  /// A preset id repeats.
  duplicatePresetId,

  /// A preset entry fails field validation.
  invalidPreset,

  /// A custom formula id repeats.
  duplicateFormulaId,

  /// A custom formula entry fails field validation.
  invalidFormula,

  /// The same material link appears twice.
  duplicateMaterialLink,

  /// A material link entry fails field validation.
  invalidMaterialLink,

  /// The SHA-256 does not match the payload.
  checksumMismatch,

  /// A fabrication design id repeats. The id is the identity of the design.
  duplicateFabricationId,

  /// A fabrication design entry fails field validation (id, name, JSON
  /// payload caps, or a project link that points nowhere in this file).
  invalidFabricationDesign,

  /// A Phase 05 cutting entry fails field validation (ids, JSON payload
  /// caps, mode/status/kind enums, or a link — project, job, stock item —
  /// that points nowhere in this file).
  invalidCutRecord,

  /// A Phase 05 cutting id repeats. Jobs, plans, stock items and stock
  /// movements each use their id as identity; a movement id is the
  /// operation id that guarantees no double deduction.
  duplicateCutId,
}

/// A rejected file, with the enum for the UI to switch on and a developer-facing
/// detail for logs and test output.
class BackupFormatException implements Exception {
  const BackupFormatException(this.reason, [this.detail]);

  final BackupRejection reason;
  final String? detail;

  @override
  String toString() =>
      'BackupFormatException(${reason.name}${detail == null ? '' : ': $detail'})';
}

/// One project record as it exists in the backup.
///
/// Timestamps are `DateTime` and are compared at the precision drift stores —
/// whole seconds. See `technical-debt.md` TD-010: an integer date column is
/// written as epoch seconds, so a sub-second component never existed to lose.
class BackupProject {
  const BackupProject({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'deletedAt': deletedAt?.toUtc().toIso8601String(),
      };
}

/// The settings row as it exists in the backup.
///
/// [onboardingCompleted] and [unitSystem] are required; the timestamps are kept
/// because the record has them and a restore should put back what was stored.
class BackupSettings {
  const BackupSettings({
    required this.unitSystem,
    required this.onboardingCompleted,
    required this.createdAt,
    required this.updatedAt,
  });

  final String unitSystem;
  final bool onboardingCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'unitSystem': unitSystem,
        'onboardingCompleted': onboardingCompleted,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One saved reference as it exists in the backup — the full row including
/// its catalogue-version snapshot, so a restore puts back exactly what the
/// user saved even if the catalogue has since changed.
class BackupSavedPart {
  const BackupSavedPart({
    required this.id,
    required this.partId,
    required this.designation,
    required this.family,
    required this.description,
    this.manufacturer,
    this.note,
    required this.catalogueVersion,
    required this.snapshotJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String partId;
  final String designation;
  final String family;
  final String description;
  final String? manufacturer;
  final String? note;
  final int catalogueVersion;

  /// The snapshot document as stored — a JSON object string.
  final String snapshotJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'partId': partId,
        'designation': designation,
        'family': family,
        'description': description,
        'manufacturer': manufacturer,
        'note': note,
        'catalogueVersion': catalogueVersion,
        'snapshotJson': snapshotJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One saved-reference ↔ project association as it exists in the backup.
///
/// Associations ride in their own section on purpose: `project_parts` has no
/// foreign key by design (restore replaces projects wholesale), so the backup
/// is the thing that guarantees they survive a round trip.
class BackupProjectPart {
  const BackupProjectPart({
    required this.savedPartId,
    required this.projectId,
    required this.createdAt,
  });

  final String savedPartId;
  final String projectId;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'savedPartId': savedPartId,
        'projectId': projectId,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One saved calculation as it exists in the backup.
///
/// The JSON columns are stored as strings exactly as the row holds them —
/// the backup validates that each parses as a JSON object, but does not
/// re-interpret the calculator payload: the calculator layer owns that shape.
class BackupCalculation {
  const BackupCalculation({
    required this.id,
    required this.calculatorId,
    required this.title,
    required this.formulaVersion,
    required this.inputsJson,
    required this.selectsJson,
    required this.outputsJson,
    this.projectId,
    required this.createdAt,
  });

  final String id;
  final String calculatorId;
  final String title;
  final String formulaVersion;
  final String inputsJson;
  final String selectsJson;
  final String outputsJson;
  final String? projectId;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'calculatorId': calculatorId,
        'title': title,
        'formulaVersion': formulaVersion,
        'inputsJson': inputsJson,
        'selectsJson': selectsJson,
        'outputsJson': outputsJson,
        'projectId': projectId,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One calculator preset as it exists in the backup.
class BackupPreset {
  const BackupPreset({
    required this.id,
    required this.calculatorId,
    required this.name,
    required this.inputsJson,
    required this.selectsJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String calculatorId;
  final String name;
  final String inputsJson;
  final String selectsJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'calculatorId': calculatorId,
        'name': name,
        'inputsJson': inputsJson,
        'selectsJson': selectsJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One user-written custom formula as it exists in the backup.
///
/// The expression is validated only for length and JSON-ness here — the
/// sandboxed parser in the calculator layer is what decides whether it can
/// ever evaluate, and a file cannot make the parser execute code.
class BackupCustomFormula {
  const BackupCustomFormula({
    required this.id,
    required this.name,
    required this.expression,
    required this.variablesJson,
    required this.outputLabel,
    required this.outputUnit,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String expression;
  final String variablesJson;
  final String outputLabel;
  final String outputUnit;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'expression': expression,
        'variablesJson': variablesJson,
        'outputLabel': outputLabel,
        'outputUnit': outputUnit,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One material ↔ stock/project link as it exists in the backup.
class BackupMaterialLink {
  const BackupMaterialLink({
    required this.materialId,
    required this.kind,
    required this.refId,
    this.note,
    required this.createdAt,
  });

  final String materialId;
  final String kind;
  final String refId;
  final String? note;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'materialId': materialId,
        'kind': kind,
        'refId': refId,
        'note': note,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One saved fabrication design as it exists in the backup (Phase 04).
///
/// The editable form state rides in [inputsJson] (capped at 64 KB) and the
/// full Pattern DTO in [patternJson] (capped at 4 MB) — both validated as
/// JSON objects here so a corrupt column is refused as an invalid file,
/// never half-restored.
class BackupFabricationDesign {
  const BackupFabricationDesign({
    required this.id,
    required this.projectId,
    required this.name,
    required this.familyId,
    required this.engineId,
    required this.engineVersion,
    required this.revision,
    required this.status,
    required this.quantity,
    required this.thicknessM,
    required this.inputsJson,
    required this.patternJson,
    required this.fingerprint,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String name;
  final String familyId;
  final String engineId;
  final int engineVersion;
  final int revision;
  final String status;
  final int quantity;
  final double thicknessM;
  final String inputsJson;
  final String patternJson;
  final String fingerprint;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'name': name,
        'familyId': familyId,
        'engineId': engineId,
        'engineVersion': engineVersion,
        'revision': revision,
        'status': status,
        'quantity': quantity,
        'thicknessM': thicknessM,
        'inputsJson': inputsJson,
        'patternJson': patternJson,
        'fingerprint': fingerprint,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One cut job (Phase 05) as it exists in the backup.
class BackupCutJob {
  const BackupCutJob({
    required this.id,
    required this.name,
    required this.mode,
    required this.units,
    required this.constraintsJson,
    required this.piecesJson,
    required this.stockSpecsJson,
    required this.projectId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String mode;
  final String units;
  final String constraintsJson;
  final String piecesJson;
  final String stockSpecsJson;
  final String? projectId;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'mode': mode,
        'units': units,
        'constraintsJson': constraintsJson,
        'piecesJson': piecesJson,
        'stockSpecsJson': stockSpecsJson,
        'projectId': projectId,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One saved cut plan (Phase 05) as it exists in the backup.
class BackupCutPlan {
  const BackupCutPlan({
    required this.id,
    required this.cutJobId,
    required this.revision,
    required this.name,
    required this.strategy,
    required this.payloadJson,
    required this.status,
    required this.stockTouched,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String cutJobId;
  final int revision;
  final String name;
  final String strategy;
  final String payloadJson;
  final String status;
  final bool stockTouched;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'cutJobId': cutJobId,
        'revision': revision,
        'name': name,
        'strategy': strategy,
        'payloadJson': payloadJson,
        'status': status,
        'stockTouched': stockTouched,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One stock item (sheet, bar or reusable offcut) — Phase 05.
class BackupStockItem {
  const BackupStockItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.materialId,
    required this.widthM,
    required this.heightM,
    required this.lengthM,
    required this.quantity,
    required this.reserved,
    required this.unitCost,
    required this.currency,
    required this.isOffcut,
    required this.sourceStockItemId,
    required this.sourceCutJobId,
    required this.projectId,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String kind;
  final String materialId;
  final double widthM;
  final double heightM;
  final double lengthM;
  final int quantity;
  final int reserved;
  final double? unitCost;
  final String currency;
  final bool isOffcut;
  final String? sourceStockItemId;
  final String? sourceCutJobId;
  final String? projectId;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'kind': kind,
        'materialId': materialId,
        'widthM': widthM,
        'heightM': heightM,
        'lengthM': lengthM,
        'quantity': quantity,
        'reserved': reserved,
        'unitCost': unitCost,
        'currency': currency,
        'isOffcut': isOffcut,
        'sourceStockItemId': sourceStockItemId,
        'sourceCutJobId': sourceCutJobId,
        'projectId': projectId,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One stock movement (the operation log) — Phase 05. The id is the
/// operation id that makes retries safe.
class BackupStockMovement {
  const BackupStockMovement({
    required this.id,
    required this.stockItemId,
    required this.kind,
    required this.deltaQty,
    required this.cutJobId,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String stockItemId;
  final String kind;
  final int deltaQty;
  final String? cutJobId;
  final String note;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'stockItemId': stockItemId,
        'kind': kind,
        'deltaQty': deltaQty,
        'cutJobId': cutJobId,
        'note': note,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// A fully validated backup. Constructing one is only possible through
/// [BackupFormat.parse], so holding one means the file passed every check.
class ParsedBackup {
  const ParsedBackup({
    required this.createdAt,
    required this.projects,
    required this.settings,
    this.savedParts,
    this.projectParts,
    this.calculationHistory,
    this.calcPresets,
    this.customFormulas,
    this.materialLinks,
    this.fabricationDesigns,
    this.cutJobs,
    this.cutPlans,
    this.stockItems,
    this.stockMovements,
  });

  final DateTime createdAt;
  final List<BackupProject> projects;

  /// Null when the backup contains no settings row — which is a real and
  /// common state: a fresh install that never changed a preference has none.
  final BackupSettings? settings;

  /// Saved references, or **null when the file is a v1 backup** that predates
  /// the section. Null is meaningfully different from empty: null tells the
  /// restore to leave the user's current favourites untouched (never silently
  /// discard them), while an empty list means the file genuinely recorded
  /// "nothing saved" and replaces with nothing.
  final List<BackupSavedPart>? savedParts;

  /// Project associations of saved references — same null vs empty rule as
  /// [savedParts].
  final List<BackupProjectPart>? projectParts;

  /// Phase 03 sections — null when the file is a v1 or v2 backup that
  /// predates them (same null-vs-empty rule as [savedParts]: null leaves the
  /// user's current history/presets/formulas/links untouched; an empty list
  /// means the file genuinely recorded "nothing" and replaces with nothing).
  final List<BackupCalculation>? calculationHistory;
  final List<BackupPreset>? calcPresets;
  final List<BackupCustomFormula>? customFormulas;
  final List<BackupMaterialLink>? materialLinks;

  /// Phase 04 section — null when the file is a v1/v2/v3 backup that
  /// predates it (same null-vs-empty rule as [savedParts]: null leaves the
  /// user's current fabrication designs untouched; an empty list means the
  /// file genuinely recorded "none saved").
  final List<BackupFabricationDesign>? fabricationDesigns;

  /// Phase 05 sections — null when the file is a v1…v4 backup that
  /// predates them (same null-vs-empty rule as [savedParts]: null leaves
  /// the user's current jobs, plans and stock untouched; an empty list
  /// means the file genuinely recorded "none" and replaces with nothing).
  final List<BackupCutJob>? cutJobs;
  final List<BackupCutPlan>? cutPlans;
  final List<BackupStockItem>? stockItems;
  final List<BackupStockMovement>? stockMovements;

  int get liveProjectCount =>
      projects.where((BackupProject p) => p.deletedAt == null).length;

  int get deletedProjectCount =>
      projects.where((BackupProject p) => p.deletedAt != null).length;

  int get savedPartCount => savedParts?.length ?? 0;
  int get calculationCount => calculationHistory?.length ?? 0;
  int get fabricationDesignCount => fabricationDesigns?.length ?? 0;
  int get cutJobCount => cutJobs?.length ?? 0;
  int get cutPlanCount => cutPlans?.length ?? 0;
  int get stockItemCount => stockItems?.length ?? 0;
  int get stockMovementCount => stockMovements?.length ?? 0;
}

/// Canonical JSON, hashing and parsing for `.mwp` files.
abstract final class BackupFormat {
  // ── writing ───────────────────────────────────────────────────────────────

  /// Builds the complete backup document for [projects] and [settings].
  ///
  /// The returned map is what gets encoded to a file. Its key order is fixed by
  /// [canonicalJson] at encode time, so the map's own literal order is not what
  /// makes the checksum stable.
  static Map<String, Object?> build({
    required List<BackupProject> projects,
    required BackupSettings? settings,
    required DateTime createdAt,
    List<BackupSavedPart> savedParts = const <BackupSavedPart>[],
    List<BackupProjectPart> projectParts = const <BackupProjectPart>[],
    List<BackupCalculation> calculationHistory = const <BackupCalculation>[],
    List<BackupPreset> calcPresets = const <BackupPreset>[],
    List<BackupCustomFormula> customFormulas = const <BackupCustomFormula>[],
    List<BackupMaterialLink> materialLinks = const <BackupMaterialLink>[],
    List<BackupFabricationDesign> fabricationDesigns =
        const <BackupFabricationDesign>[],
    List<BackupCutJob> cutJobs = const <BackupCutJob>[],
    List<BackupCutPlan> cutPlans = const <BackupCutPlan>[],
    List<BackupStockItem> stockItems = const <BackupStockItem>[],
    List<BackupStockMovement> stockMovements =
        const <BackupStockMovement>[],
    String appVersion = kBackupAppId,
  }) {
    final Map<String, Object?> contents = <String, Object?>{
      // Sorted by id so the file and therefore the checksum are deterministic
      // regardless of the order rows came back from SQLite.
      'projects': (projects.toList()
            ..sort((BackupProject a, BackupProject b) => a.id.compareTo(b.id)))
          .map((BackupProject p) => p.toJson())
          .toList(),
      'settings': settings?.toJson(),
      // Phase 02 user data. Sorted by id for the same determinism reason.
      // Both sections are always written by this build — v1 files simply
      // never had them, and their absence is what "leave favourites alone"
      // means on restore.
      'savedParts': (savedParts.toList()
            ..sort((BackupSavedPart a, BackupSavedPart b) =>
                a.id.compareTo(b.id)))
          .map((BackupSavedPart s) => s.toJson())
          .toList(),
      'projectParts': (projectParts.toList()
            ..sort((BackupProjectPart a, BackupProjectPart b) =>
                a.savedPartId.compareTo(b.savedPartId) != 0
                    ? a.savedPartId.compareTo(b.savedPartId)
                    : a.projectId.compareTo(b.projectId)))
          .map((BackupProjectPart a) => a.toJson())
          .toList(),
      // Phase 03 user data. Sorted by id (links by their composite key) for
      // the same determinism reason as every section above.
      'calculationHistory': (calculationHistory.toList()
            ..sort((BackupCalculation a, BackupCalculation b) =>
                a.id.compareTo(b.id)))
          .map((BackupCalculation c) => c.toJson())
          .toList(),
      'calcPresets': (calcPresets.toList()
            ..sort((BackupPreset a, BackupPreset b) => a.id.compareTo(b.id)))
          .map((BackupPreset c) => c.toJson())
          .toList(),
      'customFormulas': (customFormulas.toList()
            ..sort((BackupCustomFormula a, BackupCustomFormula b) =>
                a.id.compareTo(b.id)))
          .map((BackupCustomFormula c) => c.toJson())
          .toList(),
      'materialLinks': (materialLinks.toList()
            ..sort((BackupMaterialLink a, BackupMaterialLink b) =>
                a.materialId.compareTo(b.materialId) != 0
                    ? a.materialId.compareTo(b.materialId)
                    : a.kind.compareTo(b.kind) != 0
                        ? a.kind.compareTo(b.kind)
                        : a.refId.compareTo(b.refId)))
          .map((BackupMaterialLink l) => l.toJson())
          .toList(),
      // Phase 04 user data. Sorted by id for the same determinism reason.
      'fabricationDesigns': (fabricationDesigns.toList()
            ..sort((BackupFabricationDesign a, BackupFabricationDesign b) =>
                a.id.compareTo(b.id)))
          .map((BackupFabricationDesign d) => d.toJson())
          .toList(),
      // Phase 05 user data. Sorted by id (movements by operation id) for
      // the same determinism reason as every section above.
      'cutJobs': (cutJobs.toList()
            ..sort((BackupCutJob a, BackupCutJob b) => a.id.compareTo(b.id)))
          .map((BackupCutJob j) => j.toJson())
          .toList(),
      'cutPlans': (cutPlans.toList()
            ..sort((BackupCutPlan a, BackupCutPlan b) => a.id.compareTo(b.id)))
          .map((BackupCutPlan pl) => pl.toJson())
          .toList(),
      'stockItems': (stockItems.toList()
            ..sort((BackupStockItem a, BackupStockItem b) =>
                a.id.compareTo(b.id)))
          .map((BackupStockItem si) => si.toJson())
          .toList(),
      'stockMovements': (stockMovements.toList()
            ..sort((BackupStockMovement a, BackupStockMovement b) =>
                a.id.compareTo(b.id)))
          .map((BackupStockMovement m) => m.toJson())
          .toList(),
    };

    final Map<String, Object?> unsigned = <String, Object?>{
      'format': kBackupFormat,
      'formatVersion': kBackupFormatVersion,
      'schemaVersion': kBackupSchemaVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'appId': appVersion,
      'manifest': <String, Object?>{
        'projectCount': projects.length,
        'liveProjectCount':
            projects.where((BackupProject p) => p.deletedAt == null).length,
        'deletedProjectCount':
            projects.where((BackupProject p) => p.deletedAt != null).length,
        // 1 or 0, never guessed: an absent settings row is recorded as absent.
        'settingsRecords': settings == null ? 0 : 1,
        'savedPartCount': savedParts.length,
        'associationCount': projectParts.length,
        'calculationCount': calculationHistory.length,
        'presetCount': calcPresets.length,
        'formulaCount': customFormulas.length,
        'materialLinkCount': materialLinks.length,
        'fabricationDesignCount': fabricationDesigns.length,
        'cutJobCount': cutJobs.length,
        'cutPlanCount': cutPlans.length,
        'stockItemCount': stockItems.length,
        'stockMovementCount': stockMovements.length,
      },
      'contents': contents,
    };

    return <String, Object?>{
      ...unsigned,
      'checksum': _checksumFor(unsigned),
    };
  }

  /// Encodes [build]'s result to the canonical UTF-8 text written to the file.
  static String encode(Map<String, Object?> document) =>
      canonicalJson(document);

  // ── canonical serialisation ───────────────────────────────────────────────

  /// Deterministic JSON: object keys sorted lexicographically, no whitespace.
  ///
  /// Both the checksum and the file bytes go through this. If it were not
  /// deterministic, the same data could produce two different checksums and
  /// every verification would be a coin toss — which is the classic way a
  /// home-grown integrity check silently stops checking anything.
  static String canonicalJson(Object? value) {
    final StringBuffer out = StringBuffer();
    _writeCanonical(value, out);
    return out.toString();
  }

  static void _writeCanonical(Object? value, StringBuffer out) {
    if (value == null) {
      out.write('null');
    } else if (value is bool || value is num) {
      out.write(value);
    } else if (value is String) {
      // jsonEncode handles escaping exactly as the decoder expects.
      out.write(jsonEncode(value));
    } else if (value is List) {
      out.write('[');
      for (int i = 0; i < value.length; i++) {
        if (i > 0) out.write(',');
        _writeCanonical(value[i], out);
      }
      out.write(']');
    } else if (value is Map) {
      final List<String> keys =
          value.keys.map((Object? k) => k.toString()).toList()..sort();
      out.write('{');
      for (int i = 0; i < keys.length; i++) {
        if (i > 0) out.write(',');
        out.write(jsonEncode(keys[i]));
        out.write(':');
        _writeCanonical(value[keys[i]], out);
      }
      out.write('}');
    } else {
      throw ArgumentError.value(value, 'value', 'not JSON-encodable');
    }
  }

  /// SHA-256 of the canonical form of [document] with `checksum` removed.
  ///
  /// Everything else is covered, including the format metadata and the counts:
  /// changing a recorded `schemaVersion` is as much a corruption as changing a
  /// project name.
  static String _checksumFor(Map<String, Object?> document) {
    final Map<String, Object?> unsigned = Map<String, Object?>.from(document)
      ..remove('checksum');
    final List<int> bytes = utf8.encode(canonicalJson(unsigned));
    return sha256.convert(bytes).toString();
  }

  // ── reading ───────────────────────────────────────────────────────────────

  /// Reads and fully validates a backup file's bytes.
  ///
  /// Order matters and is deliberate: cheap rejections first, anything that
  /// could allocate on untrusted input last. [bytes] is checked for size before
  /// anything else, so this is safe to call on a wrongly-picked file.
  static ParsedBackup parse(Uint8List bytes) {
    if (bytes.length > kBackupMaxBytes) {
      throw const BackupFormatException(BackupRejection.tooLarge);
    }
    if (bytes.isEmpty) {
      throw const BackupFormatException(BackupRejection.notText, 'empty file');
    }

    final String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupRejection.notText, e.message);
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (e) {
      throw BackupFormatException(BackupRejection.malformedJson, e.message);
    }

    if (decoded is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.notABackup,
        'top level is not an object',
      );
    }
    return parseDocument(decoded);
  }

  /// Validates an already-decoded document. Used by [parse] and by tests that
  /// want to perturb one field without re-encoding.
  static ParsedBackup parseDocument(Map<String, Object?> doc) {
    // ── identity and version, before trusting any shape ──────────────────────
    if (doc['format'] != kBackupFormat) {
      throw BackupFormatException(
        BackupRejection.notABackup,
        'format is ${doc['format']}',
      );
    }

    final Object? formatVersion = doc['formatVersion'];
    if (formatVersion is! int) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'formatVersion is not an integer',
      );
    }
    // Exactly the released versions: v1 (schema 2), v2 (schema 3),
    // v3 (schema 4), v4 (schema 5) and v5 (schema 6). A version from
    // the future is refused rather than half-read.
    if (formatVersion != kBackupFormatVersion &&
        formatVersion != 1 &&
        formatVersion != 2 &&
        formatVersion != 3 &&
        formatVersion != 4) {
      throw BackupFormatException(
        BackupRejection.unsupportedFormatVersion,
        'formatVersion $formatVersion',
      );
    }

    final Object? schemaVersion = doc['schemaVersion'];
    if (schemaVersion is! int) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'schemaVersion is not an integer',
      );
    }
    final int expectedSchema = formatVersion == 1
        ? kBackupLegacyV1SchemaVersion
        : formatVersion == 2
            ? kBackupLegacyV2SchemaVersion
            : formatVersion == 3
                ? kBackupLegacyV3SchemaVersion
                : formatVersion == 4
                    ? kBackupLegacyV4SchemaVersion
                    : kBackupSchemaVersion;
    if (schemaVersion != expectedSchema) {
      throw BackupFormatException(
        BackupRejection.unsupportedSchemaVersion,
        'schemaVersion $schemaVersion for formatVersion $formatVersion',
      );
    }

    final String? appId = _optionalString(doc, 'appId');
    if (appId != kBackupAppId) {
      throw BackupFormatException(
        BackupRejection.notABackup,
        'appId is $appId',
      );
    }

    final DateTime createdAt = _requireTimestamp(doc['createdAt'], 'createdAt');

    // ── the checksum, before the contents are interpreted ────────────────────
    // A file whose hash is wrong is not parsed further: there is no value in
    // reporting "your project name looks odd" about bytes that are corrupt.
    final Object? checksum = doc['checksum'];
    if (checksum is! String || checksum.length != 64) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'checksum is missing or malformed',
      );
    }
    final String expected = _checksumFor(doc);
    if (checksum.toLowerCase() != expected) {
      throw const BackupFormatException(BackupRejection.checksumMismatch);
    }

    // ── manifest ─────────────────────────────────────────────────────────────
    final Object? manifestRaw = doc['manifest'];
    if (manifestRaw is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'manifest is missing',
      );
    }
    final int? projectCount = _optionalInt(manifestRaw, 'projectCount');
    final int? settingsRecords = _optionalInt(manifestRaw, 'settingsRecords');
    if (projectCount == null || settingsRecords == null) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'manifest counts missing',
      );
    }
    // Phase 02 counts are optional only because v1 files never had them.
    final int? savedPartCount = _optionalInt(manifestRaw, 'savedPartCount');
    final int? associationCount = _optionalInt(manifestRaw, 'associationCount');
    // Phase 03 counts are optional only because v1/v2 files never had them.
    final int? calculationCount = _optionalInt(manifestRaw, 'calculationCount');
    final int? presetCount = _optionalInt(manifestRaw, 'presetCount');
    final int? formulaCount = _optionalInt(manifestRaw, 'formulaCount');
    final int? materialLinkCount = _optionalInt(manifestRaw, 'materialLinkCount');
    // Phase 04 count is optional only because v1/v2/v3 files never had it.
    final int? fabricationDesignCount =
        _optionalInt(manifestRaw, 'fabricationDesignCount');
    // Phase 05 counts are optional only because v1…v4 files never had them.
    final int? cutJobCount = _optionalInt(manifestRaw, 'cutJobCount');
    final int? cutPlanCount = _optionalInt(manifestRaw, 'cutPlanCount');
    final int? stockItemCount = _optionalInt(manifestRaw, 'stockItemCount');
    final int? stockMovementCount =
        _optionalInt(manifestRaw, 'stockMovementCount');
    // A count for sections this file version cannot carry is a lie about the
    // file's own shape: a v1 manifest may not claim Phase 02 sections, and a
    // v1/v2 manifest may not claim Phase 03 sections. Refused as a count
    // mismatch (the claimed sections were found to be zero).
    if (formatVersion == 1 &&
        (savedPartCount != null || associationCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1 manifest claims Phase 02 sections',
      );
    }
    if (formatVersion < 3 &&
        (calculationCount != null ||
            presetCount != null ||
            formulaCount != null ||
            materialLinkCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1/v2 manifest claims Phase 03 sections',
      );
    }
    if (formatVersion < 4 && fabricationDesignCount != null) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1/v2/v3 manifest claims the Phase 04 section',
      );
    }
    if (formatVersion < 5 &&
        (cutJobCount != null ||
            cutPlanCount != null ||
            stockItemCount != null ||
            stockMovementCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1…v4 manifest claims the Phase 05 sections',
      );
    }

    // ── contents ─────────────────────────────────────────────────────────────
    final Object? contentsRaw = doc['contents'];
    if (contentsRaw is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'contents is missing',
      );
    }

    // Sections a file version cannot carry must be absent, not merely
    // ignored: a genuine v1 file never had Phase 02 sections, and a genuine
    // v1/v2 file never had Phase 03 sections. Presence means the file was
    // hand-assembled from parts of different builds.
    if (formatVersion == 1 &&
        (contentsRaw.containsKey('savedParts') ||
            contentsRaw.containsKey('projectParts'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1 contents carry Phase 02 sections',
      );
    }
    if (formatVersion < 3 &&
        (contentsRaw.containsKey('calculationHistory') ||
            contentsRaw.containsKey('calcPresets') ||
            contentsRaw.containsKey('customFormulas') ||
            contentsRaw.containsKey('materialLinks'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1/v2 contents carry Phase 03 sections',
      );
    }
    if (formatVersion < 4 &&
        contentsRaw.containsKey('fabricationDesigns')) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1/v2/v3 contents carry the Phase 04 section',
      );
    }
    if (formatVersion < 5 &&
        (contentsRaw.containsKey('cutJobs') ||
            contentsRaw.containsKey('cutPlans') ||
            contentsRaw.containsKey('stockItems') ||
            contentsRaw.containsKey('stockMovements'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1…v4 contents carry the Phase 05 sections',
      );
    }

    final Object? projectsRaw = contentsRaw['projects'];
    if (projectsRaw is! List) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'contents.projects is not a list',
      );
    }

    final List<BackupProject> projects = <BackupProject>[];
    final Set<String> seenIds = <String>{};
    for (final Object? entry in projectsRaw) {
      if (entry is! Map<String, Object?>) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'a project entry is not an object',
        );
      }
      final BackupProject project = _parseProject(entry);
      // A duplicate id would make the restore ambiguous about which record wins.
      if (!seenIds.add(project.id)) {
        throw BackupFormatException(
          BackupRejection.duplicateProjectId,
          project.id,
        );
      }
      projects.add(project);
    }

    final Object? settingsRaw = contentsRaw['settings'];
    BackupSettings? settings;
    if (settingsRaw != null) {
      if (settingsRaw is! Map<String, Object?>) {
        throw const BackupFormatException(
          BackupRejection.invalidSettings,
          'contents.settings is not an object or null',
        );
      }
      settings = _parseSettings(settingsRaw);
    }

    // ── Phase 02 sections ────────────────────────────────────────────────────
    // Only v2 files carry the saved-part / association sections. A v1 file is
    // left null on both — never parsed, never written — which is how "a
    // Phase 01 backup must not silently discard favourites" is implemented.
    List<BackupSavedPart>? savedParts;
    List<BackupProjectPart>? projectParts;
    if (formatVersion >= 2) {
      final Object? savedRaw = contentsRaw['savedParts'];
      final Object? assocRaw = contentsRaw['projectParts'];
      if (savedRaw == null || assocRaw == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'contents.savedParts and contents.projectParts are required from v2 on',
        );
      }
      if (savedRaw is! List || assocRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'contents.savedParts and contents.projectParts must be lists',
        );
      }

      savedParts = <BackupSavedPart>[];
      final Set<String> savedIds = <String>{};
      for (final Object? entry in savedRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a saved part entry is not an object',
          );
        }
        final BackupSavedPart s = _parseSavedPart(entry);
        if (!savedIds.add(s.id)) {
          throw BackupFormatException(
            BackupRejection.duplicateSavedId,
            s.id,
          );
        }
        savedParts.add(s);
      }

      projectParts = <BackupProjectPart>[];
      final Set<String> assocPairs = <String>{};
      final Set<String> savedIdSet = savedIds;
      final Set<String> projectIdSet = seenIds;
      for (final Object? entry in assocRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a project-part entry is not an object',
          );
        }
        final BackupProjectPart a = _parseAssociation(entry);
        final String pair = '${a.savedPartId}|${a.projectId}';
        if (!assocPairs.add(pair)) {
          throw BackupFormatException(
            BackupRejection.duplicateAssociation,
            pair,
          );
        }
        // An association that points nowhere is a lie; refuse the file.
        if (!savedIdSet.contains(a.savedPartId)) {
          throw BackupFormatException(
            BackupRejection.invalidAssociation,
            'unknown saved part "${a.savedPartId}"',
          );
        }
        if (!projectIdSet.contains(a.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidAssociation,
            'unknown project "${a.projectId}"',
          );
        }
        projectParts.add(a);
      }
    }

    // ── Phase 03 sections ─────────────────────────────────────────────
    // Only v3 files carry them. v1 and v2 files are left null on all four —
    // never parsed, never written — which is how "an older backup must not
    // silently discard calculation history" is implemented.
    List<BackupCalculation>? calculationHistory;
    List<BackupPreset>? calcPresets;
    List<BackupCustomFormula>? customFormulas;
    List<BackupMaterialLink>? materialLinks;
    if (formatVersion >= 3) {
      final Object? calcRaw = contentsRaw['calculationHistory'];
      final Object? presetRaw = contentsRaw['calcPresets'];
      final Object? formulaRaw = contentsRaw['customFormulas'];
      final Object? linkRaw = contentsRaw['materialLinks'];
      if (calcRaw == null ||
          presetRaw == null ||
          formulaRaw == null ||
          linkRaw == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the four Phase 03 sections are required in v3',
        );
      }
      if (calcRaw is! List ||
          presetRaw is! List ||
          formulaRaw is! List ||
          linkRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'Phase 03 sections must be lists',
        );
      }

      calculationHistory = <BackupCalculation>[];
      final Set<String> calcIds = <String>{};
      for (final Object? entry in calcRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a calculation entry is not an object',
          );
        }
        final BackupCalculation c = _parseCalculation(entry);
        if (!calcIds.add(c.id)) {
          throw BackupFormatException(
            BackupRejection.duplicateCalculationId,
            c.id,
          );
        }
        // Exported-to-project must point at a project in this file — the same
        // rule as associations: a link that points nowhere is a lie.
        if (c.projectId != null && !seenIds.contains(c.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidCalculation,
            'unknown project "${c.projectId}"',
          );
        }
        calculationHistory.add(c);
      }

      calcPresets = <BackupPreset>[];
      final Set<String> presetIds = <String>{};
      for (final Object? entry in presetRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a preset entry is not an object',
          );
        }
        final BackupPreset pr = _parsePreset(entry);
        if (!presetIds.add(pr.id)) {
          throw BackupFormatException(BackupRejection.duplicatePresetId, pr.id);
        }
        calcPresets.add(pr);
      }

      customFormulas = <BackupCustomFormula>[];
      final Set<String> formulaIds = <String>{};
      for (final Object? entry in formulaRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a formula entry is not an object',
          );
        }
        final BackupCustomFormula f = _parseCustomFormula(entry);
        if (!formulaIds.add(f.id)) {
          throw BackupFormatException(BackupRejection.duplicateFormulaId, f.id);
        }
        customFormulas.add(f);
      }

      materialLinks = <BackupMaterialLink>[];
      final Set<String> linkKeys = <String>{};
      for (final Object? entry in linkRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a material link entry is not an object',
          );
        }
        final BackupMaterialLink l = _parseMaterialLink(entry);
        final String key = '${l.materialId}|${l.kind}|${l.refId}';
        if (!linkKeys.add(key)) {
          throw BackupFormatException(
            BackupRejection.duplicateMaterialLink,
            key,
          );
        }
        materialLinks.add(l);
      }
    }

    // Phase 04 section — v4 files only. Same null-vs-empty rule as the
    // sections above: an older file leaves the user's current designs alone.
    List<BackupFabricationDesign>? fabricationDesigns;
    if (formatVersion >= 4) {
      final Object? fabRaw = contentsRaw['fabricationDesigns'];
      if (fabRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 04 fabricationDesigns section is required in v4',
        );
      }
      fabricationDesigns = <BackupFabricationDesign>[];
      final Set<String> fabIds = <String>{};
      for (final Object? entry in fabRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a fabrication design entry is not an object',
          );
        }
        final BackupFabricationDesign d = _parseFabricationDesign(entry);
        if (!fabIds.add(d.id)) {
          throw BackupFormatException(
            BackupRejection.duplicateFabricationId,
            d.id,
          );
        }
        // A design linked to a project must point at a project in this
        // file — a dangling link would restore a row pointing nowhere.
        if (d.projectId != null && !seenIds.contains(d.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidFabricationDesign,
            'unknown project "${d.projectId}"',
          );
        }
        fabricationDesigns.add(d);
      }
    }

    // Phase 05 sections — v5 files only. Same null-vs-empty rule as the
    // sections above: an older file leaves the user's current cutting
    // state alone. Links resolve inside this file only: a plan whose
    // job, an offcut whose source, a movement whose stock item or job,
    // or a stock item whose project points nowhere → refused.
    List<BackupCutJob>? cutJobs;
    List<BackupCutPlan>? cutPlans;
    List<BackupStockItem>? stockItems;
    List<BackupStockMovement>? stockMovements;
    if (formatVersion >= 5) {
      final Object? jobsRaw = contentsRaw['cutJobs'];
      if (jobsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 05 cutJobs section is required in v5',
        );
      }
      cutJobs = <BackupCutJob>[];
      final Set<String> jobIds = <String>{};
      for (final Object? entry in jobsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a cut job entry is not an object',
          );
        }
        final BackupCutJob j = _parseCutJob(entry);
        if (!jobIds.add(j.id)) {
          throw BackupFormatException(BackupRejection.duplicateCutId, j.id);
        }
        if (j.projectId != null && !seenIds.contains(j.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'cut job ${j.id} references unknown project ${j.projectId}',
          );
        }
        cutJobs.add(j);
      }

      final Object? plansRaw = contentsRaw['cutPlans'];
      if (plansRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 05 cutPlans section is required in v5',
        );
      }
      cutPlans = <BackupCutPlan>[];
      final Set<String> planIds = <String>{};
      for (final Object? entry in plansRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a cut plan entry is not an object',
          );
        }
        final BackupCutPlan pl = _parseCutPlan(entry);
        if (!planIds.add(pl.id)) {
          throw BackupFormatException(BackupRejection.duplicateCutId, pl.id);
        }
        if (!jobIds.contains(pl.cutJobId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'plan ${pl.id} references unknown job ${pl.cutJobId}',
          );
        }
        cutPlans.add(pl);
      }

      final Object? stockRaw = contentsRaw['stockItems'];
      if (stockRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 05 stockItems section is required in v5',
        );
      }
      stockItems = <BackupStockItem>[];
      final Set<String> stockIds = <String>{};
      final List<String> pendingSourceChecks = <String>[];
      for (final Object? entry in stockRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a stock item entry is not an object',
          );
        }
        final BackupStockItem si = _parseStockItem(entry);
        if (!stockIds.add(si.id)) {
          throw BackupFormatException(BackupRejection.duplicateCutId, si.id);
        }
        if (si.projectId != null && !seenIds.contains(si.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'stock item ${si.id} references unknown project ${si.projectId}',
          );
        }
        if (si.sourceCutJobId != null && !jobIds.contains(si.sourceCutJobId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'stock item ${si.id} references unknown source job '
                '${si.sourceCutJobId}',
          );
        }
        if (si.sourceStockItemId != null) {
          pendingSourceChecks.add(si.id);
        }
        stockItems.add(si);
      }
      // Source stock references may point at an item declared later in the
      // list — checked in a second pass, once every id is known.
      if (pendingSourceChecks.isNotEmpty) {
        final Map<String, BackupStockItem> byId = <String, BackupStockItem>{
          for (final BackupStockItem si in stockItems) si.id: si,
        };
        for (final String id in pendingSourceChecks) {
          final String? src = byId[id]!.sourceStockItemId;
          if (src != null && !stockIds.contains(src)) {
            throw BackupFormatException(
              BackupRejection.invalidCutRecord,
              'stock item $id references unknown source stock $src',
            );
          }
        }
      }

      final Object? movesRaw = contentsRaw['stockMovements'];
      if (movesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 05 stockMovements section is required in v5',
        );
      }
      stockMovements = <BackupStockMovement>[];
      final Set<String> moveIds = <String>{};
      for (final Object? entry in movesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a stock movement entry is not an object',
          );
        }
        final BackupStockMovement mv = _parseStockMovement(entry);
        if (!moveIds.add(mv.id)) {
          throw BackupFormatException(
            BackupRejection.duplicateCutId,
            'movement ${mv.id}',
          );
        }
        if (!stockIds.contains(mv.stockItemId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'movement ${mv.id} references unknown stock ${mv.stockItemId}',
          );
        }
        if (mv.cutJobId != null && !jobIds.contains(mv.cutJobId)) {
          throw BackupFormatException(
            BackupRejection.invalidCutRecord,
            'movement ${mv.id} references unknown job ${mv.cutJobId}',
          );
        }
        stockMovements.add(mv);
      }
    }

    // ── the manifest must describe what is actually there ────────────────────
    if (projects.length != projectCount) {
      throw BackupFormatException(
        BackupRejection.countMismatch,
        'manifest says $projectCount projects, found ${projects.length}',
      );
    }
    final int actualSettings = settings == null ? 0 : 1;
    if (actualSettings != settingsRecords) {
      throw BackupFormatException(
        BackupRejection.countMismatch,
        'manifest says $settingsRecords settings records, found $actualSettings',
      );
    }
    if (formatVersion >= 2) {
      // v2 and v3 files must record the Phase 02 counts; a file that does not
      // is not a file this build wrote.
      if (savedPartCount == null || associationCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest savedPartCount/associationCount are required from v2 on',
        );
      }
      if (savedPartCount != savedParts!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $savedPartCount saved parts, found ${savedParts.length}',
        );
      }
      if (associationCount != projectParts!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $associationCount associations, found ${projectParts.length}',
        );
      }
    }
    if (formatVersion >= 3) {
      // v3 files must record the Phase 03 counts — same rule as above.
      if (calculationCount == null ||
          presetCount == null ||
          formulaCount == null ||
          materialLinkCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 03 counts are required in v3',
        );
      }
      if (calculationCount != calculationHistory!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $calculationCount calculations, found ${calculationHistory.length}',
        );
      }
      if (presetCount != calcPresets!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $presetCount presets, found ${calcPresets.length}',
        );
      }
      if (formulaCount != customFormulas!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $formulaCount formulas, found ${customFormulas.length}',
        );
      }
      if (materialLinkCount != materialLinks!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $materialLinkCount material links, found ${materialLinks.length}',
        );
      }
    }
    if (formatVersion >= 4) {
      // v4 files must record the Phase 04 count — same rule as above.
      if (fabricationDesignCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest fabricationDesignCount is required in v4',
        );
      }
      if (fabricationDesignCount != fabricationDesigns!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $fabricationDesignCount fabrication designs, found '
          '${fabricationDesigns.length}',
        );
      }
    }
    if (formatVersion >= 5) {
      // v5 files must record the Phase 05 counts — same rule as above.
      if (cutJobCount == null ||
          cutPlanCount == null ||
          stockItemCount == null ||
          stockMovementCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 05 counts are required in v5',
        );
      }
      if (cutJobCount != cutJobs!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $cutJobCount cut jobs, found ${cutJobs.length}',
        );
      }
      if (cutPlanCount != cutPlans!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $cutPlanCount cut plans, found ${cutPlans.length}',
        );
      }
      if (stockItemCount != stockItems!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $stockItemCount stock items, found ${stockItems.length}',
        );
      }
      if (stockMovementCount != stockMovements!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $stockMovementCount stock movements, found '
          '${stockMovements.length}',
        );
      }
    }

    return ParsedBackup(
      createdAt: createdAt,
      projects: projects,
      settings: settings,
      savedParts: savedParts,
      projectParts: projectParts,
      calculationHistory: calculationHistory,
      calcPresets: calcPresets,
      customFormulas: customFormulas,
      materialLinks: materialLinks,
      fabricationDesigns: fabricationDesigns,
      cutJobs: cutJobs,
      cutPlans: cutPlans,
      stockItems: stockItems,
      stockMovements: stockMovements,
    );
  }

  static BackupCutJob _parseCutJob(Map<String, Object?> entry) {
    final String id = _cutId(entry['id'], 'cut job');
    final Object? name = entry['name'];
    if (name is! String || name.trim().isEmpty || name.length > 80) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'job name');
    }
    final Object? mode = entry['mode'];
    if (mode is! String || (mode != 'cut1d' && mode != 'cut2d')) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, 'job mode $mode');
    }
    final Object? units = entry['units'];
    if (units is! String || (units != 'mm' && units != 'in')) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, 'job units $units');
    }
    final String constraintsJson = _cutJson(
        entry['constraintsJson'], 'job constraintsJson', 16 * 1024, isList: false);
    final String piecesJson =
        _cutJson(entry['piecesJson'], 'job piecesJson', 256 * 1024, isList: true);
    final String stockSpecsJson = _cutJson(entry['stockSpecsJson'],
        'job stockSpecsJson', 128 * 1024,
        isList: true);
    final Object? projectId = entry['projectId'];
    if (projectId != null &&
        (projectId is! String || projectId.isEmpty || projectId.length > 64)) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'job projectId');
    }
    return BackupCutJob(
      id: id,
      name: name,
      mode: mode,
      units: units,
      constraintsJson: constraintsJson,
      piecesJson: piecesJson,
      stockSpecsJson: stockSpecsJson,
      projectId: projectId as String?,
      createdAt: _requireTimestamp(entry['createdAt'], 'cutJobs.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'cutJobs.updatedAt'),
    );
  }

  static BackupCutPlan _parseCutPlan(Map<String, Object?> entry) {
    final String id = _cutId(entry['id'], 'cut plan');
    final Object? jobId = entry['cutJobId'];
    if (jobId is! String || jobId.isEmpty || jobId.length > 64) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan cutJobId');
    }
    final Object? revision = entry['revision'];
    if (revision is! int || revision < 1) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan revision');
    }
    final Object? name = entry['name'];
    if (name is! String || name.length > 80) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan name');
    }
    final Object? strategy = entry['strategy'];
    if (strategy is! String || strategy.isEmpty || strategy.length > 40) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan strategy');
    }
    final String payloadJson = _cutJson(
        entry['payloadJson'], 'plan payloadJson', 4 * 1024 * 1024,
        isList: false);
    final Object? status = entry['status'];
    if (status is! String ||
        (status != 'validated' && status != 'accepted' && status != 'superseded')) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan status $status');
    }
    final Object? stockTouched = entry['stockTouched'];
    if (stockTouched is! bool) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'plan stockTouched');
    }
    return BackupCutPlan(
      id: id,
      cutJobId: jobId,
      revision: revision,
      name: name,
      strategy: strategy,
      payloadJson: payloadJson,
      status: status,
      stockTouched: stockTouched,
      createdAt: _requireTimestamp(entry['createdAt'], 'cutPlans.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'cutPlans.updatedAt'),
    );
  }

  static BackupStockItem _parseStockItem(Map<String, Object?> entry) {
    final String id = _cutId(entry['id'], 'stock item');
    final Object? name = entry['name'];
    if (name is! String || name.trim().isEmpty || name.length > 80) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock name');
    }
    final Object? kind = entry['kind'];
    if (kind is! String || (kind != 'sheet' && kind != 'bar')) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock kind $kind');
    }
    final Object? materialId = entry['materialId'];
    if (materialId is! String || materialId.length > 64) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock materialId');
    }
    double dim(Object? v, String field) {
      if (v is! num) {
        throw BackupFormatException(
            BackupRejection.invalidCutRecord, 'stock $field');
      }
      final double d = v.toDouble();
      if (!d.isFinite || d < 0 || d > 1e7) {
        throw BackupFormatException(
            BackupRejection.invalidCutRecord, 'stock $field');
      }
      return d;
    }

    final double widthM = dim(entry['widthM'], 'widthM');
    final double heightM = dim(entry['heightM'], 'heightM');
    final double lengthM = dim(entry['lengthM'], 'lengthM');
    final Object? quantity = entry['quantity'];
    if (quantity is! int || quantity < 0 || quantity > 1000000) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock quantity');
    }
    final Object? reserved = entry['reserved'];
    if (reserved is! int || reserved < 0 || reserved > quantity) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock reserved');
    }
    final Object? unitCostRaw = entry['unitCost'];
    double? unitCost;
    if (unitCostRaw != null) {
      if (unitCostRaw is! num) {
        throw const BackupFormatException(
            BackupRejection.invalidCutRecord, 'stock unitCost');
      }
      unitCost = unitCostRaw.toDouble();
      if (!unitCost.isFinite || unitCost < 0) {
        throw const BackupFormatException(
            BackupRejection.invalidCutRecord, 'stock unitCost');
      }
    }
    final Object? currency = entry['currency'];
    if (currency is! String || currency.length > 8) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock currency');
    }
    final Object? isOffcut = entry['isOffcut'];
    if (isOffcut is! bool) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'stock isOffcut');
    }
    String? optId(Object? v, String field) {
      if (v == null) return null;
      if (v is! String || v.isEmpty || v.length > 64) {
        throw BackupFormatException(
            BackupRejection.invalidCutRecord, 'stock $field');
      }
      return v;
    }

    return BackupStockItem(
      id: id,
      name: name,
      kind: kind,
      materialId: materialId,
      widthM: widthM,
      heightM: heightM,
      lengthM: lengthM,
      quantity: quantity,
      reserved: reserved,
      unitCost: unitCost,
      currency: currency,
      isOffcut: isOffcut,
      sourceStockItemId: optId(entry['sourceStockItemId'], 'sourceStockItemId'),
      sourceCutJobId: optId(entry['sourceCutJobId'], 'sourceCutJobId'),
      projectId: optId(entry['projectId'], 'projectId'),
      createdAt: _requireTimestamp(entry['createdAt'], 'stockItems.createdAt'),
    );
  }

  static BackupStockMovement _parseStockMovement(Map<String, Object?> entry) {
    final String id = _cutId(entry['id'], 'stock movement');
    final Object? stockItemId = entry['stockItemId'];
    if (stockItemId is! String || stockItemId.isEmpty || stockItemId.length > 64) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'movement stockItemId');
    }
    final Object? kind = entry['kind'];
    if (kind is! String ||
        (kind != 'reserve' &&
            kind != 'release' &&
            kind != 'consume' &&
            kind != 'reverse' &&
            kind != 'receive')) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, 'movement kind $kind');
    }
    final Object? deltaQty = entry['deltaQty'];
    if (deltaQty is! int || deltaQty == 0 || deltaQty.abs() > 1000000) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'movement deltaQty');
    }
    final Object? cutJobId = entry['cutJobId'];
    if (cutJobId != null &&
        (cutJobId is! String || cutJobId.isEmpty || cutJobId.length > 64)) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'movement cutJobId');
    }
    final Object? note = entry['note'];
    if (note is! String || note.length > 200) {
      throw const BackupFormatException(
          BackupRejection.invalidCutRecord, 'movement note');
    }
    return BackupStockMovement(
      id: id,
      stockItemId: stockItemId,
      kind: kind,
      deltaQty: deltaQty,
      cutJobId: cutJobId,
      note: note,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'stockMovements.createdAt'),
    );
  }

  /// Shared id rule for every Phase 05 row: non-empty, trimmed, ≤64 —
  /// the identity that makes duplicates and double deductions impossible.
  static String _cutId(Object? v, String what) {
    if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
      throw BackupFormatException(BackupRejection.invalidCutRecord, '$what id');
    }
    return v;
  }

  /// JSON payload cap + shape check: [isList] selects array vs object.
  static String _cutJson(Object? v, String field, int maxLen,
      {required bool isList}) {
    if (v is! String || v.length > maxLen) {
      throw BackupFormatException(BackupRejection.invalidCutRecord, field);
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(v);
    } on FormatException {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, '$field is not JSON');
    }
    final bool shapeOk =
        isList ? decoded is List : decoded is Map<String, Object?>;
    if (!shapeOk) {
      throw BackupFormatException(
          BackupRejection.invalidCutRecord, '$field has the wrong JSON shape');
    }
    return v;
  }

  // ── field-level validation ────────────────────────────────────────────────

  static BackupProject _parseProject(Map<String, Object?> entry) {
    final Object? id = entry['id'];
    if (id is! String || id.isEmpty) {
      throw const BackupFormatException(BackupRejection.invalidProjectId);
    }
    // The column is a UUID in practice; the schema only requires non-empty. An
    // id with whitespace or control characters is not something this app wrote.
    if (id.trim() != id || id.length > 64) {
      throw BackupFormatException(BackupRejection.invalidProjectId, id);
    }

    final Object? name = entry['name'];
    if (name is! String) {
      throw BackupFormatException(BackupRejection.invalidProjectName, id);
    }
    // `Projects.name` is text().withLength(min: 1, max: 120) and the form trims.
    // Validating here means a bad name is rejected by the importer, not by
    // SQLite halfway through a restore.
    if (name.trim().isEmpty || name.length > 120) {
      throw BackupFormatException(BackupRejection.invalidProjectName, id);
    }

    final DateTime createdAt =
        _requireTimestamp(entry['createdAt'], 'createdAt');
    final DateTime updatedAt =
        _requireTimestamp(entry['updatedAt'], 'updatedAt');
    final Object? deletedRaw = entry['deletedAt'];
    final DateTime? deletedAt =
        deletedRaw == null ? null : _requireTimestamp(deletedRaw, 'deletedAt');

    return BackupProject(
      id: id,
      name: name,
      createdAt: createdAt,
      updatedAt: updatedAt,
      deletedAt: deletedAt,
    );
  }

  static BackupSettings _parseSettings(Map<String, Object?> entry) {
    final Object? unitSystem = entry['unitSystem'];
    // The schema's CHECK is the authority on the two legal values; this mirrors
    // it so an unknown unit is refused here rather than mid-transaction.
    if (unitSystem is! String ||
        (unitSystem != 'metric' && unitSystem != 'imperial')) {
      throw BackupFormatException(
        BackupRejection.invalidSettings,
        'unitSystem is $unitSystem',
      );
    }

    final Object? completed = entry['onboardingCompleted'];
    if (completed is! bool) {
      throw const BackupFormatException(
        BackupRejection.invalidSettings,
        'onboardingCompleted is not a bool',
      );
    }

    return BackupSettings(
      unitSystem: unitSystem,
      onboardingCompleted: completed,
      createdAt: _requireTimestamp(entry['createdAt'], 'settings.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'settings.updatedAt'),
    );
  }

  static BackupSavedPart _parseSavedPart(Map<String, Object?> entry) {
    String requireId(String key, BackupRejection reason) {
      final Object? v = entry[key];
      if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
        throw BackupFormatException(reason, key);
      }
      return v;
    }

    final String id = requireId('id', BackupRejection.invalidSavedPart);
    final String partId =
        requireId('partId', BackupRejection.invalidSavedPart);
    final Object? designation = entry['designation'];
    if (designation is! String ||
        designation.trim().isEmpty ||
        designation.length > 120) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'designation',
      );
    }
    final Object? family = entry['family'];
    if (family is! String ||
        const <String>{'bearing', 'fastener', 'seal', 'belt', 'fitting'}
            .contains(family) ==
            false) {
      throw BackupFormatException(
        BackupRejection.invalidSavedPart,
        'family $family',
      );
    }
    final Object? description = entry['description'];
    if (description is! String || description.length > 500) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'description',
      );
    }
    final Object? manufacturer = entry['manufacturer'];
    if (manufacturer != null &&
        (manufacturer is! String || manufacturer.length > 200)) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'manufacturer',
      );
    }
    final Object? note = entry['note'];
    if (note != null && (note is! String || note.length > 4000)) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'note',
      );
    }
    final Object? catalogueVersion = entry['catalogueVersion'];
    if (catalogueVersion is! int || catalogueVersion < 1) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'catalogueVersion',
      );
    }
    final Object? snapshot = entry['snapshotJson'];
    if (snapshot is! String || snapshot.length > 32 * 1024) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'snapshotJson',
      );
    }
    // The snapshot must be the JSON object the row stores — parse it here so
    // a corrupt snapshot is refused as an invalid file, never half-restored.
    Object? decodedSnapshot;
    try {
      decodedSnapshot = jsonDecode(snapshot);
    } on FormatException {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'snapshotJson is not JSON',
      );
    }
    if (decodedSnapshot is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidSavedPart,
        'snapshotJson is not an object',
      );
    }

    return BackupSavedPart(
      id: id,
      partId: partId,
      designation: designation,
      family: family,
      description: description,
      manufacturer: manufacturer as String?,
      note: note as String?,
      catalogueVersion: catalogueVersion,
      snapshotJson: snapshot,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'savedParts.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'savedParts.updatedAt'),
    );
  }

  static BackupProjectPart _parseAssociation(Map<String, Object?> entry) {
    final Object? savedPartId = entry['savedPartId'];
    if (savedPartId is! String ||
        savedPartId.isEmpty ||
        savedPartId.trim() != savedPartId ||
        savedPartId.length > 64) {
      throw const BackupFormatException(
        BackupRejection.invalidAssociation,
        'savedPartId',
      );
    }
    final Object? projectId = entry['projectId'];
    if (projectId is! String ||
        projectId.isEmpty ||
        projectId.trim() != projectId ||
        projectId.length > 64) {
      throw const BackupFormatException(
        BackupRejection.invalidAssociation,
        'projectId',
      );
    }
    return BackupProjectPart(
      savedPartId: savedPartId,
      projectId: projectId,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'projectParts.createdAt'),
    );
  }

  static BackupCalculation _parseCalculation(Map<String, Object?> entry) {
    String requireId(String key) {
      final Object? v = entry[key];
      if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
        throw BackupFormatException(BackupRejection.invalidCalculation, key);
      }
      return v;
    }

    final String id = requireId('id');
    final String calculatorId = requireId('calculatorId');
    final Object? title = entry['title'];
    if (title is! String || title.trim().isEmpty || title.length > 120) {
      throw const BackupFormatException(
        BackupRejection.invalidCalculation,
        'title',
      );
    }
    final Object? formulaVersion = entry['formulaVersion'];
    if (formulaVersion is! String ||
        formulaVersion.trim().isEmpty ||
        formulaVersion.length > 20) {
      throw const BackupFormatException(
        BackupRejection.invalidCalculation,
        'formulaVersion',
      );
    }
    final String inputsJson = _requireJsonObjectString(
      entry['inputsJson'],
      BackupRejection.invalidCalculation,
      'inputsJson',
    );
    final String selectsJson = _requireJsonObjectString(
      entry['selectsJson'],
      BackupRejection.invalidCalculation,
      'selectsJson',
    );
    final String outputsJson = _requireJsonObjectString(
      entry['outputsJson'],
      BackupRejection.invalidCalculation,
      'outputsJson',
    );
    final Object? projectId = entry['projectId'];
    if (projectId != null &&
        (projectId is! String ||
            projectId.isEmpty ||
            projectId.trim() != projectId ||
            projectId.length > 64)) {
      throw const BackupFormatException(
        BackupRejection.invalidCalculation,
        'projectId',
      );
    }
    return BackupCalculation(
      id: id,
      calculatorId: calculatorId,
      title: title as String,
      formulaVersion: formulaVersion as String,
      inputsJson: inputsJson,
      selectsJson: selectsJson,
      outputsJson: outputsJson,
      projectId: projectId as String?,
      createdAt: _requireTimestamp(entry['createdAt'], 'calculationHistory.createdAt'),
    );
  }

  static BackupPreset _parsePreset(Map<String, Object?> entry) {
    String requireId(String key) {
      final Object? v = entry[key];
      if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
        throw BackupFormatException(BackupRejection.invalidPreset, key);
      }
      return v;
    }

    final String id = requireId('id');
    final String calculatorId = requireId('calculatorId');
    final Object? name = entry['name'];
    if (name is! String || name.trim().isEmpty || name.length > 80) {
      throw const BackupFormatException(BackupRejection.invalidPreset, 'name');
    }
    final String inputsJson = _requireJsonObjectString(
      entry['inputsJson'],
      BackupRejection.invalidPreset,
      'inputsJson',
    );
    final String selectsJson = _requireJsonObjectString(
      entry['selectsJson'],
      BackupRejection.invalidPreset,
      'selectsJson',
    );
    return BackupPreset(
      id: id,
      calculatorId: calculatorId,
      name: name as String,
      inputsJson: inputsJson,
      selectsJson: selectsJson,
      createdAt: _requireTimestamp(entry['createdAt'], 'calcPresets.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'calcPresets.updatedAt'),
    );
  }

  static BackupCustomFormula _parseCustomFormula(Map<String, Object?> entry) {
    String requireId(String key) {
      final Object? v = entry[key];
      if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
        throw BackupFormatException(BackupRejection.invalidFormula, key);
      }
      return v;
    }

    final String id = requireId('id');
    final Object? name = entry['name'];
    if (name is! String || name.trim().isEmpty || name.length > 80) {
      throw const BackupFormatException(BackupRejection.invalidFormula, 'name');
    }
    final Object? expression = entry['expression'];
    if (expression is! String ||
        expression.trim().isEmpty ||
        expression.length > 500) {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'expression',
      );
    }
    // variablesJson must parse as a JSON array of objects — the parser layer
    // validates the declarations themselves, the backup validates the shape.
    final Object? variables = entry['variablesJson'];
    if (variables is! String || variables.length > 16 * 1024) {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'variablesJson',
      );
    }
    Object? decodedVariables;
    try {
      decodedVariables = jsonDecode(variables);
    } on FormatException {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'variablesJson is not JSON',
      );
    }
    if (decodedVariables is! List) {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'variablesJson is not an array',
      );
    }
    for (final Object? v in decodedVariables) {
      if (v is! Map<String, Object?>) {
        throw const BackupFormatException(
          BackupRejection.invalidFormula,
          'a variable declaration is not an object',
        );
      }
    }
    final Object? outputLabel = entry['outputLabel'];
    if (outputLabel is! String ||
        outputLabel.trim().isEmpty ||
        outputLabel.length > 80) {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'outputLabel',
      );
    }
    final Object? outputUnit = entry['outputUnit'];
    if (outputUnit is! String ||
        outputUnit.trim().isEmpty ||
        outputUnit.length > 20) {
      throw const BackupFormatException(
        BackupRejection.invalidFormula,
        'outputUnit',
      );
    }
    return BackupCustomFormula(
      id: id,
      name: name as String,
      expression: expression as String,
      variablesJson: variables,
      outputLabel: outputLabel as String,
      outputUnit: outputUnit as String,
      createdAt: _requireTimestamp(entry['createdAt'], 'customFormulas.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'customFormulas.updatedAt'),
    );
  }

  static BackupMaterialLink _parseMaterialLink(Map<String, Object?> entry) {
    final Object? materialId = entry['materialId'];
    if (materialId is! String ||
        materialId.isEmpty ||
        materialId.trim() != materialId ||
        materialId.length > 64) {
      throw const BackupFormatException(
        BackupRejection.invalidMaterialLink,
        'materialId',
      );
    }
    final Object? kind = entry['kind'];
    if (kind is! String || (kind != 'part' && kind != 'project')) {
      throw BackupFormatException(
        BackupRejection.invalidMaterialLink,
        'kind $kind',
      );
    }
    final Object? refId = entry['refId'];
    if (refId is! String ||
        refId.isEmpty ||
        refId.trim() != refId ||
        refId.length > 64) {
      throw const BackupFormatException(
        BackupRejection.invalidMaterialLink,
        'refId',
      );
    }
    final Object? note = entry['note'];
    if (note != null && (note is! String || note.length > 4000)) {
      throw const BackupFormatException(
        BackupRejection.invalidMaterialLink,
        'note',
      );
    }
    return BackupMaterialLink(
      materialId: materialId,
      kind: kind,
      refId: refId,
      note: note as String?,
      createdAt: _requireTimestamp(entry['createdAt'], 'materialLinks.createdAt'),
    );
  }

  static BackupFabricationDesign _parseFabricationDesign(
    Map<String, Object?> entry,
  ) {
    final Object? id = entry['id'];
    if (id is! String ||
        id.isEmpty ||
        id.trim() != id ||
        id.length > 64) {
      throw BackupFormatException(BackupRejection.invalidFabricationDesign, 'id');
    }
    final Object? projectId = entry['projectId'];
    if (projectId != null &&
        (projectId is! String ||
            projectId.isEmpty ||
            projectId.length > 64)) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'projectId',
      );
    }
    final Object? name = entry['name'];
    if (name is! String || name.trim().isEmpty || name.length > 80) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'name',
      );
    }
    final Object? familyId = entry['familyId'];
    if (familyId is! String || familyId.isEmpty || familyId.length > 40) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'familyId',
      );
    }
    final Object? engineId = entry['engineId'];
    if (engineId is! String || engineId.isEmpty || engineId.length > 60) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'engineId',
      );
    }
    final Object? engineVersion = entry['engineVersion'];
    if (engineVersion is! int || engineVersion < 1) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'engineVersion',
      );
    }
    final Object? revision = entry['revision'];
    if (revision is! int || revision < 1) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'revision',
      );
    }
    final Object? status = entry['status'];
    if (status is! String ||
        (status != 'valid' &&
            status != 'nonDevelopable' &&
            status != 'invalid' &&
            status != 'refusal')) {
      throw BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'status $status',
      );
    }
    final Object? quantity = entry['quantity'];
    if (quantity is! int || quantity < 1 || quantity > 100000) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'quantity',
      );
    }
    final Object? thickness = entry['thicknessM'];
    if (thickness is! double || !thickness.isFinite || thickness <= 0) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'thicknessM',
      );
    }
    // Form state: ≤64 KB JSON object (the calculator-payload rule).
    final String inputsJson = _requireJsonObjectString(
      entry['inputsJson'],
      BackupRejection.invalidFabricationDesign,
      'inputsJson',
    );
    // Pattern DTO: ≤4 MB and a JSON object that still names its family —
    // "validate pattern JSON" without pretending to re-run the engine.
    final Object? patternRaw = entry['patternJson'];
    if (patternRaw is! String ||
        patternRaw.length > 4 * 1024 * 1024) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'patternJson',
      );
    }
    Object? patternDecoded;
    try {
      patternDecoded = jsonDecode(patternRaw);
    } on FormatException {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'patternJson is not JSON',
      );
    }
    if (patternDecoded is! Map<String, Object?>) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'patternJson is not an object',
      );
    }
    if (patternDecoded['familyId'] != familyId) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'patternJson familyId disagrees with the row',
      );
    }
    final Object? fingerprint = entry['fingerprint'];
    if (fingerprint is! String || fingerprint.isEmpty || fingerprint.length > 128) {
      throw const BackupFormatException(
        BackupRejection.invalidFabricationDesign,
        'fingerprint',
      );
    }
    return BackupFabricationDesign(
      id: id as String,
      projectId: projectId as String?,
      name: name as String,
      familyId: familyId as String,
      engineId: engineId as String,
      engineVersion: engineVersion as int,
      revision: revision as int,
      status: status as String,
      quantity: quantity as int,
      thicknessM: thickness as double,
      inputsJson: inputsJson,
      patternJson: patternRaw as String,
      fingerprint: fingerprint as String,
      createdAt: _requireTimestamp(entry['createdAt'], 'fabricationDesigns.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'fabricationDesigns.updatedAt'),
    );
  }

  /// A JSON column that must hold a JSON **object** string (the shape every
  /// calculator payload uses). Parsed here so a corrupt column is refused as
  /// an invalid file, never half-restored.
  static String _requireJsonObjectString(
    Object? value,
    BackupRejection reason,
    String field,
  ) {
    if (value is! String || value.length > 64 * 1024) {
      throw BackupFormatException(reason, field);
    }
    Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      throw BackupFormatException(reason, '$field is not JSON');
    }
    if (decoded is! Map<String, Object?>) {
      throw BackupFormatException(reason, '$field is not an object');
    }
    return value;
  }

  /// Parses a timestamp and refuses anything that is not a plausible date.
  ///
  /// The lower bound is 2000: a project cannot predate the app. The upper bound
  /// is 100 years out, which catches a millisecond value handed in where a date
  /// was expected without waiting for a year-50000 crash later.
  static DateTime _requireTimestamp(Object? value, String field) {
    if (value is! String) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field is not a string',
      );
    }
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field is not a date',
      );
    }
    final int year = parsed.toUtc().year;
    if (year < 2000 || year > 2126) {
      throw BackupFormatException(
        BackupRejection.invalidTimestamp,
        '$field year $year',
      );
    }
    return parsed;
  }

  static String? _optionalString(Map<String, Object?> map, String key) {
    final Object? v = map[key];
    return v is String ? v : null;
  }

  static int? _optionalInt(Map<String, Object?> map, String key) {
    final Object? v = map[key];
    return v is int ? v : null;
  }
}
