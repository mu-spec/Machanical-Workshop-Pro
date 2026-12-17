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

import '../../studio/domain/assembly_dto.dart';
import '../../studio/domain/studio_types.dart';

/// The format identifier written into every backup.
const String kBackupFormat = 'mwp-backup';

/// The format version this build **writes**.
///
/// v2 (Phase 02) added the `savedParts` and `projectParts` contents sections.
/// v3 (Phase 03) adds the calculation-history, preset, custom-formula and
/// material-link sections. v4 (Phase 04) adds `fabricationDesigns`.
/// v5 (Phase 05) adds the cutting sections — `cutJobs`, `cutPlans`,
/// `stockItems` and `stockMovements` — user data that must never be
/// silently discarded. v6 (Phase 06) adds `customers`, `quotations`,
/// `quoteLines`, `invoices` and `projectServiceLinks`. v7 (Phase 07)
/// adds the machine-doctor sections. v8 (Phase 08) adds
/// `modelDocuments`, `drawingDocuments`, `drawingAnnotations`,
/// `nestingJobs` and `nestingPlans`. v9 (Phase 09) adds
/// `mechanicalAssemblies`. Reading still accepts v1…v8: every
/// file ever released must stay restorable, and refusing one would
/// delete the user's ability to restore their own history. Each
/// accepted version pins the exact schema it was written from: v9 files
/// → [kBackupSchemaVersion] (schema 10), v8 files →
/// [kBackupLegacyV8SchemaVersion] (schema 9), v7 files →
/// [kBackupLegacyV7SchemaVersion] (schema 8), v6 files →
/// [kBackupLegacyV6SchemaVersion] (schema 7), v5 files →
/// [kBackupLegacyV5SchemaVersion] (schema 6), v4 files → schema 5, v3
/// files → schema 4, v2 files → schema 3, v1 files →
/// [kBackupLegacyV1SchemaVersion] (schema 2).
///
/// Attachment rows and files are deliberately NOT part of any backup
/// version: files never enter the archive, so a restore must not replace
/// the rows either. The same rule covers Phase 08 binary payloads —
/// imported GLB models and original drawing/photo files stay on disk and
/// never enter the archive; their DB rows restore and the UI discloses
/// when a referenced file is missing. Disclosed in the completion
/// ledger.
const int kBackupFormatVersion = 9;

/// The database schema a **version-6** backup was written from (drift
/// `schemaVersion 7`: the Phase 06 workspace tables). Version-5 files
/// record schema 6, version-4 files schema 5, version-3 files schema 4,
/// version-2 files schema 3 and version-1 files schema 2 — see
/// [kBackupFormatVersion].
const int kBackupSchemaVersion = 10;

/// Schema recorded in every v8 file this build still accepts.
const int kBackupLegacyV8SchemaVersion = 9;

/// Schema recorded in every v7 file this build still accepts.
const int kBackupLegacyV7SchemaVersion = 8;

/// Schema recorded in every v5 file this build still accepts.
const int kBackupLegacyV5SchemaVersion = 6;
const int kBackupLegacyV6SchemaVersion = 7;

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

  /// A Phase 06 workspace entry (customer, quotation, quote line, invoice,
  /// service link) fails field validation — or a link (project, customer,
  /// quote) points nowhere in this file.
  invalidQuoteRecord,

  /// A Phase 06 workspace id repeats. Each id is the identity of its row;
  /// a quotation id doubles as the line/invoice source key.
  duplicateQuoteId,

  /// A Phase 07 machine record fails field validation — or a link
  /// (machine, project, stock item) points nowhere in this file.
  invalidMachineRecord,

  /// A Phase 07 machine / investigation / inspection / service / schedule
  /// id repeats. Each id is the identity of its row.
  duplicateMachineId,

  /// A Phase 08 record (model document, drawing, annotation, nesting
  /// job or plan) fails field validation — or a link (project, document,
  /// job) points nowhere in this file.
  invalidPhase08Record,

  /// A Phase 09 mechanical-assembly record is malformed, references an
  /// unknown project, or its document JSON is not a valid assembly.
  invalidPhase09Record,

  /// A Phase 08 id repeats. Each id is the identity of its row.
  duplicatePhase08Id,

  /// Two mechanical assemblies in the backup share the same id.
  duplicatePhase09Id,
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
    this.workshopPresent = false,
    this.workshopName,
    this.workshopLogoPath,
    this.workshopAddress,
    this.workshopPhone,
    this.workshopEmail,
    this.workshopTaxId,
    this.defaultCurrency,
    this.quotationTerms,
    this.quoteValidityDays,
    this.paymentInstructions,
    this.docQuotePrefix,
    this.docInvoicePrefix,
    this.docReceiptPrefix,
    this.docQuoteSeq,
    this.docInvoiceSeq,
    this.docReceiptSeq,
  });

  final String unitSystem;
  final bool onboardingCompleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Whether the file carried the Phase 06 workshop-profile keys at all.
  /// False for v1…v5 files: a restore then keeps the current profile instead
  /// of overwriting it with defaults the user never chose. True for v6
  /// files — their values (including explicit nulls and zeros) replace.
  final bool workshopPresent;

  // Phase 06 workshop profile — all optional so older files parse.
  final String? workshopName;
  final String? workshopLogoPath;
  final String? workshopAddress;
  final String? workshopPhone;
  final String? workshopEmail;
  final String? workshopTaxId;
  final String? defaultCurrency;
  final String? quotationTerms;
  final int? quoteValidityDays;
  final String? paymentInstructions;
  final String? docQuotePrefix;
  final String? docInvoicePrefix;
  final String? docReceiptPrefix;
  final int? docQuoteSeq;
  final int? docInvoiceSeq;
  final int? docReceiptSeq;

  Map<String, Object?> toJson() => <String, Object?>{
        'unitSystem': unitSystem,
        'onboardingCompleted': onboardingCompleted,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        // Written by v6 builds always; absent in files written before Phase
        // 06, which is exactly what [workshopPresent] detects on read.
        'workshopName': workshopName,
        'workshopLogoPath': workshopLogoPath,
        'workshopAddress': workshopAddress,
        'workshopPhone': workshopPhone,
        'workshopEmail': workshopEmail,
        'workshopTaxId': workshopTaxId,
        'defaultCurrency': defaultCurrency,
        'quotationTerms': quotationTerms,
        'quoteValidityDays': quoteValidityDays,
        'paymentInstructions': paymentInstructions,
        'docQuotePrefix': docQuotePrefix,
        'docInvoicePrefix': docInvoicePrefix,
        'docReceiptPrefix': docReceiptPrefix,
        'docQuoteSeq': docQuoteSeq,
        'docInvoiceSeq': docInvoiceSeq,
        'docReceiptSeq': docReceiptSeq,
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

/// One customer row — Phase 06. Name required; everything else optional.
class BackupCustomer {
  const BackupCustomer({
    required this.id,
    required this.name,
    required this.businessName,
    required this.phone,
    required this.email,
    required this.address,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    required this.archivedAt,
  });

  final String id;
  final String name;
  final String? businessName;
  final String? phone;
  final String? email;
  final String? address;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? archivedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'businessName': businessName,
        'phone': phone,
        'email': email,
        'address': address,
        'notes': notes,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'archivedAt': archivedAt?.toUtc().toIso8601String(),
      };
}

