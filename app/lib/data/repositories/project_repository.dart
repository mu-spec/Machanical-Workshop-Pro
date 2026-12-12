/// Project repository — the only thing that touches the projects table.
///
/// Feature code depends on this interface, never on Drift directly. That keeps
/// the persistence choice swappable and makes widget tests trivial with a fake.
library;

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';
import '../../features/home/domain/project.dart';
import '../database/app_database.dart';

abstract interface class ProjectRepository {
  Stream<List<Project>> watchRecent({int limit});
  Stream<int> watchCount();
  Future<Project> create(String name);
  Future<void> rename(String id, String name);
  Future<void> softDelete(String id);
}

class DriftProjectRepository implements ProjectRepository {
  DriftProjectRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<Project>> watchRecent({int limit = 5}) {
    return _db
        .watchRecentProjects(limit: limit)
        .map((List<ProjectRow> rows) => rows.map(_toDomain).toList());
  }

  @override
  Stream<int> watchCount() => _db.watchProjectCount();

  @override
  Future<Project> create(String name) async {
    final DateTime now = DateTime.now();
    final ProjectRow row = ProjectRow(
      id: newUuidV4(),
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
      deletedAt: null,
    );
    await _db.into(_db.projects).insert(row);
    return _toDomain(row);
  }

  @override
  Future<void> rename(String id, String name) async {
    await (_db.update(_db.projects)..where(($ProjectsTable t) => t.id.equals(id))).write(
      ProjectsCompanion(
        name: Value<String>(name.trim()),
        updatedAt: Value<DateTime>(DateTime.now()),
      ),
    );
  }

  @override
  Future<void> softDelete(String id) async {
    final DateTime now = DateTime.now();
    await (_db.update(_db.projects)..where(($ProjectsTable t) => t.id.equals(id))).write(
      ProjectsCompanion(
        deletedAt: Value<DateTime>(now),
        updatedAt: Value<DateTime>(now),
      ),
    );
  }

  static Project _toDomain(ProjectRow row) => Project(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );
}
