/// The Data & Storage flow controller.
///
/// Holds one [DataStorageState] and drives the sequence. Everything it calls is a
/// [BackupRepository] method, so this file contains no file handling, no SQL and
/// no validation rules — only the ordering, and the guarantee that a second
/// action cannot start while one is running.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../features/backup/domain/backup_format.dart';
import '../presentation/models/data_storage_controller.dart';

class DataStorageController extends StateNotifier<DataStorageState> {
  DataStorageController(this._repository) : super(const DataStorageState()) {
    unawaited(refreshRecoveryStatus());
  }

  final BackupRepository _repository;

  /// Reads whether a recovery snapshot exists, and what it holds.
  Future<void> refreshRecoveryStatus() async {
    final RecoverySnapshotStatus status = await _repository.recoveryStatus();
    if (!mounted) return;
    state = state.copyWith(
      recoveryAvailable: status.available,
      recoverySummary: status.summary,
    );
  }

  /// Back to the landing view, keeping the recovery line current.
  void backToOverview() {
    state = state.copyWith(
      stage: DataStorageStage.overview,
      busy: false,
      clearFailure: true,
      clearExport: true,
      clearValidated: true,
    );
    unawaited(refreshRecoveryStatus());
  }

  /// Builds the backup and lets the user choose where to save it.
  ///
  /// A cancel from the picker is not an error: the flow returns to the overview
  /// with nothing to report. A real failure shows the failure state.
  Future<void> exportBackup() async {
    if (state.busy) return;
    state = state.copyWith(
        stage: DataStorageStage.exporting, busy: true, clearFailure: true,);
    try {
      final BackupSummary? summary = await _repository.exportBackup();
      if (!mounted) return;
      if (summary == null) {
        // Cancelled: no file was written, no message is owed.
        state = state.copyWith(
          stage: DataStorageStage.overview,
          busy: false,
          clearExport: true,
        );
        return;
      }
      state = state.copyWith(
        stage: DataStorageStage.exported,
        busy: false,
        exportedSummary: summary,
        exportedName:
            'workshop-backup-${_stamp(summary.createdAt)}.$kBackupExtension',
      );
    } on BackupFailure catch (failure) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: failure.reason,
        rejection: failure.detail,
      );
    } on Object catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: BackupFailureReason.fileAccessFailed,
        failureDetail: error.toString(),
      );
    }
  }

  /// Asks the user for a file and validates it. **Writes nothing.**
  Future<void> chooseBackupToRestore() async {
    if (state.busy) return;
    state = state.copyWith(
        stage: DataStorageStage.validating, busy: true, clearFailure: true,);
    try {
      final ValidatedBackup? validated =
          await _repository.pickAndValidateBackup();
      if (!mounted) return;
      if (validated == null) {
        state = state.copyWith(
          stage: DataStorageStage.overview,
          busy: false,
          clearValidated: true,
        );
        return;
      }
      final int existing = await _repository.currentLiveProjectCount();
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.restorePreview,
        busy: false,
        validated: validated,
        existingLiveProjects: existing,
      );
    } on BackupFailure catch (failure) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: failure.reason,
        rejection: failure.detail,
        clearValidated: true,
      );
    } on Object catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: BackupFailureReason.fileAccessFailed,
        failureDetail: error.toString(),
        clearValidated: true,
      );
    }
  }

  /// Performs the restore of the validated backup. Called only after the
  /// destructive confirmation has been accepted.
  Future<void> confirmRestore() async {
    final ValidatedBackup? validated = state.validated;
    if (validated == null || state.busy) return;
    state = state.copyWith(
        stage: DataStorageStage.restoring, busy: true, clearFailure: true,);
    try {
      final RestoreOutcome outcome = await _repository.restore(validated);
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.restoreDone,
        busy: false,
        outcome: outcome,
        clearValidated: true,
      );
      unawaited(refreshRecoveryStatus());
    } on BackupFailure catch (failure) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: failure.reason,
        rejection: failure.detail,
        clearValidated: true,
      );
      unawaited(refreshRecoveryStatus());
    } on Object catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: BackupFailureReason.restoreWriteFailed,
        failureDetail: error.toString(),
        clearValidated: true,
      );
    }
  }

  /// Recovers from the pre-restore snapshot. Also only after confirmation.
  Future<void> confirmRecover() async {
    if (state.busy) return;
    state = state.copyWith(
        stage: DataStorageStage.restoring, busy: true, clearFailure: true,);
    try {
      final RestoreOutcome outcome = await _repository.recoverFromSnapshot();
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.recovered,
        busy: false,
        outcome: outcome,
      );
      unawaited(refreshRecoveryStatus());
    } on BackupFailure catch (failure) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: failure.reason,
        rejection: failure.detail,
      );
      unawaited(refreshRecoveryStatus());
    } on Object catch (error) {
      if (!mounted) return;
      state = state.copyWith(
        stage: DataStorageStage.failed,
        busy: false,
        failureReason: BackupFailureReason.restoreWriteFailed,
        failureDetail: error.toString(),
      );
    }
  }

  static String _stamp(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    final DateTime u = t.toUtc();
    return '${u.year}${two(u.month)}${two(u.day)}-${two(u.hour)}${two(u.minute)}${two(u.second)}';
  }
}

/// The flow controller, one per visit to Data & Storage.
///
/// `autoDispose`: leaving the screen abandons a finished flow. A restore that is
/// already running in `BackupRepository` continues regardless — the repository is
/// kept alive by its own provider — which is the safe direction: the data is
/// either fully replaced or not, whether or not anything is watching.
final AutoDisposeStateNotifierProvider<DataStorageController, DataStorageState>
    dataStorageControllerProvider =
    StateNotifierProvider.autoDispose<DataStorageController, DataStorageState>(
  (Ref ref) => DataStorageController(ref.watch(backupRepositoryProvider)),
  name: 'dataStorageController',
);
