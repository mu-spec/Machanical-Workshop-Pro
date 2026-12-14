/// Top-level dependency wiring.
///
/// Everything is a provider so tests can override any layer. Providers are
/// declared here, close to the composition root, rather than scattered through
/// feature folders — there is only one object graph in an app this size and a
/// single readable place for it is easier to reason about than many.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/app_database.dart';
import '../../data/repositories/project_repository.dart';
import '../../features/home/domain/project.dart';
import '../../features/projects/application/project_actions.dart';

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
