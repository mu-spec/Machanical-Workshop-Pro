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

  /// One project by id, as a stream so the details screen updates in place when
  /// the name is edited on another route.
  ///
  /// Emits an empty list when the id is unknown or the row is soft-deleted; the
  /// details screen treats that as "not found" rather than inventing a record.
  Stream<Project?> watchById(String id);

  /// The dashboard list: filtered, searched and sorted.
  ///
  /// Defaults match [watchRecent]'s ordering, so callers that only want a list
  /// cannot accidentally change what Home shows.
  Stream<List<Project>> watchList({
    ProjectSort sort,
    ProjectFilter filter,
    String search,
  });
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

  @override
  Stream<Project?> watchById(String id) {
    return _db
        .watchProjectById(id)
        .map((ProjectRow? row) => row == null ? null : _toDomain(row));
  }

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) {
    // `now` is read once per subscription and passed down, so every row in one
    // query is measured against the same instant. Reading the clock per row
    // would let a project fall out of "Today" halfway through a large result.
    final DateTime now = DateTime.now();
    return _db
        .watchProjectList(
          sort: sort,
          filter: filter,
          search: search,
          now: now,
        )
        .map((List<ProjectRow> rows) => rows.map(_toDomain).toList());
  }

  static Project _toDomain(ProjectRow row) => Project(
        id: row.id,
        name: row.name,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
      );
}
