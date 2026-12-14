/// Settings repository — the only thing that touches the `app_settings` table.
///
/// Same shape as [ProjectRepository]: feature code depends on the interface, never
/// on Drift, so widget tests substitute a fake and the persistence choice stays
/// swappable.
///
/// **Reads never write.** A missing row reads as [AppSettingsSnapshot.initial].
/// That distinction is the whole safety property of this class: nothing in a read
/// path can overwrite a preference, so repeated launches cannot reset one.
library;

import '../../features/settings/domain/unit_system.dart';
import '../database/app_database.dart';

/// Raised when a preference could not be stored.
///
/// A typed failure rather than a swallowed exception: onboarding must not record
/// completion when the save failed, and to decide that it has to be able to tell
/// the difference. Swallowing here would produce an app that says "welcome back"
/// and then shows the welcome screen again.
class SettingsWriteFailure implements Exception {
  const SettingsWriteFailure(this.cause);

  final Object cause;

  @override
  String toString() => 'SettingsWriteFailure($cause)';
}

abstract interface class SettingsRepository {
  /// The stored preferences, live. Emits [AppSettingsSnapshot.initial] when the
  /// user has never changed anything, so callers never handle null.
  Stream<AppSettingsSnapshot> watch();

  /// Stores the measurement system. Throws [SettingsWriteFailure] if it could not
  /// be persisted.
  Future<void> setUnitSystem(UnitSystem system);

  /// Records that onboarding was finished or skipped, preserving any unit system
  /// already stored. Throws [SettingsWriteFailure] if it could not be persisted.
  Future<void> completeOnboarding();

  /// Stores the chosen system and records onboarding completion in one statement,
  /// so it is impossible to end up onboarded with the wrong units.
  Future<void> completeOnboardingWithUnit(UnitSystem system);
}

class DriftSettingsRepository implements SettingsRepository {
  DriftSettingsRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<AppSettingsSnapshot> watch() {
    return _db.watchSettingsRow().map((AppSettingsRow? row) {
      if (row == null) return AppSettingsSnapshot.initial;
      return AppSettingsSnapshot(
        unitSystem: UnitSystem.fromStorage(row.unitSystem),
        onboardingCompleted: row.onboardingCompleted,
      );
    });
  }

  @override
  Future<void> setUnitSystem(UnitSystem system) async {
    try {
      await _db.setUnitSystem(system.storageValue, DateTime.now());
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  @override
  Future<void> completeOnboarding() async {
    try {
      await _db.setOnboardingCompleted(DateTime.now());
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }

  @override
  Future<void> completeOnboardingWithUnit(UnitSystem system) async {
    try {
      await _db.completeOnboarding(
        unitSystem: system.storageValue,
        now: DateTime.now(),
      );
    } on Object catch (error) {
      throw SettingsWriteFailure(error);
    }
  }
}
