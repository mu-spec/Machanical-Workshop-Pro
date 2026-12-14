/// Top-level dependency wiring.
///
/// Everything is a provider so tests can override any layer. Providers are
/// declared here, close to the composition root, rather than scattered through
/// feature folders — there is only one object graph in an app this size and a
/// single readable place for it is easier to reason about than many.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/android_backup_file_gateway.dart';
import '../../data/repositories/backup_file_gateway.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/project_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../features/home/domain/project.dart';
import '../../features/projects/application/project_actions.dart';
import '../../features/settings/domain/unit_system.dart';

/// The database handle. `keepAlive` because opening a SQLite connection is
/// expensive and there is exactly one per isolate.
final Provider<AppDatabase> appDatabaseProvider = Provider<AppDatabase>(
  (Ref ref) {
    final AppDatabase db = AppDatabase();
    ref.onDispose(db.close);
    return db;
  },
  name: 'appDatabase',
);

final Provider<ProjectRepository> projectRepositoryProvider =
    Provider<ProjectRepository>(
  (Ref ref) => DriftProjectRepository(ref.watch(appDatabaseProvider)),
  name: 'projectRepository',
);

/// How many projects the Recent Projects strip shows before "View All".
const int kRecentProjectLimit = 5;

/// Live list for Recent Projects.
final StreamProvider<List<Project>> recentProjectsProvider =
    StreamProvider<List<Project>>(
  (Ref ref) => ref
      .watch(projectRepositoryProvider)
      .watchRecent(limit: kRecentProjectLimit),
  name: 'recentProjects',
);

/// Live count of live projects, used to decide empty vs populated.
final StreamProvider<int> projectCountProvider = StreamProvider<int>(
  (Ref ref) => ref.watch(projectRepositoryProvider).watchCount(),
  name: 'projectCount',
);


/// The single write path, for every screen.
final Provider<ProjectActions> projectActionsProvider =
    Provider<ProjectActions>(
  (Ref ref) => ProjectActions(ref.watch(projectRepositoryProvider)),
  name: 'projectActions',
);

// ── Batch 3: Projects dashboard view state ───────────────────────────────────
//
// Search, filter and sort live in providers rather than in the widget so that
// returning to the dashboard from a details screen preserves what the user had
// selected, and so tests can drive the state directly.

/// Current search text. Trimmed by the query, not here, so the field keeps what
/// the user typed including trailing spaces while they are still typing.
final StateProvider<String> projectSearchProvider =
    StateProvider<String>((Ref ref) => '', name: 'projectSearch');

/// Current date band.
final StateProvider<ProjectFilter> projectFilterProvider =
    StateProvider<ProjectFilter>(
  (Ref ref) => ProjectFilter.all,
  name: 'projectFilter',
);

/// Current sort order. Defaults to last modified, which is what Recent Projects
/// has always shown.
final StateProvider<ProjectSort> projectSortProvider =
    StateProvider<ProjectSort>(
  (Ref ref) => ProjectSort.modifiedDesc,
  name: 'projectSort',
);

/// The dashboard list, derived from the three view-state providers.
///
/// `autoDispose` so the query closes when the dashboard is left: an open Drift
/// stream keeps a query subscription alive, and a dashboard left in the back
/// stack should not keep re-running a LIKE scan after every unrelated write.
/// `keepAlive` would be the wrong choice here; the details screen subscribes to
/// its own single-row watch instead.
final AutoDisposeStreamProvider<List<Project>> projectListProvider =
    StreamProvider.autoDispose<List<Project>>(
  (Ref ref) {
    final ProjectFilter filter = ref.watch(projectFilterProvider);
    final ProjectSort sort = ref.watch(projectSortProvider);
    final String search = ref.watch(projectSearchProvider);
    return ref.watch(projectRepositoryProvider).watchList(
          filter: filter,
          sort: sort,
          search: search,
        );
  },
  name: 'projectList',
);

/// Every live project, for global search.
///
/// **Not** [projectListProvider]: that one is the dashboard's view, and it is
/// filtered by whatever the user last typed or selected there. Global search must
/// see every saved project regardless of the dashboard's filter state, and it is
/// autoDispose for the same reason — an open stream should close when the search
/// screen is left.
///
/// No new query: this is `watchList` with the default filter and sort, which is
/// the existing `deletedAt IS NULL` query. Search filters the names in Dart over
/// a list already bounded by the user's own record count, so there is no LIKE
/// scan per keystroke and no FTS table to migrate.
// ── Batch 5: backup and restore ─────────────────────────────────────────────
//
// One repository, one gateway. The gateway is the only thing that touches the
// document picker or the app's recovery directory; tests override it with a fake
// and exercise the whole restore flow without a device.

