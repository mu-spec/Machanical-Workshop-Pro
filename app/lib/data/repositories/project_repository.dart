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

  // ── Phase 06: workspace metadata ─────────────────────────────────────────

  /// Full metadata edit (job number, customer, status, priority, due date,
  /// notes, name). Throws [ProjectWriteConflict] when a non-null [jobNumber]
  /// is already claimed by another project — the unique index enforces it
  /// and this turns it into a user-facing message instead of a crash.
  Future<void> updateMetadata(
    String id, {
    required String name,
    String? jobNumber,
    String? customerId,
    required String status,
    required String priority,
    DateTime? dueDate,
    String notes = '',
  });

  /// Copies metadata + associations (saved parts, material links). Never
  /// copies historical artifacts — calculations, designs, cut plans and
  /// quotations stay with the original, where their timestamps mean
  /// something. Returns the new project (draft status, no job number: a
  /// copied number would claim identity the copy has not earned).
  Future<Project> duplicate(Project source);

  /// Clears the archive flag — the row and every link survive untouched.
  Future<void> reopen(String id);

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

/// A write was refused because another row already holds the value —
/// today: a job number collision.
class ProjectWriteConflict implements Exception {
  const ProjectWriteConflict(this.message);

  final String message;

  @override
  String toString() => 'ProjectWriteConflict: $message';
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
    final String id = newUuidV4();
    await _db.into(_db.projects).insert(ProjectsCompanion.insert(
      id: id,
      name: name.trim(),
      createdAt: now,
      updatedAt: now,
    ));
    final ProjectRow row = await (_db.select(_db.projects)
          ..where((t) => t.id.equals(id)))
        .getSingle();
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
        jobNumber: row.jobNumber,
        customerId: row.customerId,
        status: row.status,
        priority: row.priority,
        dueDate: row.dueDate,
        notes: row.notes,
        deletedAt: row.deletedAt,
      );

  @override
  Future<void> updateMetadata(
    String id, {
    required String name,
    String? jobNumber,
    String? customerId,
    required String status,
    required String priority,
    DateTime? dueDate,
    String notes = '',
  }) async {
    final String? trimmedJob =
        jobNumber == null || jobNumber.trim().isEmpty ? null : jobNumber.trim();
    try {
      await _db.transaction(() async {
        await (_db.update(_db.projects)
              ..where(($ProjectsTable t) => t.id.equals(id)))
            .write(ProjectsCompanion(
          name: Value<String>(name.trim()),
          jobNumber: Value<String?>(trimmedJob),
          customerId: Value<String?>(
              customerId == null || customerId.isEmpty ? null : customerId),
          status: Value<String>(status),
          priority: Value<String>(priority),
          dueDate: Value<DateTime?>(dueDate),
          notes: Value<String>(notes.trim()),
          updatedAt: Value<DateTime>(DateTime.now()),
        ));
      });
    } on Object catch (e) {
      final String msg = e.toString();
      if (msg.contains('UNIQUE') && msg.contains('job_number')) {
        throw ProjectWriteConflict(
            'Job number "$trimmedJob" is already used by another project.');
      }
      rethrow;
    }
  }

  @override
  Future<Project> duplicate(Project source) async {
    final DateTime now = DateTime.now();
    final String newId = newUuidV4();
    await _db.transaction(() async {
      // Resolve the latest committed metadata inside the transaction. The
      // caller's snapshot may predate a successful edit.
      final ProjectRow current = await (_db.select(_db.projects)
            ..where(($ProjectsTable t) => t.id.equals(source.id)))
          .getSingle();
      await _db.into(_db.projects).insert(ProjectsCompanion(
            id: Value<String>(newId),
            name: Value<String>('${current.name} (copy)'),
            createdAt: Value<DateTime>(now),
            updatedAt: Value<DateTime>(now),
            // No job number: a duplicate has not earned an identity that
            // would collide with its source.
            jobNumber: const Value<String?>(null),
            customerId: Value<String?>(current.customerId),
            // Copies start as drafts — status describes *this* job's life,
            // not the one it was copied from.
            status: const Value<String>('draft'),
            priority: Value<String>(current.priority),
            dueDate: Value<DateTime?>(current.dueDate),
            notes: Value<String>(current.notes),
            deletedAt: const Value<DateTime?>(null),
          ));
      // Associations copy (they are references, not history). The original
      // `created_at` values are copied verbatim — no Dart DateTime crosses
      // this boundary, so drift's storage encoding cannot be misread.
      await _db.customStatement(
        'INSERT INTO project_parts (project_id, saved_part_id, created_at) '
        'SELECT ?, saved_part_id, created_at FROM project_parts '
        'WHERE project_id = ?',
        <Object?>[newId, source.id],
      );
      await _db.customStatement(
        'INSERT INTO material_links (material_id, kind, ref_id, note, created_at) '
        'SELECT material_id, ?, ?, note, created_at FROM material_links '
        "WHERE kind = 'project' AND ref_id = ?",
        <Object?>['project', newId, source.id],
      );
    });
    final ProjectRow row = await (_db.select(_db.projects)
          ..where(($ProjectsTable t) => t.id.equals(newId)))
        .getSingle();
    return _toDomain(row);
  }

  @override
  Future<void> reopen(String id) async {
    await (_db.update(_db.projects)
          ..where(($ProjectsTable t) => t.id.equals(id)))
        .write(ProjectsCompanion(
      deletedAt: const Value<DateTime?>(null),
      updatedAt: Value<DateTime>(DateTime.now()),
    ));
  }
}
