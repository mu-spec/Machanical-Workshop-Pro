import 'dart:async';

import 'package:mwp_workshop/data/repositories/project_repository.dart';
import 'package:mwp_workshop/features/home/domain/project.dart';

/// Shared Phase 06 project operations for in-memory test and preview fakes.
/// Each fake owns its rows and decides how to emit updates after a write.
mixin ProjectMetadataFake {
  Iterable<Project> get fakeProjects;
  void putFakeProject(Project project);

  int _copySequence = 0;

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
    final Project? old = fakeProjects.where((p) => p.id == id).firstOrNull;
    if (old == null) return;
    final String? job = jobNumber == null || jobNumber.trim().isEmpty
        ? null
        : jobNumber.trim();
    if (job != null && fakeProjects.any((p) => p.id != id && p.jobNumber == job)) {
      throw ProjectWriteConflict('Job number "$job" is already used by another project.');
    }
    putFakeProject(Project(
      id: old.id,
      name: name.trim(),
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
      jobNumber: job,
      customerId: customerId == null || customerId.isEmpty ? null : customerId,
      status: status,
      priority: priority,
      dueDate: dueDate,
      notes: notes.trim(),
      deletedAt: old.deletedAt,
    ));
  }

  Future<Project> duplicate(Project source) async {
    String id;
    do {
      id = 'fake-copy-${++_copySequence}';
    } while (fakeProjects.any((project) => project.id == id));
    final DateTime now = DateTime.now();
    final Project copy = Project(
      id: id,
      name: '${source.name} (copy)',
      createdAt: now,
      updatedAt: now,
      customerId: source.customerId,
      status: 'draft',
      priority: source.priority,
      dueDate: source.dueDate,
      notes: source.notes,
    );
    putFakeProject(copy);
    return copy;
  }

  Future<void> reopen(String id) async {
    final Project? old = fakeProjects.where((p) => p.id == id).firstOrNull;
    if (old == null) return;
    putFakeProject(old.copyWith(clearDeletedAt: true, updatedAt: DateTime.now()));
  }
}

/// Storage and change notifications for list-backed layout/preview fakes.
mixin ListProjectMetadataFake on ProjectMetadataFake {
  List<Project> get fakeProjectList;
  final StreamController<void> _projectChanges =
      StreamController<void>.broadcast(sync: true);

  @override
  Iterable<Project> get fakeProjects => fakeProjectList;

  @override
  void putFakeProject(Project project) {
    final int index = fakeProjectList.indexWhere((p) => p.id == project.id);
    if (index < 0) {
      fakeProjectList.add(project);
    } else {
      fakeProjectList[index] = project;
    }
    _projectChanges.add(null);
  }

  Stream<List<Project>> fakeProjectStream() => Stream<List<Project>>.multi((controller) {
    List<Project> snapshot() =>
        List<Project>.unmodifiable(fakeProjectList.where((p) => !p.isArchived));
    final subscription = _projectChanges.stream.listen((_) => controller.add(snapshot()),
        onError: controller.addError);
    controller.onCancel = subscription.cancel;
    controller.add(snapshot());
  });
}