/// The file-access boundary. Overridden in tests; on device this is the Android
/// implementation (SAF picker for user files, app-private storage for the
/// recovery snapshot).
final Provider<BackupFileGateway> backupFileGatewayProvider =
    Provider<BackupFileGateway>(
  (Ref ref) => AndroidBackupFileGateway(),
  name: 'backupFileGateway',
);

/// Backups, restores and the pre-restore recovery snapshot.
///
/// Not autoDispose: the recovery-snapshot availability is read by Data & Storage
/// and should not re-run its file read every time the screen is rebuilt.
final Provider<BackupRepository> backupRepositoryProvider =
    Provider<BackupRepository>(
  (Ref ref) => BackupRepository(
    ref.watch(appDatabaseProvider),
    ref.watch(backupFileGatewayProvider),
  ),
  name: 'backupRepository',
);

/// The recovery snapshot's availability, read once per visit to Data & Storage
/// and refreshed explicitly after a restore or a recovery.
final FutureProvider<RecoverySnapshotStatus> recoverySnapshotStatusProvider =
    FutureProvider<RecoverySnapshotStatus>(
  (Ref ref) => ref.watch(backupRepositoryProvider).recoveryStatus(),
  name: 'recoverySnapshotStatus',
);

final AutoDisposeStreamProvider<List<Project>> allProjectsForSearchProvider =
    StreamProvider.autoDispose<List<Project>>(
  (Ref ref) => ref.watch(projectRepositoryProvider).watchList(),
  name: 'allProjectsForSearch',
);

/// One project by id, for the details screen.
final AutoDisposeStreamProviderFamily<Project?, String> projectByIdProvider =
    StreamProvider.autoDispose.family<Project?, String>(
  (Ref ref, String id) =>
      ref.watch(projectRepositoryProvider).watchById(id),
  name: 'projectById',
);

/// Whether the dashboard's search row is revealed.
///
/// Kept separate from the query itself so closing search can keep the text (a
/// user who closes the field to see more results should not lose what they
/// typed) - clearing is an explicit action on the field or the no-matches state.
final StateProvider<bool> projectSearchOpenProvider =
    StateProvider<bool>((Ref ref) => false, name: 'projectSearchOpen');

// ── Batch 4: settings and onboarding ────────────────────────────────────────
//
// One repository, watched by two screens. Onboarding's Units step and the
// Settings "Units" destination read and write the same row, so they cannot
// disagree — there is no second copy of the preference anywhere in the app.

/// The persistence boundary for preferences.
final Provider<SettingsRepository> settingsRepositoryProvider =
    Provider<SettingsRepository>(
  (Ref ref) => DriftSettingsRepository(ref.watch(appDatabaseProvider)),
  name: 'settingsRepository',
);

/// Live stored preferences.
///
/// `keepAlive` (the default) on purpose: the router's first-launch redirect reads
/// this, and a value that disposed between reads would make the app flicker
/// between "show onboarding" and "show Home" on a cold start.
final StreamProvider<AppSettingsSnapshot> appSettingsProvider =
    StreamProvider<AppSettingsSnapshot>(
  (Ref ref) => ref.watch(settingsRepositoryProvider).watch(),
  name: 'appSettings',
);

/// The selected measurement system, with the documented default while the first
/// read is still in flight.
///
/// Deliberately not `AsyncValue`: every consumer wants a value to draw, and the
/// default is a real answer, not a placeholder. Errors fall back to the same
/// default rather than blocking the UI — a preference that cannot be read must not
/// stop a workshop from opening its projects.
final Provider<UnitSystem> unitSystemProvider = Provider<UnitSystem>(
  (Ref ref) =>
      ref.watch(appSettingsProvider).valueOrNull?.unitSystem ??
      UnitSystem.fallback,
  name: 'unitSystem',
);

/// Whether onboarding has been completed or skipped.
///
/// Returns null while unknown, which the router treats as "wait" rather than
/// guessing — guessing false would show onboarding to a returning user on every
/// cold start for one frame.
final Provider<bool?> onboardingCompletedProvider = Provider<bool?>(
  (Ref ref) => ref.watch(appSettingsProvider).valueOrNull?.onboardingCompleted,
  name: 'onboardingCompleted',
);
