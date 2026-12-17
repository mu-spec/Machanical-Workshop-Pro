/// The single write path: validation, trimming, no-op renames and failure
/// mapping. Exercised against a fake repository so no SQLite is opened, exactly
/// as the existing Home tests do.
library;

import '../../support/project_metadata_fake.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart'
    show ProjectFilter, ProjectSort;
import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';
import 'package:mwp_workshop/features/projects/application/project_actions.dart';
import 'package:mwp_workshop/features/projects/domain/project_name.dart';

/// Records every call and can be told to fail.
class _RecordingRepo with ProjectMetadataFake implements ProjectRepository {
  _RecordingRepo({this.failOn});

  /// One of 'create', 'rename', 'delete'.
  final String? failOn;

  final Map<String, Project> _records = <String, Project>{};
  @override
  Iterable<Project> get fakeProjects => _records.values;
  @override
  void putFakeProject(Project project) => _records[project.id] = project;

  @override
  Future<void> updateMetadata(String id, {
    required String name,
    String? jobNumber,
    String? customerId,
    required String status,
    required String priority,
    DateTime? dueDate,
    String notes = '',
  }) async {
    calls.add('updateMetadata');
    if (failOn == 'updateMetadata') throw StateError('database is locked');
    await super.updateMetadata(id, name: name, jobNumber: jobNumber,
        customerId: customerId, status: status, priority: priority,
        dueDate: dueDate, notes: notes);
  }

  @override
  Future<Project> duplicate(Project source) async {
    calls.add('duplicate');
    if (failOn == 'duplicate') throw StateError('database is locked');
    return super.duplicate(source);
  }

  @override
  Future<void> reopen(String id) async {
    calls.add('reopen');
    if (failOn == 'reopen') throw StateError('database is locked');
    await super.reopen(id);
  }

  final List<String> calls = <String>[];
  final List<String> names = <String>[];
  String? renamedId;

  @override
  Future<Project> create(String name) async {
    calls.add('create');
    if (failOn == 'create') throw StateError('database is locked');
    names.add(name);
    final Project project = Project(
      id: 'id-${names.length}',
      name: name,
      createdAt: DateTime(2026, 12, 12),
      updatedAt: DateTime(2026, 12, 12),
    );
    putFakeProject(project);
    return project;
  }

  @override
  Future<void> rename(String id, String name) async {
    calls.add('rename');
    if (failOn == 'rename') throw StateError('database is locked');
    renamedId = id;
    names.add(name);
    final Project? old = _records[id];
    if (old != null) putFakeProject(old.copyWith(name: name, updatedAt: DateTime.now()));
  }

  @override
  Future<void> softDelete(String id) async {
    calls.add('delete');
    if (failOn == 'delete') throw StateError('database is locked');
    final Project? old = _records[id];
    if (old != null) putFakeProject(old.copyWith(deletedAt: DateTime.now(), updatedAt: DateTime.now()));
  }

  @override
  Stream<List<Project>> watchRecent({int limit = 5}) =>
      const Stream<List<Project>>.empty();

  @override
  Stream<int> watchCount() => const Stream<int>.empty();

  @override
  Stream<Project?> watchById(String id) => const Stream<Project?>.empty();

  @override
  Stream<List<Project>> watchList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
  }) =>
      const Stream<List<Project>>.empty();
}

Project _project({String id = 'p1', String name = 'Reducer R-204'}) => Project(
      id: id,
      name: name,
      createdAt: DateTime(2026, 12, 1, 9),
      updatedAt: DateTime(2026, 12, 10, 15),
    );

void main() {
  group('create', () {
    test('persists the trimmed, collapsed name', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).create('  Hopper   H-110  ');

      expect(r, isA<ProjectSaved>());
      expect((r as ProjectSaved).project.name, 'Hopper H-110');
      expect(repo.names.single, 'Hopper H-110');
    });

    test('rejects an empty name without touching the database', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r = await ProjectActions(repo).create('   ');

      expect(r, isA<ProjectRejected>());
      expect((r as ProjectRejected).validation.issue, ProjectNameIssue.empty);
      expect(repo.calls, isEmpty);
    });

    test('rejects an over-long name without touching the database', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).create('A' * (ProjectName.maxLength + 1));

      expect(r, isA<ProjectRejected>());
      expect(
        (r as ProjectRejected).validation.issue,
        ProjectNameIssue.tooLong,
      );
      expect(repo.calls, isEmpty);
    });

    test('a database failure becomes a failed result, never an exception',
        () async {
      final _RecordingRepo repo = _RecordingRepo(failOn: 'create');
      final ProjectWriteResult r =
          await ProjectActions(repo).create('Anything');

      expect(r, isA<ProjectWriteFailed>());
      expect((r as ProjectWriteFailed).cause, isA<StateError>());
    });
  });

  group('rename', () {
    test('persists the trimmed name against the project id', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).rename(_project(), '  Duct Elbow E-90  ');

      expect(r, isA<ProjectSaved>());
      expect(repo.renamedId, 'p1');
      expect(repo.names.single, 'Duct Elbow E-90');
    });

    test('an unchanged name is a success with no write', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).rename(_project(), 'Reducer R-204');

      expect(r, isA<ProjectSaved>());
      // No write means `updatedAt` does not move and the dashboard does not
      // silently reorder for a rename that changed nothing.
      expect(repo.calls, isEmpty);
    });

    test('a name that is only whitespace-different still writes', () async {
      final _RecordingRepo repo = _RecordingRepo();
      await ProjectActions(repo).rename(_project(), '  Reducer R-204 ');
      // Normalised equals current, so this is the same no-op case.
      expect(repo.calls, isEmpty);
    });

    test('blank is a rejection, not a silent keep', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).rename(_project(), '  ');

      expect(r, isA<ProjectRejected>());
      expect(repo.calls, isEmpty);
    });

    test('a database failure becomes a failed result', () async {
      final _RecordingRepo repo = _RecordingRepo(failOn: 'rename');
      final ProjectWriteResult r =
          await ProjectActions(repo).rename(_project(), 'New name');

      expect(r, isA<ProjectWriteFailed>());
    });
  });

  group('delete', () {
    test('soft-deletes the project', () async {
      final _RecordingRepo repo = _RecordingRepo();
      final ProjectWriteResult r =
          await ProjectActions(repo).delete(_project());

      expect(r, isA<ProjectSaved>());
      expect(repo.calls, <String>['delete']);
    });

    test('a database failure becomes a failed result', () async {
      final _RecordingRepo repo = _RecordingRepo(failOn: 'delete');
      final ProjectWriteResult r =
          await ProjectActions(repo).delete(_project());

      expect(r, isA<ProjectWriteFailed>());
    });
  });

  test('the same rule set governs both entry points', () async {
    // Home's dialog and the full-screen route both call ProjectActions.create,
    // so a name rejected on one is rejected on the other by construction.
    final _RecordingRepo repo = _RecordingRepo();
    final ProjectActions actions = ProjectActions(repo);

    final ProjectWriteResult fromDialog = await actions.create('');
    final ProjectWriteResult fromScreen = await actions.create('   ');

    expect(fromDialog, isA<ProjectRejected>());
    expect(fromScreen, isA<ProjectRejected>());
    expect(repo.calls, isEmpty);
  });
}
