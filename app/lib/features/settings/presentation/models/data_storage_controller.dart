/// The Data & Storage flow's state.
///
/// One screen, one flow, several coherent states — not five routes. The reference
/// (`Master_Visual_Design.html`, V4 `backup`, `export-preview`, `restore`,
/// `restore-error`, `restore-success`) describes the same journey; keeping it in
/// one controller means Back always lands somewhere sensible and an interrupted
/// flow cannot strand the user on a half-screen.
///
/// Every state here is reachable only from the one before it, and every failure
/// returns to a state where nothing has been written.
library;

import 'dart:typed_data';

import '../../../../data/repositories/backup_repository.dart';
import '../../../backup/domain/backup_format.dart';

/// Where the flow currently is.
enum DataStorageStage {
  /// The landing view: the two actions, what a backup contains, and the recovery
  /// snapshot line if one exists.
  overview,

  /// Building the backup (a pure read; usually instant, but not free).
  exporting,

  /// The export finished and the file was written to the user's chosen location.
  exported,

  /// Validating a chosen file. Nothing is written while this runs.
  validating,

  /// The chosen file validated. This is the **preview**: what the file contains,
  /// what it would replace, and the destructive confirmation. Nothing has been
  /// written yet.
  restorePreview,

  /// Running the restore: snapshot → verify → replace.
  restoring,

  /// Restore finished; reports what was actually restored.
  restoreDone,

  /// Recovery from the pre-restore snapshot finished.
  recovered,

  /// The file was rejected, or an operation failed before any write.
  failed,
}

class DataStorageState {
  const DataStorageState({
    this.stage = DataStorageStage.overview,
    this.busy = false,
    this.exportedName,
    this.exportedSummary,
    this.validated,
    this.existingLiveProjects = 0,
    this.failureReason,
    this.rejection,
    this.failureDetail,
    this.outcome,
    this.recoveryAvailable = false,
    this.recoverySummary,
    this.fileName,
  });

  final DataStorageStage stage;

  /// A long-running operation is in progress. Actions are disabled while true, so
  /// a second tap cannot start a second restore.
  final bool busy;

  final String? exportedName;
  final BackupSummary? exportedSummary;
  final ValidatedBackup? validated;

  /// Live projects in the database at the moment the preview was built. This is
  /// what a restore would replace, and it is a real count.
  final int existingLiveProjects;

  final BackupFailureReason? failureReason;
  final String? rejection;
  final String? failureDetail;
  final RestoreOutcome? outcome;

  final bool recoveryAvailable;
  final BackupSummary? recoverySummary;

  /// The picked file's display name, for the preview heading.
  final String? fileName;

  DataStorageState copyWith({
    DataStorageStage? stage,
    bool? busy,
    String? exportedName,
    BackupSummary? exportedSummary,
    ValidatedBackup? validated,
    int? existingLiveProjects,
    BackupFailureReason? failureReason,
    String? rejection,
    String? failureDetail,
    RestoreOutcome? outcome,
    bool? recoveryAvailable,
    BackupSummary? recoverySummary,
    String? fileName,
    bool clearFailure = false,
    bool clearExport = false,
    bool clearValidated = false,
  }) {
    return DataStorageState(
      stage: stage ?? this.stage,
      busy: busy ?? this.busy,
      exportedName: clearExport ? null : (exportedName ?? this.exportedName),
      exportedSummary:
          clearExport ? null : (exportedSummary ?? this.exportedSummary),
      validated: clearValidated ? null : (validated ?? this.validated),
      existingLiveProjects: existingLiveProjects ?? this.existingLiveProjects,
      failureReason:
          clearFailure ? null : (failureReason ?? this.failureReason),
      rejection: clearFailure ? null : (rejection ?? this.rejection),
      failureDetail:
          clearFailure ? null : (failureDetail ?? this.failureDetail),
      outcome: outcome ?? this.outcome,
      recoveryAvailable: recoveryAvailable ?? this.recoveryAvailable,
      recoverySummary: recoverySummary ?? this.recoverySummary,
      fileName: clearValidated ? null : (fileName ?? this.fileName),
    );
  }
}

/// A human-readable heading for a [BackupRejection] — what the file was and why
/// it cannot be restored. Never blames the user for a file being corrupt.
String rejectionTitle(BackupRejection rejection) {
  switch (rejection) {
    case BackupRejection.tooLarge:
      return 'That file is too large';
    case BackupRejection.unreadable:
    case BackupRejection.notText:
    case BackupRejection.malformedJson:
      return 'That file could not be read';
    case BackupRejection.notABackup:
      return 'That is not a workshop backup';
    case BackupRejection.unsupportedFormatVersion:
    case BackupRejection.unsupportedSchemaVersion:
      return 'This backup version is not supported';
    case BackupRejection.invalidStructure:
    case BackupRejection.duplicateProjectId:
    case BackupRejection.invalidProjectId:
    case BackupRejection.invalidProjectName:
    case BackupRejection.invalidTimestamp:
    case BackupRejection.invalidSettings:
    case BackupRejection.countMismatch:
    case BackupRejection.checksumMismatch:
      return 'This backup file is damaged or invalid';
    case BackupRejection.duplicateSavedId:
      return 'The backup lists the same saved reference twice';
    case BackupRejection.duplicateAssociation:
      return 'The backup lists the same project association twice';
    case BackupRejection.invalidSavedPart:
    case BackupRejection.invalidAssociation:
    case BackupRejection.duplicateCalculationId:
    case BackupRejection.invalidCalculation:
    case BackupRejection.duplicatePresetId:
    case BackupRejection.invalidPreset:
    case BackupRejection.duplicateFormulaId:
    case BackupRejection.invalidFormula:
    case BackupRejection.duplicateMaterialLink:
    case BackupRejection.invalidMaterialLink:
    case BackupRejection.duplicateFabricationId:
    case BackupRejection.invalidFabricationDesign:
    case BackupRejection.invalidCutRecord:
    case BackupRejection.duplicateCutId:
    case BackupRejection.invalidQuoteRecord:
    case BackupRejection.duplicateQuoteId:
    case BackupRejection.invalidMachineRecord:
    case BackupRejection.duplicateMachineId:
    case BackupRejection.invalidPhase08Record:
    case BackupRejection.duplicatePhase08Id:
    case BackupRejection.invalidPhase09Record:
    case BackupRejection.duplicatePhase09Id:
      return 'A record in the backup is not valid';
  }
}