/// One quotation (any status) — Phase 06. Money columns are exact minor
/// units; rates are ppm; issued snapshots travel as JSON strings.
class BackupQuotation {
  const BackupQuotation({
    required this.id,
    required this.projectId,
    required this.customerId,
    required this.groupId,
    required this.supersedesId,
    required this.number,
    required this.revision,
    required this.status,
    required this.title,
    required this.currency,
    required this.taxRatePpm,
    required this.discountRatePpm,
    required this.overheadMinor,
    required this.markupPpm,
    required this.validityDays,
    required this.terms,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.taxMinor,
    required this.totalMinor,
    required this.costMinor,
    required this.sourceOutdated,
    required this.issuedAt,
    required this.customerSnapshotJson,
    required this.workshopSnapshotJson,
    required this.projectSnapshotJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String? customerId;
  final String groupId;
  final String? supersedesId;
  final String? number;
  final int revision;
  final String status;
  final String title;
  final String currency;
  final int taxRatePpm;
  final int discountRatePpm;
  final int overheadMinor;
  final int markupPpm;
  final int validityDays;
  final String terms;
  final int subtotalMinor;
  final int discountMinor;
  final int taxMinor;
  final int totalMinor;
  final int costMinor;
  final bool sourceOutdated;
  final DateTime? issuedAt;
  final String? customerSnapshotJson;
  final String? workshopSnapshotJson;
  final String? projectSnapshotJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'customerId': customerId,
        'groupId': groupId,
        'supersedesId': supersedesId,
        'number': number,
        'revision': revision,
        'status': status,
        'title': title,
        'currency': currency,
        'taxRatePpm': taxRatePpm,
        'discountRatePpm': discountRatePpm,
        'overheadMinor': overheadMinor,
        'markupPpm': markupPpm,
        'validityDays': validityDays,
        'terms': terms,
        'subtotalMinor': subtotalMinor,
        'discountMinor': discountMinor,
        'taxMinor': taxMinor,
        'totalMinor': totalMinor,
        'costMinor': costMinor,
        'sourceOutdated': sourceOutdated,
        'issuedAt': issuedAt?.toUtc().toIso8601String(),
        'customerSnapshotJson': customerSnapshotJson,
        'workshopSnapshotJson': workshopSnapshotJson,
        'projectSnapshotJson': projectSnapshotJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One quotation line — Phase 06. `sourceRevision` carries the source
/// fingerprint captured at import so staleness stays detectable after a
/// restore.
class BackupQuoteLine {
  const BackupQuoteLine({
    required this.id,
    required this.quoteId,
    required this.kind,
    required this.description,
    required this.quantityMicros,
    required this.unit,
    required this.unitPriceMinor,
    required this.unitCostMinor,
    required this.discountRatePpm,
    required this.currency,
    required this.sourceKind,
    required this.sourceRefId,
    required this.sourceRevision,
    required this.sortOrder,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String quoteId;
  final String kind;
  final String description;
  final int quantityMicros;
  final String unit;
  final int unitPriceMinor;
  final int? unitCostMinor;
  final int discountRatePpm;
  final String currency;
  final String? sourceKind;
  final String? sourceRefId;
  final String? sourceRevision;
  final int sortOrder;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'quoteId': quoteId,
        'kind': kind,
        'description': description,
        'quantityMicros': quantityMicros,
        'unit': unit,
        'unitPriceMinor': unitPriceMinor,
        'unitCostMinor': unitCostMinor,
        'discountRatePpm': discountRatePpm,
        'currency': currency,
        'sourceKind': sourceKind,
        'sourceRefId': sourceRefId,
        'sourceRevision': sourceRevision,
        'sortOrder': sortOrder,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One invoice or receipt record — Phase 06. A recorded document, never a
/// payment instrument.
class BackupInvoice {
  const BackupInvoice({
    required this.id,
    required this.kind,
    required this.number,
    required this.quoteId,
    required this.projectId,
    required this.customerId,
    required this.status,
    required this.amountMinor,
    required this.currency,
    required this.issuedDate,
    required this.dueDate,
    required this.paidDate,
    required this.reference,
    required this.notes,
    required this.sourceQuoteSnapshotJson,
    required this.customerSnapshotJson,
    required this.workshopSnapshotJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String kind;
  final String number;
  final String? quoteId;
  final String? projectId;
  final String? customerId;
  final String status;
  final int amountMinor;
  final String currency;
  final DateTime issuedDate;
  final DateTime? dueDate;
  final DateTime? paidDate;
  final String reference;
  final String notes;
  final String? sourceQuoteSnapshotJson;
  final String? customerSnapshotJson;
  final String? workshopSnapshotJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind,
        'number': number,
        'quoteId': quoteId,
        'projectId': projectId,
        'customerId': customerId,
        'status': status,
        'amountMinor': amountMinor,
        'currency': currency,
        'issuedDate': issuedDate.toUtc().toIso8601String(),
        'dueDate': dueDate?.toUtc().toIso8601String(),
        'paidDate': paidDate?.toUtc().toIso8601String(),
        'reference': reference,
        'notes': notes,
        'sourceQuoteSnapshotJson': sourceQuoteSnapshotJson,
        'customerSnapshotJson': customerSnapshotJson,
        'workshopSnapshotJson': workshopSnapshotJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One project → future Phase 07 service link — Phase 06.
class BackupServiceLink {
  const BackupServiceLink({
    required this.id,
    required this.projectId,
    required this.kind,
    required this.label,
    required this.refId,
    required this.createdAt,
  });

  final String id;
  final String projectId;
  final String kind;
  final String label;
  final String? refId;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'kind': kind,
        'label': label,
        'refId': refId,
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
    this.customers,
    this.quotations,
    this.quoteLines,
    this.invoices,
    this.serviceLinks,
    this.machines,
    this.investigations,
    this.inspections,
    this.serviceRecords,
    this.schedules,
    this.modelDocuments,
    this.drawingDocuments,
    this.drawingAnnotations,
    this.nestingJobs,
    this.nestingPlans,
    this.mechanicalAssemblies,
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

  /// Phase 06 sections — null when the file is a v1…v5 backup that
  /// predates them (same null-vs-empty rule as [savedParts]: null leaves
  /// the user's current customers, quotations, invoices and links
  /// untouched; an empty list means the file genuinely recorded "none").
  final List<BackupCustomer>? customers;
  final List<BackupQuotation>? quotations;
  final List<BackupQuoteLine>? quoteLines;
  final List<BackupInvoice>? invoices;
  final List<BackupServiceLink>? serviceLinks;

  /// Phase 07 sections — null when the file is a v1…v6 backup that
  /// predates them (same null-vs-empty rule as [savedParts]: null leaves
  /// the user's current machines, investigations, inspections, service
  /// records and schedules untouched; an empty list means the file
  /// genuinely recorded "none" and replaces with nothing).
  final List<BackupMachine>? machines;
  final List<BackupInvestigation>? investigations;
  final List<BackupInspection>? inspections;
  final List<BackupServiceRecord>? serviceRecords;
  final List<BackupMaintenanceSchedule>? schedules;

  /// Phase 08 sections — null when the file is a v1…v7 backup that
  /// predates them (same null-vs-empty rule as [savedParts]: null leaves
  /// the user's current imported models, drawings, annotations and
  /// nesting history untouched; an empty list means the file genuinely
  /// recorded "none" and replaces with nothing). Imported model and
  /// drawing FILES are never in the archive — only these rows.
  final List<BackupModelDocument>? modelDocuments;
  final List<BackupDrawingDocument>? drawingDocuments;
  final List<BackupDrawingAnnotation>? drawingAnnotations;
  final List<BackupNestingJob>? nestingJobs;
  final List<BackupNestingPlan>? nestingPlans;

  /// Phase 09 section — null when the file is a v1…v8 backup that
  /// predates it (null leaves the user's current assemblies untouched;
  /// an empty list genuinely recorded "none" and replaces with
  /// nothing). Assembly documents travel whole: historical topology is
  /// preserved exactly.
  final List<BackupMechanicalAssembly>? mechanicalAssemblies;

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
  int get customerCount => customers?.length ?? 0;
  int get quotationCount => quotations?.length ?? 0;
  int get quoteLineCount => quoteLines?.length ?? 0;
  int get invoiceCount => invoices?.length ?? 0;
  int get serviceLinkCount => serviceLinks?.length ?? 0;
  int get machineCount => machines?.length ?? 0;
  int get investigationCount => investigations?.length ?? 0;
  int get inspectionCount => inspections?.length ?? 0;
  int get serviceRecordCount => serviceRecords?.length ?? 0;
  int get scheduleCount => schedules?.length ?? 0;
  int get modelDocumentCount => modelDocuments?.length ?? 0;
  int get drawingDocumentCount => drawingDocuments?.length ?? 0;
  int get drawingAnnotationCount => drawingAnnotations?.length ?? 0;
  int get nestingJobCount => nestingJobs?.length ?? 0;
  int get nestingPlanCount => nestingPlans?.length ?? 0;
  int get mechanicalAssemblyCount => mechanicalAssemblies?.length ?? 0;
}

/// One machine record — Phase 07. Specs are user-entered/confirmed values;
/// nothing in this record is ever inferred by the app.
class BackupMachine {
  const BackupMachine({
    required this.id,
    required this.assetId,
    required this.name,
    required this.family,
    required this.manufacturer,
    required this.model,
    required this.serialNumber,
    required this.location,
    required this.installDate,
    required this.ratedRpm,
    required this.ratedPower,
    required this.nameplateJson,
    required this.defaultIntervalDays,
    required this.notes,
    required this.archivedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String assetId;
  final String name;
  final String family;
  final String manufacturer;
  final String model;
  final String serialNumber;
  final String location;
  final DateTime? installDate;
  final int? ratedRpm;
  final String ratedPower;
  final String nameplateJson;
  final int? defaultIntervalDays;
  final String notes;
  final DateTime? archivedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'assetId': assetId,
        'name': name,
        'family': family,
        'manufacturer': manufacturer,
        'model': model,
        'serialNumber': serialNumber,
        'location': location,
        'installDate': installDate?.toUtc().toIso8601String(),
        'ratedRpm': ratedRpm,
        'ratedPower': ratedPower,
        'nameplateJson': nameplateJson,
        'defaultIntervalDays': defaultIntervalDays,
        'notes': notes,
        'archivedAt': archivedAt?.toUtc().toIso8601String(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One saved fault investigation — Phase 07. Answers travel as JSON so the
/// historical run replays exactly as recorded.
class BackupInvestigation {
  const BackupInvestigation({
    required this.id,
    required this.machineId,
    required this.family,
    required this.symptom,
    required this.component,
    required this.title,
    required this.answersJson,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? machineId;
  final String family;
  final String symptom;
  final String component;
  final String title;
  final String answersJson;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'machineId': machineId,
        'family': family,
        'symptom': symptom,
        'component': component,
        'title': title,
        'answersJson': answersJson,
        'status': status,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One checklist item result inside an inspection.
class BackupInspectionItem {
  const BackupInspectionItem({
    required this.id,
    required this.itemKey,
    required this.outcome,
    required this.note,
    required this.attachmentId,
    required this.unresolved,
    required this.sortOrder,
  });

  final String id;
  final String itemKey;
  final String outcome;
  final String note;
  final String? attachmentId;
  final bool unresolved;
  final int sortOrder;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'itemKey': itemKey,
        'outcome': outcome,
        'note': note,
        'attachmentId': attachmentId,
        'unresolved': unresolved,
        'sortOrder': sortOrder,
      };
}

/// One checklist run with its items (embedded — a checklist without its
/// results would be meaningless on restore).
class BackupInspection {
  const BackupInspection({
    required this.id,
    required this.machineId,
    required this.checklistKey,
    required this.status,
    required this.startedAt,
    required this.completedAt,
    required this.items,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String machineId;
  final String checklistKey;
  final String status;
  final DateTime startedAt;
  final DateTime? completedAt;
  final List<BackupInspectionItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'machineId': machineId,
        'checklistKey': checklistKey,
        'status': status,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'completedAt': completedAt?.toUtc().toIso8601String(),
        'items': (items.toList()
              ..sort((BackupInspectionItem a, BackupInspectionItem b) =>
                  a.id.compareTo(b.id)))
            .map((BackupInspectionItem i) => i.toJson())
            .toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One part referenced by a service record (consumption is a separate,
/// explicit stock action — never implied by this row).
class BackupServicePart {
  const BackupServicePart({
    required this.id,
    required this.stockItemId,
    required this.quantity,
    required this.unitCostMinor,
    required this.note,
    required this.createdAt,
  });

  final String id;
  final String stockItemId;
  final int quantity;
  final int? unitCostMinor;
  final String note;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'stockItemId': stockItemId,
        'quantity': quantity,
        'unitCostMinor': unitCostMinor,
        'note': note,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One service log record with its parts (embedded).
class BackupServiceRecord {
  const BackupServiceRecord({
    required this.id,
    required this.machineId,
    required this.serviceDate,
    required this.serviceType,
    required this.reportedIssue,
    required this.workPerformed,
    required this.observations,
    required this.findings,
    required this.unresolved,
    required this.nextServiceDate,
    required this.projectId,
    required this.technician,
    required this.notes,
    required this.labourMinor,
    required this.partsMinor,
    required this.otherMinor,
    required this.currency,
    required this.parts,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String machineId;
  final DateTime serviceDate;
  final String serviceType;
  final String reportedIssue;
  final String workPerformed;
  final String observations;
  final String findings;
  final String unresolved;
  final DateTime? nextServiceDate;
  final String? projectId;
  final String technician;
  final String notes;
  final int labourMinor;
  final int partsMinor;
  final int otherMinor;
  final String currency;
  final List<BackupServicePart> parts;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'machineId': machineId,
        'serviceDate': serviceDate.toUtc().toIso8601String(),
        'serviceType': serviceType,
        'reportedIssue': reportedIssue,
        'workPerformed': workPerformed,
        'observations': observations,
        'findings': findings,
        'unresolved': unresolved,
        'nextServiceDate': nextServiceDate?.toUtc().toIso8601String(),
        'projectId': projectId,
        'technician': technician,
        'notes': notes,
        'labourMinor': labourMinor,
        'partsMinor': partsMinor,
        'otherMinor': otherMinor,
        'currency': currency,
        'parts': (parts.toList()
              ..sort((BackupServicePart a, BackupServicePart b) =>
                  a.id.compareTo(b.id)))
            .map((BackupServicePart sp) => sp.toJson())
            .toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One maintenance schedule — Phase 07. Due dates are persisted, never
/// derived from anything else.
class BackupMaintenanceSchedule {
  const BackupMaintenanceSchedule({
    required this.id,
    required this.machineId,
    required this.name,
    required this.kind,
    required this.dueDate,
    required this.intervalDays,
    required this.status,
    required this.notifyEnabled,
    required this.lastNotifiedDate,
    required this.completedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String machineId;
  final String name;
  final String kind;
  final DateTime dueDate;
  final int? intervalDays;
  final String status;
  final bool notifyEnabled;
  final DateTime? lastNotifiedDate;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'machineId': machineId,
        'name': name,
        'kind': kind,
        'dueDate': dueDate.toUtc().toIso8601String(),
        'intervalDays': intervalDays,
        'status': status,
        'notifyEnabled': notifyEnabled,
        'lastNotifiedDate': lastNotifiedDate?.toUtc().toIso8601String(),
        'completedAt': completedAt?.toUtc().toIso8601String(),
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

// ── Phase 08 rows ────────────────────────────────────────────────────────────

/// One imported 3D model document — Phase 08. The GLB file itself never
/// enters the archive (same rule as attachments); `filePath` restores so
/// the UI can disclose a missing file instead of hiding the row.
class BackupModelDocument {
  const BackupModelDocument({
    required this.id,
    required this.projectId,
    required this.name,
    required this.family,
    required this.sourceKind,
    required this.filePath,
    required this.originalFileName,
    required this.licence,
    required this.attribution,
    required this.geometryRevision,
    required this.triangleCount,
    required this.byteSize,
    required this.componentCount,
    required this.technicalReviewStatus,
    required this.lastExportPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String name;
  final String family;
  final String sourceKind;
  final String filePath;
  final String? originalFileName;
  final String licence;
  final String attribution;
  final String geometryRevision;
  final int triangleCount;
  final int byteSize;
  final int componentCount;
  final String technicalReviewStatus;
  final String? lastExportPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'name': name,
        'family': family,
        'sourceKind': sourceKind,
        'filePath': filePath,
        'originalFileName': originalFileName,
        'licence': licence,
        'attribution': attribution,
        'geometryRevision': geometryRevision,
        'triangleCount': triangleCount,
        'byteSize': byteSize,
        'componentCount': componentCount,
        'technicalReviewStatus': technicalReviewStatus,
        'lastExportPath': lastExportPath,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One imported drawing / photo document — Phase 08. The original file
/// stays on disk and is never rewritten; calibration rides as JSON.
class BackupDrawingDocument {
  const BackupDrawingDocument({
    required this.id,
    required this.projectId,
    required this.title,
    required this.sourceKind,
    required this.originalPath,
    required this.originalBytes,
    required this.pageIndex,
    required this.pageCount,
    required this.widthPt,
    required this.heightPt,
    required this.calibrationJson,
    required this.lastExportPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String title;
  final String sourceKind;
  final String originalPath;
  final int originalBytes;
  final int pageIndex;
  final int pageCount;
  final double widthPt;
  final double heightPt;
  final String? calibrationJson;
  final String? lastExportPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'title': title,
        'sourceKind': sourceKind,
        'originalPath': originalPath,
        'originalBytes': originalBytes,
        'pageIndex': pageIndex,
        'pageCount': pageCount,
        'widthPt': widthPt,
        'heightPt': heightPt,
        'calibrationJson': calibrationJson,
        'lastExportPath': lastExportPath,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One annotation — Phase 08. `dataJson` holds NORMALISED coordinates
/// (0..1 of page size), so restoring onto any screen density keeps the
/// geometry exactly where the user put it.
class BackupDrawingAnnotation {
  const BackupDrawingAnnotation({
    required this.id,
    required this.documentId,
    required this.projectId,
    required this.kind,
    required this.dataJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String documentId;
  final String? projectId;
  final String kind;
  final String dataJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'documentId': documentId,
        'projectId': projectId,
        'kind': kind,
        'dataJson': dataJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One irregular-nesting job input — Phase 08 (with optional
/// fabrication Pattern DTO provenance).
class BackupNestingJob {
  const BackupNestingJob({
    required this.id,
    required this.projectId,
    required this.name,
    required this.units,
    required this.inputJson,
    required this.provenanceJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String name;
  final String units;
  final String inputJson;
  final String? provenanceJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'name': name,
        'units': units,
        'inputJson': inputJson,
        'provenanceJson': provenanceJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
}

/// One saved nesting plan — Phase 08. Append-only per job: a restore
/// puts every historical plan back; none is ever replaced.
class BackupNestingPlan {
  const BackupNestingPlan({
    required this.id,
    required this.jobId,
    required this.planJson,
    required this.strategy,
    required this.complete,
    required this.unplacedCount,
    required this.utilization,
    required this.createdAt,
  });

  final String id;
  final String jobId;
  final String planJson;
  final String strategy;
  final bool complete;
  final int unplacedCount;
  final double utilization;
  final DateTime createdAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'jobId': jobId,
        'planJson': planJson,
        'strategy': strategy,
        'complete': complete,
        'unplacedCount': unplacedCount,
        'utilization': utilization,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

/// One saved mechanical assembly (Phase 09): the full DTO document as
/// a string so a restore writes the historical configuration byte for
/// byte — geometry, topology, constraints and drive never regenerated.
class BackupMechanicalAssembly {
  const BackupMechanicalAssembly({
    required this.id,
    required this.projectId,
    required this.name,
    required this.revision,
    required this.documentJson,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String? projectId;
  final String name;
  final int revision;
  final String documentJson;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'projectId': projectId,
        'name': name,
        'revision': revision,
        'documentJson': documentJson,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };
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
    List<BackupCustomer> customers = const <BackupCustomer>[],
    List<BackupQuotation> quotations = const <BackupQuotation>[],
    List<BackupQuoteLine> quoteLines = const <BackupQuoteLine>[],
    List<BackupInvoice> invoices = const <BackupInvoice>[],
    List<BackupServiceLink> serviceLinks = const <BackupServiceLink>[],
    List<BackupMachine> machines = const <BackupMachine>[],
    List<BackupInvestigation> investigations =
        const <BackupInvestigation>[],
    List<BackupInspection> inspections = const <BackupInspection>[],
    List<BackupServiceRecord> serviceRecords =
        const <BackupServiceRecord>[],
    List<BackupMaintenanceSchedule> schedules =
        const <BackupMaintenanceSchedule>[],
    List<BackupModelDocument> modelDocuments =
        const <BackupModelDocument>[],
    List<BackupDrawingDocument> drawingDocuments =
        const <BackupDrawingDocument>[],
    List<BackupDrawingAnnotation> drawingAnnotations =
        const <BackupDrawingAnnotation>[],
    List<BackupNestingJob> nestingJobs = const <BackupNestingJob>[],
    List<BackupNestingPlan> nestingPlans = const <BackupNestingPlan>[],
    List<BackupMechanicalAssembly> mechanicalAssemblies =
        const <BackupMechanicalAssembly>[],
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
      // Phase 06 user data. Sorted by id for the same determinism reason.
      // Attachments are intentionally absent — files never enter a backup.
      'customers': (customers.toList()
            ..sort((BackupCustomer a, BackupCustomer b) => a.id.compareTo(b.id)))
          .map((BackupCustomer c) => c.toJson())
          .toList(),
      'quotations': (quotations.toList()
            ..sort((BackupQuotation a, BackupQuotation b) =>
                a.id.compareTo(b.id)))
          .map((BackupQuotation q) => q.toJson())
          .toList(),
      'quoteLines': (quoteLines.toList()
            ..sort((BackupQuoteLine a, BackupQuoteLine b) =>
                a.id.compareTo(b.id)))
          .map((BackupQuoteLine l) => l.toJson())
          .toList(),
      'invoices': (invoices.toList()
            ..sort((BackupInvoice a, BackupInvoice b) => a.id.compareTo(b.id)))
          .map((BackupInvoice v) => v.toJson())
          .toList(),
      'projectServiceLinks': (serviceLinks.toList()
            ..sort((BackupServiceLink a, BackupServiceLink b) =>
                a.id.compareTo(b.id)))
          .map((BackupServiceLink l) => l.toJson())
          .toList(),
      // Phase 07 user data. Sorted by id for the same determinism reason.
      // Attachments remain absent — files never enter a backup.
      'machines': (machines.toList()
            ..sort((BackupMachine a, BackupMachine b) =>
                a.id.compareTo(b.id)))
            .map((BackupMachine m) => m.toJson())
            .toList(),
      'investigations': (investigations.toList()
            ..sort((BackupInvestigation a, BackupInvestigation b) =>
                a.id.compareTo(b.id)))
            .map((BackupInvestigation i) => i.toJson())
            .toList(),
      'inspections': (inspections.toList()
            ..sort((BackupInspection a, BackupInspection b) =>
                a.id.compareTo(b.id)))
            .map((BackupInspection i) => i.toJson())
            .toList(),
      'serviceRecords': (serviceRecords.toList()
            ..sort((BackupServiceRecord a, BackupServiceRecord b) =>
                a.id.compareTo(b.id)))
            .map((BackupServiceRecord r) => r.toJson())
            .toList(),
      'maintenanceSchedules': (schedules.toList()
            ..sort((BackupMaintenanceSchedule a,
                    BackupMaintenanceSchedule b) =>
                a.id.compareTo(b.id)))
            .map((BackupMaintenanceSchedule sc) => sc.toJson())
            .toList(),
      // Phase 08 user data. Sorted by id for the same determinism
      // reason. Imported model / drawing FILES remain absent — binary
      // payloads never enter a backup.
      'modelDocuments': (modelDocuments.toList()
            ..sort((BackupModelDocument a, BackupModelDocument b) =>
                a.id.compareTo(b.id)))
            .map((BackupModelDocument m) => m.toJson())
            .toList(),
      'drawingDocuments': (drawingDocuments.toList()
            ..sort((BackupDrawingDocument a, BackupDrawingDocument b) =>
                a.id.compareTo(b.id)))
            .map((BackupDrawingDocument d) => d.toJson())
            .toList(),
      'drawingAnnotations': (drawingAnnotations.toList()
            ..sort((BackupDrawingAnnotation a, BackupDrawingAnnotation b) =>
                a.id.compareTo(b.id)))
            .map((BackupDrawingAnnotation d) => d.toJson())
            .toList(),
      'nestingJobs': (nestingJobs.toList()
            ..sort((BackupNestingJob a, BackupNestingJob b) =>
                a.id.compareTo(b.id)))
            .map((BackupNestingJob j) => j.toJson())
            .toList(),
      'nestingPlans': (nestingPlans.toList()
            ..sort((BackupNestingPlan a, BackupNestingPlan b) =>
                a.id.compareTo(b.id)))
            .map((BackupNestingPlan pl) => pl.toJson())
            .toList(),
      // Phase 09 user data. Sorted by id for the same determinism
      // reason; documents ride as their exact stored JSON strings.
      'mechanicalAssemblies': (mechanicalAssemblies.toList()
            ..sort((BackupMechanicalAssembly a,
                    BackupMechanicalAssembly b) =>
                a.id.compareTo(b.id)))
            .map((BackupMechanicalAssembly m) => m.toJson())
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
        'customerCount': customers.length,
        'quotationCount': quotations.length,
        'quoteLineCount': quoteLines.length,
        'invoiceCount': invoices.length,
        'serviceLinkCount': serviceLinks.length,
        'machineCount': machines.length,
        'investigationCount': investigations.length,
        'inspectionCount': inspections.length,
        'serviceRecordCount': serviceRecords.length,
        'scheduleCount': schedules.length,
        'modelDocumentCount': modelDocuments.length,
        'drawingDocumentCount': drawingDocuments.length,
        'drawingAnnotationCount': drawingAnnotations.length,
        'nestingJobCount': nestingJobs.length,
        'nestingPlanCount': nestingPlans.length,
        'mechanicalAssemblyCount': mechanicalAssemblies.length,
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
        formatVersion != 4 &&
        formatVersion != 5 &&
        formatVersion != 6 &&
        formatVersion != 7 &&
        formatVersion != 8) {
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
                    : formatVersion == 5
                        ? kBackupLegacyV5SchemaVersion
                        : formatVersion == 6
                            ? kBackupLegacyV6SchemaVersion
                            : formatVersion == 7
                                ? kBackupLegacyV7SchemaVersion
                                : formatVersion == 8
                                    ? kBackupLegacyV8SchemaVersion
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
    // Phase 06 counts are optional only because v1…v5 files never had them.
    final int? customerCount = _optionalInt(manifestRaw, 'customerCount');
    final int? quotationCount = _optionalInt(manifestRaw, 'quotationCount');
    final int? quoteLineCount = _optionalInt(manifestRaw, 'quoteLineCount');
    final int? invoiceCount = _optionalInt(manifestRaw, 'invoiceCount');
    final int? serviceLinkCount = _optionalInt(manifestRaw, 'serviceLinkCount');
    final int? machineCount = _optionalInt(manifestRaw, 'machineCount');
    final int? investigationCount =
        _optionalInt(manifestRaw, 'investigationCount');
    final int? inspectionCount = _optionalInt(manifestRaw, 'inspectionCount');
    final int? serviceRecordCount =
        _optionalInt(manifestRaw, 'serviceRecordCount');
    final int? scheduleCount = _optionalInt(manifestRaw, 'scheduleCount');
    // Phase 08 counts are optional only because v1…v7 files never had them.
    final int? modelDocumentCount =
        _optionalInt(manifestRaw, 'modelDocumentCount');
    final int? drawingDocumentCount =
        _optionalInt(manifestRaw, 'drawingDocumentCount');
    final int? drawingAnnotationCount =
        _optionalInt(manifestRaw, 'drawingAnnotationCount');
    final int? nestingJobCount = _optionalInt(manifestRaw, 'nestingJobCount');
    final int? nestingPlanCount = _optionalInt(manifestRaw, 'nestingPlanCount');
    final int? mechanicalAssemblyCount =
        _optionalInt(manifestRaw, 'mechanicalAssemblyCount');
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
    if (formatVersion < 6 &&
        (customerCount != null ||
            quotationCount != null ||
            quoteLineCount != null ||
            invoiceCount != null ||
            serviceLinkCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1…v5 manifest claims the Phase 06 sections',
      );
    }
    if (formatVersion < 7 &&
        (machineCount != null ||
            investigationCount != null ||
            inspectionCount != null ||
            serviceRecordCount != null ||
            scheduleCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1…v6 manifest claims the Phase 07 sections',
      );
    }
    if (formatVersion < 8 &&
        (modelDocumentCount != null ||
            drawingDocumentCount != null ||
            drawingAnnotationCount != null ||
            nestingJobCount != null ||
            nestingPlanCount != null)) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1…v7 manifest claims the Phase 08 sections',
      );
    }

    if (formatVersion < 9 && mechanicalAssemblyCount != null) {
      throw const BackupFormatException(
        BackupRejection.countMismatch,
        'v1…v8 manifest claims the Phase 09 section',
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
    if (formatVersion < 6 &&
        (contentsRaw.containsKey('customers') ||
            contentsRaw.containsKey('quotations') ||
            contentsRaw.containsKey('quoteLines') ||
            contentsRaw.containsKey('invoices') ||
            contentsRaw.containsKey('projectServiceLinks'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1…v5 contents carry the Phase 06 sections',
      );
    }
    if (formatVersion < 7 &&
        (contentsRaw.containsKey('machines') ||
            contentsRaw.containsKey('investigations') ||
            contentsRaw.containsKey('inspections') ||
            contentsRaw.containsKey('serviceRecords') ||
            contentsRaw.containsKey('maintenanceSchedules'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1…v6 contents carry the Phase 07 sections',
      );
    }
    if (formatVersion < 8 &&
        (contentsRaw.containsKey('modelDocuments') ||
            contentsRaw.containsKey('drawingDocuments') ||
            contentsRaw.containsKey('drawingAnnotations') ||
            contentsRaw.containsKey('nestingJobs') ||
            contentsRaw.containsKey('nestingPlans'))) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1…v7 contents carry the Phase 08 sections',
      );
    }
    if (formatVersion < 9 &&
        contentsRaw.containsKey('mechanicalAssemblies')) {
      throw const BackupFormatException(
        BackupRejection.invalidStructure,
        'v1…v8 contents carry the Phase 09 sections',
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

    // Phase 06 sections — v6 files only. Same null-vs-empty rule as the
    // sections above: an older file leaves the user's current customers,
    // quotations, invoices and links alone. Links resolve inside this file
    // only: a quotation whose project or customer, a line whose quotation,
    // an invoice whose quote/project/customer, or a service link whose
    // project points nowhere → refused.
    List<BackupCustomer>? customers;
    List<BackupQuotation>? quotations;
    List<BackupQuoteLine>? quoteLines;
    List<BackupInvoice>? invoices;
    List<BackupServiceLink>? serviceLinks;
    List<BackupMachine>? machines;
    List<BackupInvestigation>? investigations;
    List<BackupInspection>? inspections;
    List<BackupServiceRecord>? serviceRecords;
    List<BackupMaintenanceSchedule>? schedules;
    List<BackupModelDocument>? modelDocuments;
    List<BackupDrawingDocument>? drawingDocuments;
    List<BackupDrawingAnnotation>? drawingAnnotations;
    List<BackupNestingJob>? nestingJobs;
    List<BackupNestingPlan>? nestingPlans;
    List<BackupMechanicalAssembly>? mechanicalAssemblies;
    if (formatVersion >= 6) {
      final Object? customersRaw = contentsRaw['customers'];
      if (customersRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 06 customers section is required in v6',
        );
      }
      customers = <BackupCustomer>[];
      final Set<String> customerIds = <String>{};
      for (final Object? entry in customersRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a customer entry is not an object',
          );
        }
        final BackupCustomer c = _parseCustomer(entry);
        if (!customerIds.add(c.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateQuoteId, 'customer ${c.id}');
        }
        customers.add(c);
      }

      final Object? quotesRaw = contentsRaw['quotations'];
      if (quotesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 06 quotations section is required in v6',
        );
      }
      quotations = <BackupQuotation>[];
      final Set<String> quoteIds = <String>{};
      for (final Object? entry in quotesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a quotation entry is not an object',
          );
        }
        final BackupQuotation q = _parseQuotation(entry);
        if (!quoteIds.add(q.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateQuoteId, 'quotation ${q.id}');
        }
        if (q.projectId != null && !seenIds.contains(q.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'quotation ${q.id} references unknown project ${q.projectId}',
          );
        }
        if (q.customerId != null && !customerIds.contains(q.customerId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'quotation ${q.id} references unknown customer ${q.customerId}',
          );
        }
        quotations.add(q);
      }

      final Object? linesRaw = contentsRaw['quoteLines'];
      if (linesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 06 quoteLines section is required in v6',
        );
      }
      quoteLines = <BackupQuoteLine>[];
      final Set<String> lineIds = <String>{};
      for (final Object? entry in linesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a quote line entry is not an object',
          );
        }
        final BackupQuoteLine l = _parseQuoteLine(entry);
        if (!lineIds.add(l.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateQuoteId, 'quote line ${l.id}');
        }
        if (!quoteIds.contains(l.quoteId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'quote line ${l.id} references unknown quotation ${l.quoteId}',
          );
        }
        quoteLines.add(l);
      }

      final Object? invoicesRaw = contentsRaw['invoices'];
      if (invoicesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 06 invoices section is required in v6',
        );
      }
      invoices = <BackupInvoice>[];
      final Set<String> invoiceIds = <String>{};
      for (final Object? entry in invoicesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'an invoice entry is not an object',
          );
        }
        final BackupInvoice v = _parseInvoice(entry);
        if (!invoiceIds.add(v.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateQuoteId, 'invoice ${v.id}');
        }
        if (v.quoteId != null && !quoteIds.contains(v.quoteId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'invoice ${v.id} references unknown quotation ${v.quoteId}',
          );
        }
        if (v.projectId != null && !seenIds.contains(v.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'invoice ${v.id} references unknown project ${v.projectId}',
          );
        }
        if (v.customerId != null && !customerIds.contains(v.customerId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'invoice ${v.id} references unknown customer ${v.customerId}',
          );
        }
        invoices.add(v);
      }

      final Object? linksRaw = contentsRaw['projectServiceLinks'];
      if (linksRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 06 projectServiceLinks section is required in v6',
        );
      }
      serviceLinks = <BackupServiceLink>[];
      final Set<String> linkIds = <String>{};
      for (final Object? entry in linksRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a service link entry is not an object',
          );
        }
        final BackupServiceLink l = _parseServiceLink(entry);
        if (!linkIds.add(l.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateQuoteId, 'service link ${l.id}');
        }
        if (!seenIds.contains(l.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidQuoteRecord,
            'service link ${l.id} references unknown project ${l.projectId}',
          );
        }
        serviceLinks.add(l);
      }
    }

    // Phase 07 sections — v7 files only. Same null-vs-empty rule as every
    // phase before: absent section = keep current, present = replace.
    if (formatVersion >= 7) {
      final Object? machinesRaw = contentsRaw['machines'];
      if (machinesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 07 machines section is required in v7',
        );
      }
      machines = <BackupMachine>[];
      final Set<String> machineIds = <String>{};
      for (final Object? entry in machinesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a machine entry is not an object',
          );
        }
        final BackupMachine m = _parseMachine(entry);
        if (!machineIds.add(m.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateMachineId, 'machine ${m.id}');
        }
        machines.add(m);
      }

      final Object? investigationsRaw = contentsRaw['investigations'];
      if (investigationsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 07 investigations section is required in v7',
        );
      }
      investigations = <BackupInvestigation>[];
      final Set<String> investigationIds = <String>{};
      for (final Object? entry in investigationsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'an investigation entry is not an object',
          );
        }
        final BackupInvestigation i = _parseInvestigation(entry);
        if (!investigationIds.add(i.id)) {
          throw BackupFormatException(BackupRejection.duplicateMachineId,
              'investigation ${i.id}');
        }
        if (i.machineId != null && !machineIds.contains(i.machineId)) {
          throw BackupFormatException(
            BackupRejection.invalidMachineRecord,
            'investigation ${i.id} references unknown machine '
                '${i.machineId}',
          );
        }
        investigations.add(i);
      }

      final Object? inspectionsRaw = contentsRaw['inspections'];
      if (inspectionsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 07 inspections section is required in v7',
        );
      }
      inspections = <BackupInspection>[];
      final Set<String> inspectionIds = <String>{};
      for (final Object? entry in inspectionsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'an inspection entry is not an object',
          );
        }
        final BackupInspection i = _parseInspection(entry);
        if (!inspectionIds.add(i.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateMachineId, 'inspection ${i.id}');
        }
        if (!machineIds.contains(i.machineId)) {
          throw BackupFormatException(
            BackupRejection.invalidMachineRecord,
            'inspection ${i.id} references unknown machine ${i.machineId}',
          );
        }
        inspections.add(i);
      }

      final Object? serviceRaw = contentsRaw['serviceRecords'];
      if (serviceRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 07 serviceRecords section is required in v7',
        );
      }
      serviceRecords = <BackupServiceRecord>[];
      final Set<String> serviceIds = <String>{};
      final Set<String> stockIds = <String>{
        for (final BackupStockItem si in stockItems ?? <BackupStockItem>[])
          si.id,
      };
      for (final Object? entry in serviceRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a service record entry is not an object',
          );
        }
        final BackupServiceRecord r = _parseServiceRecord(entry);
        if (!serviceIds.add(r.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateMachineId, 'service record ${r.id}');
        }
        if (!machineIds.contains(r.machineId)) {
          throw BackupFormatException(
            BackupRejection.invalidMachineRecord,
            'service record ${r.id} references unknown machine '
                '${r.machineId}',
          );
        }
        if (r.projectId != null && !seenIds.contains(r.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidMachineRecord,
            'service record ${r.id} references unknown project '
                '${r.projectId}',
          );
        }
        for (final BackupServicePart part in r.parts) {
          if (!stockIds.contains(part.stockItemId)) {
            throw BackupFormatException(
              BackupRejection.invalidMachineRecord,
              'service part ${part.id} references unknown stock item '
                  '${part.stockItemId}',
            );
          }
        }
        serviceRecords.add(r);
      }

      final Object? schedulesRaw = contentsRaw['maintenanceSchedules'];
      if (schedulesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 07 maintenanceSchedules section is required in v7',
        );
      }
      schedules = <BackupMaintenanceSchedule>[];
      final Set<String> scheduleIds = <String>{};
      for (final Object? entry in schedulesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a schedule entry is not an object',
          );
        }
        final BackupMaintenanceSchedule sc = _parseSchedule(entry);
        if (!scheduleIds.add(sc.id)) {
          throw BackupFormatException(
              BackupRejection.duplicateMachineId, 'schedule ${sc.id}');
        }
        if (!machineIds.contains(sc.machineId)) {
          throw BackupFormatException(
            BackupRejection.invalidMachineRecord,
            'schedule ${sc.id} references unknown machine ${sc.machineId}',
          );
        }
        schedules.add(sc);
      }
    }

    // Phase 08 sections — v8 files only. Same null-vs-empty rule as
    // every phase before: absent section = keep current, present =
    // replace. Referential links (project, document, job) must resolve
    // inside this file so a restore never writes a dangling row.
    if (formatVersion >= 8) {
      final Object? modelDocsRaw = contentsRaw['modelDocuments'];
      if (modelDocsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 08 modelDocuments section is required in v8',
        );
      }
      modelDocuments = <BackupModelDocument>[];
      final Set<String> modelDocIds = <String>{};
      for (final Object? entry in modelDocsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a model document entry is not an object',
          );
        }
        final BackupModelDocument m = _parseModelDocument(entry);
        if (!modelDocIds.add(m.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase08Id, 'model document ${m.id}');
        }
        if (m.projectId != null && !seenIds.contains(m.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'model document ${m.id} references unknown project '
                '${m.projectId}',
          );
        }
        modelDocuments.add(m);
      }

      final Object? drawingDocsRaw = contentsRaw['drawingDocuments'];
      if (drawingDocsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 08 drawingDocuments section is required in v8',
        );
      }
      drawingDocuments = <BackupDrawingDocument>[];
      final Set<String> drawingDocIds = <String>{};
      for (final Object? entry in drawingDocsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a drawing document entry is not an object',
          );
        }
        final BackupDrawingDocument d = _parseDrawingDocument(entry);
        if (!drawingDocIds.add(d.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase08Id, 'drawing document ${d.id}');
        }
        if (d.projectId != null && !seenIds.contains(d.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'drawing document ${d.id} references unknown project '
                '${d.projectId}',
          );
        }
        drawingDocuments.add(d);
      }

      final Object? annosRaw = contentsRaw['drawingAnnotations'];
      if (annosRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 08 drawingAnnotations section is required in v8',
        );
      }
      drawingAnnotations = <BackupDrawingAnnotation>[];
      final Set<String> annoIds = <String>{};
      for (final Object? entry in annosRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a drawing annotation entry is not an object',
          );
        }
        final BackupDrawingAnnotation a = _parseDrawingAnnotation(entry);
        if (!annoIds.add(a.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase08Id, 'annotation ${a.id}');
        }
        if (!drawingDocIds.contains(a.documentId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'annotation ${a.id} references unknown document '
                '${a.documentId}',
          );
        }
        if (a.projectId != null && !seenIds.contains(a.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'annotation ${a.id} references unknown project ${a.projectId}',
          );
        }
        drawingAnnotations.add(a);
      }

      final Object? jobsRaw = contentsRaw['nestingJobs'];
      if (jobsRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 08 nestingJobs section is required in v8',
        );
      }
      nestingJobs = <BackupNestingJob>[];
      final Set<String> jobIds = <String>{};
      for (final Object? entry in jobsRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a nesting job entry is not an object',
          );
        }
        final BackupNestingJob j = _parseNestingJob(entry);
        if (!jobIds.add(j.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase08Id, 'nesting job ${j.id}');
        }
        if (j.projectId != null && !seenIds.contains(j.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'nesting job ${j.id} references unknown project ${j.projectId}',
          );
        }
        nestingJobs.add(j);
      }

      final Object? plansRaw = contentsRaw['nestingPlans'];
      if (plansRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 08 nestingPlans section is required in v8',
        );
      }
      nestingPlans = <BackupNestingPlan>[];
      final Set<String> planIds = <String>{};
      for (final Object? entry in plansRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a nesting plan entry is not an object',
          );
        }
        final BackupNestingPlan pl = _parseNestingPlan(entry);
        if (!planIds.add(pl.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase08Id, 'nesting plan ${pl.id}');
        }
        if (!jobIds.contains(pl.jobId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase08Record,
            'nesting plan ${pl.id} references unknown job ${pl.jobId}',
          );
        }
        nestingPlans.add(pl);
      }
    }

    // Phase 09 section — v9 files only. Same null-vs-empty rule:
    // absent = keep current, present = replace. The project link must
    // resolve inside this file, and the stored document must be a
    // structurally valid assembly — a backup never resurrects a
    // dangling or malformed record.
    if (formatVersion >= 9) {
      final Object? assembliesRaw = contentsRaw['mechanicalAssemblies'];
      if (assembliesRaw is! List) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'the Phase 09 mechanicalAssemblies section is required in v9',
        );
      }
      mechanicalAssemblies = <BackupMechanicalAssembly>[];
      final Set<String> assemblyIds = <String>{};
      for (final Object? entry in assembliesRaw) {
        if (entry is! Map<String, Object?>) {
          throw const BackupFormatException(
            BackupRejection.invalidStructure,
            'a mechanical assembly entry is not an object',
          );
        }
        final BackupMechanicalAssembly m =
            _parseMechanicalAssembly(entry);
        if (!assemblyIds.add(m.id)) {
          throw BackupFormatException(
              BackupRejection.duplicatePhase09Id,
              'mechanical assembly ${m.id}');
        }
        if (m.projectId != null && !seenIds.contains(m.projectId)) {
          throw BackupFormatException(
            BackupRejection.invalidPhase09Record,
            'mechanical assembly ${m.id} references unknown project '
                '${m.projectId}',
          );
        }
        mechanicalAssemblies.add(m);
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

    if (formatVersion >= 6) {
      // v6 files must record the Phase 06 counts — same rule as above.
      if (customerCount == null ||
          quotationCount == null ||
          quoteLineCount == null ||
          invoiceCount == null ||
          serviceLinkCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 06 counts are required in v6',
        );
      }
      if (customerCount != customers!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $customerCount customers, found ${customers.length}',
        );
      }
      if (quotationCount != quotations!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $quotationCount quotations, found ${quotations.length}',
        );
      }
      if (quoteLineCount != quoteLines!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $quoteLineCount quote lines, found ${quoteLines.length}',
        );
      }
      if (invoiceCount != invoices!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $invoiceCount invoices, found ${invoices.length}',
        );
      }
      if (serviceLinkCount != serviceLinks!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $serviceLinkCount service links, '
              'found ${serviceLinks.length}',
        );
      }
    }

    if (formatVersion >= 7) {
      // v7 files must record the Phase 07 counts — same rule as above.
      if (machineCount == null ||
          investigationCount == null ||
          inspectionCount == null ||
          serviceRecordCount == null ||
          scheduleCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 07 counts are required in v7',
        );
      }
      if (machineCount != machines!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $machineCount machines, found ${machines.length}',
        );
      }
      if (investigationCount != investigations!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $investigationCount investigations, found '
              '${investigations.length}',
        );
      }
      if (inspectionCount != inspections!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $inspectionCount inspections, found '
              '${inspections.length}',
        );
      }
      if (serviceRecordCount != serviceRecords!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $serviceRecordCount service records, found '
              '${serviceRecords.length}',
        );
      }
      if (scheduleCount != schedules!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $scheduleCount schedules, found ${schedules.length}',
        );
      }
    }

    if (formatVersion >= 8) {
      // v8 files must record the Phase 08 counts — same rule as above.
      if (modelDocumentCount == null ||
          drawingDocumentCount == null ||
          drawingAnnotationCount == null ||
          nestingJobCount == null ||
          nestingPlanCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 08 counts are required in v8',
        );
      }
      if (modelDocumentCount != modelDocuments!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $modelDocumentCount model documents, found '
              '${modelDocuments.length}',
        );
      }
      if (drawingDocumentCount != drawingDocuments!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $drawingDocumentCount drawing documents, found '
              '${drawingDocuments.length}',
        );
      }
      if (drawingAnnotationCount != drawingAnnotations!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $drawingAnnotationCount drawing annotations, found '
              '${drawingAnnotations.length}',
        );
      }
      if (nestingJobCount != nestingJobs!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $nestingJobCount nesting jobs, found '
              '${nestingJobs.length}',
        );
      }
      if (nestingPlanCount != nestingPlans!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $nestingPlanCount nesting plans, found '
              '${nestingPlans.length}',
        );
      }
    }
    if (formatVersion >= 9) {
      if (mechanicalAssemblyCount == null) {
        throw const BackupFormatException(
          BackupRejection.invalidStructure,
          'manifest Phase 09 count is required in v9',
        );
      }
      if (mechanicalAssemblyCount != mechanicalAssemblies!.length) {
        throw BackupFormatException(
          BackupRejection.countMismatch,
          'manifest says $mechanicalAssemblyCount mechanical assemblies, '
              'found ${mechanicalAssemblies.length}',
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
      customers: customers,
      quotations: quotations,
      quoteLines: quoteLines,
      invoices: invoices,
      serviceLinks: serviceLinks,
      machines: machines,
      investigations: investigations,
      inspections: inspections,
      serviceRecords: serviceRecords,
      schedules: schedules,
      modelDocuments: modelDocuments,
      drawingDocuments: drawingDocuments,
      drawingAnnotations: drawingAnnotations,
      nestingJobs: nestingJobs,
      nestingPlans: nestingPlans,
      mechanicalAssemblies: mechanicalAssemblies,
    );
  }

  /// Phase 08 helpers — nullable id / defaulted numeric fields with the
  /// same strictness family as the _p6 helpers (a value that is present
  /// but the wrong type or out of range is refused, never coerced).
  static String? _p6IdOrNull(Object? v, String field) {
    if (v == null) return null;
    return _p6Id(v, field);
  }

  static int _p6IntOr(Object? v, int fallback, String field,
      {int min = 0, int max = 1000000000000000}) {
    if (v == null) return fallback;
    if (v is! int || v < min || v > max) {
      throw BackupFormatException(BackupRejection.invalidPhase08Record, field);
    }
    return v;
  }

  static double _p6DoubleOr(Object? v, double fallback, String field,
      {double min = 0, double max = 1000000000}) {
    if (v == null) return fallback;
    if (v is! num || v.isNaN || v < min || v > max) {
      throw BackupFormatException(BackupRejection.invalidPhase08Record, field);
    }
    return v.toDouble();
  }

  static BackupMechanicalAssembly _parseMechanicalAssembly(
      Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'mechanical assembly');
    final String name =
        _p6Text(entry['name'], 'mechanical assembly name', maxLen: 120);
    final int revision = _p6IntOr(entry['revision'], 1,
        'mechanical assembly revision',
        min: 0, max: 1000000);
    final Object? docRaw = entry['documentJson'];
    if (docRaw is! String || docRaw.isEmpty || docRaw.length > 4000000) {
      throw const BackupFormatException(
          BackupRejection.invalidPhase09Record,
          'mechanical assembly documentJson');
    }
    final String? projectId = _p6IdOrNull(entry['projectId'],
        'mechanical assembly projectId');
    try {
      final Object? decoded = jsonDecode(docRaw);
      if (decoded is! Map<String, Object?>) throw const FormatException();
      final MechanicalAssembly doc = MechanicalAssembly.fromJson(decoded);
      if (doc.id != id || doc.name != name || doc.revision != revision ||
          doc.projectId != projectId) {
        throw const FormatException('assembly metadata mismatch');
      }
    } on Object {
      throw const BackupFormatException(
          BackupRejection.invalidPhase09Record,
          'invalid mechanical assembly document or inconsistent metadata');
    }
    return BackupMechanicalAssembly(
      id: id,
      projectId: projectId,
      name: name,
      revision: revision,
      documentJson: docRaw,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'mechanicalAssemblies.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'mechanicalAssemblies.updatedAt'),
    );
  }

  static BackupModelDocument _parseModelDocument(Map<String, Object?> entry) {
    return BackupModelDocument(
      id: _p6Id(entry['id'], 'model document'),
      projectId: _p6IdOrNull(entry['projectId'], 'model document projectId'),
      name: _p6Text(entry['name'], 'model document name', maxLen: 120),
      family: _p6Text(entry['family'] ?? '', 'model document family',
          maxLen: 40, allowEmpty: true),
      sourceKind:
          _p6Text(entry['sourceKind'] ?? 'imported', 'model document sourceKind',
              maxLen: 20),
      filePath: _p6Text(entry['filePath'] ?? '', 'model document filePath',
          maxLen: 1024, allowEmpty: true),
      originalFileName: _p6TextOrNull(entry['originalFileName'],
          'model document originalFileName',
          maxLen: 512),
      licence: _p6Text(entry['licence'] ?? '', 'model document licence',
          maxLen: 500, allowEmpty: true),
      attribution:
          _p6Text(entry['attribution'] ?? '', 'model document attribution',
              maxLen: 500, allowEmpty: true),
      geometryRevision:
          _p6Text(entry['geometryRevision'] ?? '', 'model document revision',
              maxLen: 40, allowEmpty: true),
      triangleCount: _p6IntOr(entry['triangleCount'], 0,
          'model document triangleCount', min: 0, max: 1000000000),
      byteSize: _p6IntOr(entry['byteSize'], 0, 'model document byteSize',
          min: 0, max: 100000000000),
      componentCount: _p6IntOr(entry['componentCount'], 0,
          'model document componentCount', min: 0, max: 100000),
      technicalReviewStatus: _p6Text(
          entry['technicalReviewStatus'] ?? 'pending-technical-review',
          'model document technicalReviewStatus',
          maxLen: 60),
      lastExportPath: _p6TextOrNull(entry['lastExportPath'],
          'model document lastExportPath',
          maxLen: 1024),
      createdAt: _requireTimestamp(entry['createdAt'], 'modelDocuments.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'modelDocuments.updatedAt'),
    );
  }

  static BackupDrawingDocument _parseDrawingDocument(
      Map<String, Object?> entry) {
    final String sourceKind =
        _p6Text(entry['sourceKind'] ?? 'image', 'drawing document sourceKind',
            maxLen: 10);
    if (sourceKind != 'pdf' && sourceKind != 'image' && sourceKind != 'photo') {
      throw BackupFormatException(BackupRejection.invalidPhase08Record,
          'drawing document sourceKind $sourceKind');
    }
    return BackupDrawingDocument(
      id: _p6Id(entry['id'], 'drawing document'),
      projectId: _p6IdOrNull(entry['projectId'], 'drawing document projectId'),
      title: _p6Text(entry['title'], 'drawing document title', maxLen: 200),
      sourceKind: sourceKind,
      originalPath:
          _p6Text(entry['originalPath'] ?? '', 'drawing document originalPath',
              maxLen: 1024, allowEmpty: true),
      originalBytes: _p6IntOr(entry['originalBytes'], 0,
          'drawing document originalBytes',
          min: 0, max: 100000000000),
      pageIndex: _p6IntOr(entry['pageIndex'], 0, 'drawing document pageIndex',
          min: 0, max: 100000),
      pageCount: _p6IntOr(entry['pageCount'], 1, 'drawing document pageCount',
          min: 1, max: 100000),
      widthPt: _p6DoubleOr(entry['widthPt'], 0, 'drawing document widthPt',
          min: 0, max: 1000000),
      heightPt: _p6DoubleOr(entry['heightPt'], 0, 'drawing document heightPt',
          min: 0, max: 1000000),
      calibrationJson: entry['calibrationJson'] is String
          ? entry['calibrationJson']! as String
          : null,
      lastExportPath: _p6TextOrNull(entry['lastExportPath'],
          'drawing document lastExportPath',
          maxLen: 1024),
      createdAt:
          _requireTimestamp(entry['createdAt'], 'drawingDocuments.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'drawingDocuments.updatedAt'),
    );
  }

  static BackupDrawingAnnotation _parseDrawingAnnotation(
      Map<String, Object?> entry) {
    final String kind =
        _p6Text(entry['kind'], 'drawing annotation kind', maxLen: 20);
    if (kind != 'dimension' &&
        kind != 'text' &&
        kind != 'line' &&
        kind != 'marker' &&
        kind != 'point') {
      throw BackupFormatException(
          BackupRejection.invalidPhase08Record, 'annotation kind $kind');
    }
    final String dataJson =
        _p6Text(entry['dataJson'], 'drawing annotation dataJson',
            maxLen: 200000);
    return BackupDrawingAnnotation(
      id: _p6Id(entry['id'], 'drawing annotation'),
      documentId: _p6Id(entry['documentId'], 'drawing annotation documentId'),
      projectId:
          _p6IdOrNull(entry['projectId'], 'drawing annotation projectId'),
      kind: kind,
      dataJson: dataJson,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'drawingAnnotations.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'drawingAnnotations.updatedAt'),
    );
  }

  static BackupNestingJob _parseNestingJob(Map<String, Object?> entry) {
    final String inputJson =
        _p6Text(entry['inputJson'], 'nesting job inputJson', maxLen: 2000000);
    return BackupNestingJob(
      id: _p6Id(entry['id'], 'nesting job'),
      projectId: _p6IdOrNull(entry['projectId'], 'nesting job projectId'),
      name: _p6Text(entry['name'], 'nesting job name', maxLen: 200),
      units: _p6Text(entry['units'] ?? 'mm', 'nesting job units', maxLen: 10),
      inputJson: inputJson,
      provenanceJson: entry['provenanceJson'] is String
          ? entry['provenanceJson']! as String
          : null,
      createdAt: _requireTimestamp(entry['createdAt'], 'nestingJobs.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'nestingJobs.updatedAt'),
    );
  }

  static BackupNestingPlan _parseNestingPlan(Map<String, Object?> entry) {
    return BackupNestingPlan(
      id: _p6Id(entry['id'], 'nesting plan'),
      jobId: _p6Id(entry['jobId'], 'nesting plan jobId'),
      planJson: _p6Text(entry['planJson'], 'nesting plan planJson',
          maxLen: 4000000),
      strategy: _p6Text(entry['strategy'] ?? '', 'nesting plan strategy',
          maxLen: 80, allowEmpty: true),
      complete: (entry['complete'] ?? false) as bool,
      unplacedCount: _p6IntOr(entry['unplacedCount'], 0,
          'nesting plan unplacedCount',
          min: 0, max: 1000000),
      utilization: _p6DoubleOr(entry['utilization'], 0,
          'nesting plan utilization',
          min: 0, max: 10),
      createdAt: _requireTimestamp(entry['createdAt'], 'nestingPlans.createdAt'),
    );
  }

  static BackupMachine _parseMachine(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'machine');
    final String assetId = _p6Text(entry['assetId'], 'machine assetId',
        maxLen: 60);
    final String name = _p6Text(entry['name'], 'machine name', maxLen: 120);
    final String family = _p6Text(entry['family'], 'machine family',
        maxLen: 20);
    if (family != 'pump' &&
        family != 'compressor' &&
        family != 'fan' &&
        family != 'gearbox' &&
        family != 'conveyor' &&
        family != 'hydraulic') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'machine family $family');
    }
    return BackupMachine(
      id: id,
      assetId: assetId,
      name: name,
      family: family,
      manufacturer:
          _p6Text(entry['manufacturer'] ?? '', 'machine manufacturer',
              maxLen: 120, allowEmpty: true),
      model: _p6Text(entry['model'] ?? '', 'machine model',
          maxLen: 120, allowEmpty: true),
      serialNumber:
          _p6Text(entry['serialNumber'] ?? '', 'machine serialNumber',
              maxLen: 120, allowEmpty: true),
      location: _p6Text(entry['location'] ?? '', 'machine location',
          maxLen: 200, allowEmpty: true),
      installDate: _p6TimeOrNull(entry['installDate'], 'machine.installDate'),
      ratedRpm: _p6IntOrNull(entry['ratedRpm'], 'machine ratedRpm',
          min: 0, max: 10000000),
      ratedPower: _p6Text(entry['ratedPower'] ?? '', 'machine ratedPower',
          maxLen: 60, allowEmpty: true),
      nameplateJson:
          _p6Text(entry['nameplateJson'] ?? '', 'machine nameplateJson',
              maxLen: 20000, allowEmpty: true),
      defaultIntervalDays: _p6IntOrNull(entry['defaultIntervalDays'],
          'machine defaultIntervalDays', min: 1, max: 36500),
      notes: _p6Text(entry['notes'] ?? '', 'machine notes',
          maxLen: 4000, allowEmpty: true),
      archivedAt: _p6TimeOrNull(entry['archivedAt'], 'machine.archivedAt'),
      createdAt: _requireTimestamp(entry['createdAt'], 'machines.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'machines.updatedAt'),
    );
  }

  static BackupInvestigation _parseInvestigation(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'investigation');
    final String status =
        _p6Text(entry['status'], 'investigation status', maxLen: 20);
    if (status != 'open' && status != 'closed') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'investigation $status');
    }
    return BackupInvestigation(
      id: id,
      machineId: _p6TextOrNull(entry['machineId'], 'investigation machineId',
          maxLen: 60),
      family: _p6Text(entry['family'], 'investigation family', maxLen: 20),
      symptom: _p6Text(entry['symptom'], 'investigation symptom', maxLen: 40),
      component: _p6Text(entry['component'] ?? '', 'investigation component',
          maxLen: 80, allowEmpty: true),
      title: _p6Text(entry['title'] ?? '', 'investigation title',
          maxLen: 200, allowEmpty: true),
      answersJson: _p6Text(entry['answersJson'] ?? '', 'investigation answers',
          maxLen: 40000, allowEmpty: true),
      status: status,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'investigations.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'investigations.updatedAt'),
    );
  }

  static BackupInspection _parseInspection(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'inspection');
    final String status =
        _p6Text(entry['status'], 'inspection status', maxLen: 20);
    if (status != 'in_progress' && status != 'complete') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'inspection $status');
    }
    final Object? itemsRaw = entry['items'];
    if (itemsRaw is! List) {
      throw const BackupFormatException(
          BackupRejection.invalidStructure, 'inspection items is not a list');
    }
    final List<BackupInspectionItem> items = <BackupInspectionItem>[];
    for (final Object? raw in itemsRaw) {
      if (raw is! Map<String, Object?>) {
        throw const BackupFormatException(
            BackupRejection.invalidStructure, 'an item entry is not an object');
      }
      final String outcome =
          _p6Text(raw['outcome'], 'inspection item outcome', maxLen: 30);
      if (outcome != 'satisfactory' &&
          outcome != 'requires_attention' &&
          outcome != 'not_inspected' &&
          outcome != 'not_applicable') {
        throw BackupFormatException(
            BackupRejection.invalidMachineRecord, 'item outcome $outcome');
      }
      items.add(BackupInspectionItem(
        id: _p6Id(raw['id'], 'inspection item'),
        itemKey: _p6Text(raw['itemKey'], 'inspection itemKey', maxLen: 80),
        outcome: outcome,
        note: _p6Text(raw['note'] ?? '', 'inspection item note',
            maxLen: 4000, allowEmpty: true),
        attachmentId: _p6TextOrNull(raw['attachmentId'], 'item attachmentId',
            maxLen: 60),
        unresolved: _p6Bool(raw['unresolved'] ?? false, 'item unresolved'),
        sortOrder: _p6Int(raw['sortOrder'] ?? 0, 'item sortOrder',
            min: 0, max: 100000),
      ));
    }
    return BackupInspection(
      id: id,
      machineId: _p6Text(entry['machineId'], 'inspection machineId',
          maxLen: 60),
      checklistKey:
          _p6Text(entry['checklistKey'], 'inspection checklistKey',
              maxLen: 80),
      status: status,
      startedAt:
          _requireTimestamp(entry['startedAt'], 'inspections.startedAt'),
      completedAt:
          _p6TimeOrNull(entry['completedAt'], 'inspections.completedAt'),
      items: items,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'inspections.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'inspections.updatedAt'),
    );
  }

  static BackupServiceRecord _parseServiceRecord(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'service record');
    final String serviceType =
        _p6Text(entry['serviceType'], 'service serviceType', maxLen: 20);
    if (serviceType != 'preventive' &&
        serviceType != 'corrective' &&
        serviceType != 'inspection' &&
        serviceType != 'other') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'serviceType $serviceType');
    }
    final Object? partsRaw = entry['parts'];
    if (partsRaw is! List) {
      throw const BackupFormatException(
          BackupRejection.invalidStructure, 'service parts is not a list');
    }
    final List<BackupServicePart> parts = <BackupServicePart>[];
    for (final Object? raw in partsRaw) {
      if (raw is! Map<String, Object?>) {
        throw const BackupFormatException(
            BackupRejection.invalidStructure, 'a part entry is not an object');
      }
      parts.add(BackupServicePart(
        id: _p6Id(raw['id'], 'service part'),
        stockItemId:
            _p6Text(raw['stockItemId'], 'part stockItemId', maxLen: 60),
        quantity: _p6Int(raw['quantity'] ?? 1, 'part quantity',
            min: 1, max: 1000000),
        unitCostMinor: _p6IntOrNull(raw['unitCostMinor'], 'part unitCostMinor'),
        note: _p6Text(raw['note'] ?? '', 'part note',
            maxLen: 2000, allowEmpty: true),
        createdAt: _requireTimestamp(raw['createdAt'], 'parts.createdAt'),
      ));
    }
    return BackupServiceRecord(
      id: id,
      machineId: _p6Text(entry['machineId'], 'service machineId', maxLen: 60),
      serviceDate:
          _requireTimestamp(entry['serviceDate'], 'service.serviceDate'),
      serviceType: serviceType,
      reportedIssue: _p6Text(entry['reportedIssue'] ?? '',
          'service reportedIssue', maxLen: 4000, allowEmpty: true),
      workPerformed: _p6Text(entry['workPerformed'] ?? '', 'service work',
          maxLen: 8000, allowEmpty: true),
      observations: _p6Text(entry['observations'] ?? '', 'service observations',
          maxLen: 4000, allowEmpty: true),
      findings: _p6Text(entry['findings'] ?? '', 'service findings',
          maxLen: 4000, allowEmpty: true),
      unresolved: _p6Text(entry['unresolved'] ?? '', 'service unresolved',
          maxLen: 4000, allowEmpty: true),
      nextServiceDate:
          _p6TimeOrNull(entry['nextServiceDate'], 'service.nextServiceDate'),
      projectId: _p6TextOrNull(entry['projectId'], 'service projectId',
          maxLen: 60),
      technician: _p6Text(entry['technician'] ?? '', 'service technician',
          maxLen: 120, allowEmpty: true),
      notes: _p6Text(entry['notes'] ?? '', 'service notes',
          maxLen: 4000, allowEmpty: true),
      labourMinor: _p6Int(entry['labourMinor'] ?? 0, 'service labourMinor'),
      partsMinor: _p6Int(entry['partsMinor'] ?? 0, 'service partsMinor'),
      otherMinor: _p6Int(entry['otherMinor'] ?? 0, 'service otherMinor'),
      currency: _p6Text(entry['currency'] ?? '', 'service currency',
          maxLen: 3, allowEmpty: true),
      parts: parts,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'serviceRecords.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'serviceRecords.updatedAt'),
    );
  }

  static BackupMaintenanceSchedule _parseSchedule(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'schedule');
    final String kind = _p6Text(entry['kind'], 'schedule kind', maxLen: 20);
    if (kind != 'once' && kind != 'recurring') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'schedule kind $kind');
    }
    final String status =
        _p6Text(entry['status'], 'schedule status', maxLen: 20);
    if (status != 'pending' &&
        status != 'completed' &&
        status != 'cancelled') {
      throw BackupFormatException(
          BackupRejection.invalidMachineRecord, 'schedule status $status');
    }
    return BackupMaintenanceSchedule(
      id: id,
      machineId: _p6Text(entry['machineId'], 'schedule machineId', maxLen: 60),
      name: _p6Text(entry['name'], 'schedule name', maxLen: 120),
      kind: kind,
      dueDate: _requireTimestamp(entry['dueDate'], 'schedule.dueDate'),
      intervalDays: _p6IntOrNull(entry['intervalDays'], 'schedule intervalDays',
          min: 1, max: 36500),
      status: status,
      notifyEnabled:
          _p6Bool(entry['notifyEnabled'] ?? true, 'schedule notifyEnabled'),
      lastNotifiedDate:
          _p6TimeOrNull(entry['lastNotifiedDate'], 'schedule.lastNotified'),
      completedAt: _p6TimeOrNull(entry['completedAt'], 'schedule.completedAt'),
      createdAt:
          _requireTimestamp(entry['createdAt'], 'schedules.createdAt'),
      updatedAt:
          _requireTimestamp(entry['updatedAt'], 'schedules.updatedAt'),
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
            kind != 'receive' &&
            // Phase 06 ledger kinds — accepted from v6 on; a v5 file never
            // carried them, and widening the set keeps old files readable.
            kind != 'return' &&
            kind != 'adjust' &&
            kind != 'transfer')) {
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
      cutJobId: cutJobId as String?,
      note: note,
      createdAt:
          _requireTimestamp(entry['createdAt'], 'stockMovements.createdAt'),
    );
  }

  // ── Phase 06 row parsers ─────────────────────────────────────────────────

  static String _p6Id(Object? v, String what) {
    if (v is! String || v.isEmpty || v.trim() != v || v.length > 64) {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, '$what id');
    }
    return v;
  }

  static String _p6Text(Object? v, String field,
      {required int maxLen, bool allowEmpty = false}) {
    if (v is! String || (!allowEmpty && v.isEmpty) || v.length > maxLen) {
      throw BackupFormatException(BackupRejection.invalidQuoteRecord, field);
    }
    return v;
  }

  static String? _p6TextOrNull(Object? v, String field, {required int maxLen}) {
    if (v == null) return null;
    if (v is! String || v.length > maxLen) {
      throw BackupFormatException(BackupRejection.invalidQuoteRecord, field);
    }
    return v;
  }

  static int _p6Int(Object? v, String field, {int min = 0, int max = 1000000000000000}) {
    if (v is! int || v < min || v > max) {
      throw BackupFormatException(BackupRejection.invalidQuoteRecord, field);
    }
    return v;
  }

  static int? _p6IntOrNull(Object? v, String field,
      {int min = 0, int max = 1000000000000000}) {
    if (v == null) return null;
    if (v is! int || v < min || v > max) {
      throw BackupFormatException(BackupRejection.invalidQuoteRecord, field);
    }
    return v;
  }

  static bool _p6Bool(Object? v, String field) {
    if (v is! bool) {
      throw BackupFormatException(BackupRejection.invalidQuoteRecord, field);
    }
    return v;
  }

  static DateTime? _p6TimeOrNull(Object? v, String field) {
    if (v == null) return null;
    return _requireTimestamp(v, field);
  }

  static BackupCustomer _parseCustomer(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'customer');
    final String name = _p6Text(entry['name'], 'customer name',
        maxLen: 120);
    final String notes =
        _p6Text(entry['notes'] ?? '', 'customer notes', maxLen: 4000, allowEmpty: true);
    return BackupCustomer(
      id: id,
      name: name,
      businessName:
          _p6TextOrNull(entry['businessName'], 'customer businessName', maxLen: 200),
      phone: _p6TextOrNull(entry['phone'], 'customer phone', maxLen: 60),
      email: _p6TextOrNull(entry['email'], 'customer email', maxLen: 200),
      address: _p6TextOrNull(entry['address'], 'customer address', maxLen: 600),
      notes: notes,
      createdAt: _requireTimestamp(entry['createdAt'], 'customers.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'customers.updatedAt'),
      archivedAt: _p6TimeOrNull(entry['archivedAt'], 'customers.archivedAt'),
    );
  }

  static BackupQuotation _parseQuotation(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'quotation');
    final String status = _p6Text(entry['status'], 'quotation status',
        maxLen: 20);
    if (status != 'draft' &&
        status != 'issued' &&
        status != 'accepted' &&
        status != 'rejected' &&
        status != 'superseded') {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'quotation status $status');
    }
    final String? number = _p6TextOrNull(entry['number'], 'quotation number',
        maxLen: 40);
    // Everything past a draft is an issued snapshot: the number is what
    // makes the document identifiable, so a non-draft row without one is
    // not a file this build wrote.
    if (status != 'draft' && (number == null || number.isEmpty)) {
      throw const BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'issued quotation has no number');
    }
    final String currency =
        _p6Text(entry['currency'], 'quotation currency', maxLen: 8);
    return BackupQuotation(
      id: id,
      projectId: _p6TextOrNull(entry['projectId'], 'quotation projectId',
          maxLen: 64),
      customerId: _p6TextOrNull(entry['customerId'], 'quotation customerId',
          maxLen: 64),
      groupId: _p6Text(entry['groupId'], 'quotation groupId', maxLen: 64),
      supersedesId:
          _p6TextOrNull(entry['supersedesId'], 'quotation supersedesId',
              maxLen: 64),
      number: number,
      revision: _p6Int(entry['revision'], 'quotation revision', min: 1, max: 100000),
      status: status,
      title: _p6Text(entry['title'] ?? '', 'quotation title',
          maxLen: 200, allowEmpty: true),
      currency: currency,
      taxRatePpm: _p6Int(entry['taxRatePpm'], 'quotation taxRatePpm',
          min: 0, max: 10000000),
      discountRatePpm: _p6Int(entry['discountRatePpm'], 'quotation discountRatePpm',
          min: 0, max: 10000000),
      overheadMinor: _p6Int(entry['overheadMinor'], 'quotation overheadMinor'),
      markupPpm: _p6Int(entry['markupPpm'], 'quotation markupPpm',
          min: 0, max: 10000000),
      validityDays: _p6Int(entry['validityDays'], 'quotation validityDays',
          min: 0, max: 3650),
      terms: _p6Text(entry['terms'] ?? '', 'quotation terms',
          maxLen: 8000, allowEmpty: true),
      subtotalMinor: _p6Int(entry['subtotalMinor'], 'quotation subtotalMinor'),
      discountMinor: _p6Int(entry['discountMinor'], 'quotation discountMinor'),
      taxMinor: _p6Int(entry['taxMinor'], 'quotation taxMinor'),
      totalMinor: _p6Int(entry['totalMinor'], 'quotation totalMinor'),
      costMinor: _p6Int(entry['costMinor'], 'quotation costMinor'),
      sourceOutdated: _p6Bool(entry['sourceOutdated'], 'quotation sourceOutdated'),
      issuedAt: _p6TimeOrNull(entry['issuedAt'], 'quotations.issuedAt'),
      customerSnapshotJson:
          _p6TextOrNull(entry['customerSnapshotJson'], 'quotation customerSnapshotJson',
              maxLen: 262144),
      workshopSnapshotJson:
          _p6TextOrNull(entry['workshopSnapshotJson'], 'quotation workshopSnapshotJson',
              maxLen: 262144),
      projectSnapshotJson:
          _p6TextOrNull(entry['projectSnapshotJson'], 'quotation projectSnapshotJson',
              maxLen: 65536),
      createdAt: _requireTimestamp(entry['createdAt'], 'quotations.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'quotations.updatedAt'),
    );
  }

  static BackupQuoteLine _parseQuoteLine(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'quote line');
    final String kind = _p6Text(entry['kind'], 'quote line kind', maxLen: 20);
    if (kind != 'material' &&
        kind != 'labour' &&
        kind != 'machine' &&
        kind != 'consumables' &&
        kind != 'finishing' &&
        kind != 'service' &&
        kind != 'other' &&
        kind != 'overhead') {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'quote line kind $kind');
    }
    final String? sourceKind =
        _p6TextOrNull(entry['sourceKind'], 'quote line sourceKind', maxLen: 30);
    if (sourceKind != null &&
        sourceKind != 'manual' &&
        sourceKind != 'fabrication_bom' &&
        sourceKind != 'cut_plan' &&
        sourceKind != 'stock_item' &&
        sourceKind != 'saved_part') {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'quote line sourceKind $sourceKind');
    }
    return BackupQuoteLine(
      id: id,
      quoteId: _p6Text(entry['quoteId'], 'quote line quoteId', maxLen: 64),
      kind: kind,
      description:
          _p6Text(entry['description'], 'quote line description', maxLen: 300),
      quantityMicros:
          _p6Int(entry['quantityMicros'], 'quote line quantityMicros'),
      unit: _p6Text(entry['unit'], 'quote line unit', maxLen: 24),
      unitPriceMinor:
          _p6Int(entry['unitPriceMinor'], 'quote line unitPriceMinor'),
      unitCostMinor:
          _p6IntOrNull(entry['unitCostMinor'], 'quote line unitCostMinor'),
      discountRatePpm:
          _p6Int(entry['discountRatePpm'], 'quote line discountRatePpm',
              min: 0, max: 10000000),
      currency: _p6Text(entry['currency'], 'quote line currency', maxLen: 8),
      sourceKind: sourceKind,
      sourceRefId:
          _p6TextOrNull(entry['sourceRefId'], 'quote line sourceRefId',
              maxLen: 64),
      sourceRevision:
          _p6TextOrNull(entry['sourceRevision'], 'quote line sourceRevision',
              maxLen: 200),
      sortOrder: _p6Int(entry['sortOrder'], 'quote line sortOrder'),
      createdAt: _requireTimestamp(entry['createdAt'], 'quoteLines.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'quoteLines.updatedAt'),
    );
  }

  static BackupInvoice _parseInvoice(Map<String, Object?> entry) {
    final String id = _p6Id(entry['id'], 'invoice');
    final String kind = _p6Text(entry['kind'], 'invoice kind', maxLen: 20);
    if (kind != 'invoice' && kind != 'receipt') {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'invoice kind $kind');
    }
    final String status =
        _p6Text(entry['status'], 'invoice status', maxLen: 20);
    if (status != 'recorded' && status != 'partial' && status != 'paid') {
      throw BackupFormatException(
          BackupRejection.invalidQuoteRecord, 'invoice status $status');
    }
    return BackupInvoice(
      id: id,
      kind: kind,
      number: _p6Text(entry['number'], 'invoice number', maxLen: 40),
      quoteId: _p6TextOrNull(entry['quoteId'], 'invoice quoteId', maxLen: 64),
      projectId:
          _p6TextOrNull(entry['projectId'], 'invoice projectId', maxLen: 64),
      customerId:
          _p6TextOrNull(entry['customerId'], 'invoice customerId', maxLen: 64),
      status: status,
      amountMinor: _p6Int(entry['amountMinor'], 'invoice amountMinor'),
      currency: _p6Text(entry['currency'], 'invoice currency', maxLen: 8),
      issuedDate:
          _requireTimestamp(entry['issuedDate'], 'invoices.issuedDate'),
      dueDate: _p6TimeOrNull(entry['dueDate'], 'invoices.dueDate'),
      paidDate: _p6TimeOrNull(entry['paidDate'], 'invoices.paidDate'),
      reference:
          _p6Text(entry['reference'] ?? '', 'invoice reference',
              maxLen: 200, allowEmpty: true),
      notes: _p6Text(entry['notes'] ?? '', 'invoice notes',
          maxLen: 4000, allowEmpty: true),
      sourceQuoteSnapshotJson:
          _p6TextOrNull(entry['sourceQuoteSnapshotJson'], 'invoice sourceQuoteSnapshotJson',
              maxLen: 262144),
      customerSnapshotJson:
          _p6TextOrNull(entry['customerSnapshotJson'], 'invoice customerSnapshotJson',
              maxLen: 262144),
      workshopSnapshotJson:
          _p6TextOrNull(entry['workshopSnapshotJson'], 'invoice workshopSnapshotJson',
              maxLen: 262144),
      createdAt: _requireTimestamp(entry['createdAt'], 'invoices.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'invoices.updatedAt'),
    );
  }

  static BackupServiceLink _parseServiceLink(Map<String, Object?> entry) {
    return BackupServiceLink(
      id: _p6Id(entry['id'], 'service link'),
      projectId:
          _p6Text(entry['projectId'], 'service link projectId', maxLen: 64),
      kind: _p6Text(entry['kind'] ?? 'other', 'service link kind',
          maxLen: 30, allowEmpty: false),
      label: _p6Text(entry['label'], 'service link label', maxLen: 120),
      refId: _p6TextOrNull(entry['refId'], 'service link refId', maxLen: 64),
      createdAt:
          _requireTimestamp(entry['createdAt'], 'projectServiceLinks.createdAt'),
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

    // Phase 06 workshop profile — optional keys. A v1…v5 file has none:
    // workshopPresent stays false and restore keeps the current profile.
    final bool workshopPresent = entry.containsKey('workshopName');
    String? text(String key, int maxLen) {
      final Object? v = entry[key];
      if (v == null) return null;
      if (v is! String || v.length > maxLen) {
        throw BackupFormatException(
            BackupRejection.invalidSettings, 'settings.$key');
      }
      return v;
    }

    int? whole(String key, int min, int max) {
      final Object? v = entry[key];
      if (v == null) return null;
      if (v is! int || v < min || v > max) {
        throw BackupFormatException(
            BackupRejection.invalidSettings, 'settings.$key');
      }
      return v;
    }

    return BackupSettings(
      unitSystem: unitSystem,
      onboardingCompleted: completed,
      createdAt: _requireTimestamp(entry['createdAt'], 'settings.createdAt'),
      updatedAt: _requireTimestamp(entry['updatedAt'], 'settings.updatedAt'),
      workshopPresent: workshopPresent,
      workshopName: text('workshopName', 120),
      workshopLogoPath: text('workshopLogoPath', 1000),
      workshopAddress: text('workshopAddress', 600),
      workshopPhone: text('workshopPhone', 60),
      workshopEmail: text('workshopEmail', 200),
      workshopTaxId: text('workshopTaxId', 100),
      defaultCurrency: text('defaultCurrency', 8),
      quotationTerms: text('quotationTerms', 8000),
      quoteValidityDays: whole('quoteValidityDays', 0, 3650),
      paymentInstructions: text('paymentInstructions', 4000),
      docQuotePrefix: text('docQuotePrefix', 20),
      docInvoicePrefix: text('docInvoicePrefix', 20),
      docReceiptPrefix: text('docReceiptPrefix', 20),
      docQuoteSeq: whole('docQuoteSeq', 0, 1000000000),
      docInvoiceSeq: whole('docInvoiceSeq', 0, 1000000000),
      docReceiptSeq: whole('docReceiptSeq', 0, 1000000000),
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
