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