/// What each rejection means in plain words, and the reassurance that matters.
String rejectionBody(BackupRejection rejection) {
  switch (rejection) {
    case BackupRejection.tooLarge:
      return 'A workshop backup is never more than 8 MB. The file you chose is '
          'larger than that, so it is not one. Your data has not been changed.';
    case BackupRejection.unreadable:
    case BackupRejection.notText:
    case BackupRejection.malformedJson:
      return 'The contents could not be read as a backup file. Your data has '
          'not been changed.';
    case BackupRejection.notABackup:
      return 'The file does not identify itself as a workshop backup. Your data '
          'has not been changed.';
    case BackupRejection.unsupportedFormatVersion:
    case BackupRejection.unsupportedSchemaVersion:
      return 'This backup was written by a different version of the app. Only '
          'backups from this version can be restored. Your data has not been '
          'changed.';
    case BackupRejection.invalidStructure:
      return 'Part of the backup is missing or malformed. Your data has not '
          'been changed.';
    case BackupRejection.duplicateProjectId:
      return 'The backup lists the same project twice. It cannot be restored '
          'reliably, so nothing was changed.';
    case BackupRejection.invalidProjectId:
    case BackupRejection.invalidProjectName:
    case BackupRejection.invalidTimestamp:
    case BackupRejection.invalidSettings:
      return 'A record in the backup is not valid. Your data has not been '
          'changed.';
    case BackupRejection.countMismatch:
      return 'The backup’s own record count does not match its contents. It may '
          'be incomplete. Your data has not been changed.';
    case BackupRejection.checksumMismatch:
      return 'The file’s integrity checksum does not match its contents, so it '
          'has been altered or corrupted. Your data has not been changed.';
    case BackupRejection.duplicateSavedId:
      return 'Two saved references in the backup share the same id, so the '
          'backup cannot be restored reliably. Your data has not been changed.';
    case BackupRejection.duplicateAssociation:
      return 'Two project associations in the backup share the same pair, so '
          'the backup cannot be restored reliably. Your data has not been '
          'changed.';
    case BackupRejection.invalidSavedPart:
      return 'A saved reference in the backup is not valid. Your data has not '
          'been changed.';
    case BackupRejection.invalidAssociation:
      return 'A project association in the backup is not valid. Your data has '
          'not been changed.';
    case BackupRejection.duplicateCalculationId:
    case BackupRejection.duplicatePresetId:
    case BackupRejection.duplicateFormulaId:
    case BackupRejection.duplicateMaterialLink:
    case BackupRejection.duplicateFabricationId:
    case BackupRejection.duplicateCutId:
    case BackupRejection.duplicateQuoteId:
    case BackupRejection.duplicateMachineId:
    case BackupRejection.duplicatePhase08Id:
    case BackupRejection.duplicatePhase09Id:
      return 'The backup lists the same record twice, so it cannot be restored '
          'reliably. Your data has not been changed.';
    case BackupRejection.invalidCalculation:
    case BackupRejection.invalidPreset:
    case BackupRejection.invalidFormula:
    case BackupRejection.invalidMaterialLink:
    case BackupRejection.invalidFabricationDesign:
    case BackupRejection.invalidCutRecord:
    case BackupRejection.invalidQuoteRecord:
    case BackupRejection.invalidMachineRecord:
    case BackupRejection.invalidPhase08Record:
    case BackupRejection.invalidPhase09Record:
      return 'A record in the backup is not valid, so it cannot be restored. '
          'Your data has not been changed.';
  }
}

/// A human-readable line for an operation failure.
String failureBody(BackupFailureReason reason) {
  switch (reason) {
    case BackupFailureReason.invalidBackup:
      return 'The chosen file could not be restored.';
    case BackupFailureReason.snapshotWriteFailed:
      return 'A recovery copy could not be saved before restoring, so the '
          'restore was stopped. Your data has not been changed.';
    case BackupFailureReason.snapshotVerifyFailed:
      return 'The recovery copy could not be read back, so the restore was '
          'stopped. Your data has not been changed.';
    case BackupFailureReason.restoreWriteFailed:
      return 'The restore did not complete. Everything was rolled back, so your '
          'data is as it was before.';
    case BackupFailureReason.fileAccessFailed:
      return 'The file could not be opened. Nothing was changed.';
    case BackupFailureReason.backupReadFailed:
      return 'Your records could not be read, so no backup was written. A '
          'backup that quietly left something out would not be a backup.';
  }
}

/// Renders typed bytes as a size for a detail line. Deliberately coarse: the
/// point is "smaller than the limit", not a byte-accurate readout.
String formatByteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
}

/// A seed for tests and for the initial state.
Uint8List emptyBytes() => Uint8List(0);
