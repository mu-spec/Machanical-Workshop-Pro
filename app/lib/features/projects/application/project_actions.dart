/// The single write path for projects.
///
/// Both create entry points - Home's dialog and the Projects dashboard's
/// full-screen route - call [ProjectActions.create]. Edit and delete go through
/// the same object. Nothing else in the UI touches the repository for writes, so
/// there is exactly one place where a name is validated, one place where an
/// error becomes a user-facing message, and one place a future Phase 06 rule
/// would be added.
///
/// Reads stay in Riverpod stream providers (`app_providers.dart`): a `Stream`
/// already models live data, and wrapping it in a command object would only add
/// a layer between the database and the list.
library;

import '../../home/domain/project.dart';
import '../domain/project_name.dart';
import '../../../data/repositories/project_repository.dart';

/// The outcome of a write. Never an exception: a failed save is a state the UI
/// must render, not a crash it must survive.
sealed class ProjectWriteResult {
  const ProjectWriteResult();
}

/// The write succeeded. [project] is the persisted row as saved.
final class ProjectSaved extends ProjectWriteResult {
  const ProjectSaved(this.project);

  final Project project;
}

/// The write was rejected before touching the database, because the name was
/// empty or too long. Carries the validation so the field can show why.
final class ProjectRejected extends ProjectWriteResult {
  const ProjectRejected(this.validation);

  final ProjectNameValidation validation;
}

/// The write reached the database and failed. [cause] is for logging, not for
/// display: the UI says the save did not happen and offers a retry, because a
/// SQLite exception message is not something a machinist should have to read.
final class ProjectWriteFailed extends ProjectWriteResult {
  const ProjectWriteFailed(this.cause);

  final Object cause;
}

/// The write was refused because a *value* collides — today: a job number
/// already used by another project. Unlike [ProjectWriteFailed] this message
/// is meant for the user: it names the field and the fix.
final class ProjectConflict extends ProjectWriteResult {
  const ProjectConflict(this.message);

  final String message;
}

class ProjectActions {
  const ProjectActions(this._repository);

  final ProjectRepository _repository;

  /// Validates [rawName], then creates. Returns the persisted project so the
  /// caller can navigate straight to its details screen.
  Future<ProjectWriteResult> create(String rawName) async {
    final ProjectNameValidation validation = ProjectName.validate(rawName);
    if (!validation.isValid) return ProjectRejected(validation);
    try {
      final Project saved = await _repository.create(validation.value);
      return ProjectSaved(saved);
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }

  /// Renames an existing project. A blank name is a rejection, not a no-op:
  /// silently keeping the old name would look like the save worked.
  Future<ProjectWriteResult> rename(Project current, String rawName) async {
    final ProjectNameValidation validation = ProjectName.validate(rawName);
    if (!validation.isValid) return ProjectRejected(validation);

    // Nothing changed: report success without a write, so `updatedAt` does not
    // move for a no-op. Bumping it would reorder the dashboard for no reason.
    if (validation.value == current.name) {
      return ProjectSaved(current);
    }

    try {
      await _repository.rename(current.id, validation.value);
      // The repository returns no row, so the caller's stream is what carries
      // the new name. This object only reflects what was asked for.
      return ProjectSaved(
        Project(
          id: current.id,
          name: validation.value,
          createdAt: current.createdAt,
          updatedAt: DateTime.now(),
        ),
      );
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }

  /// Soft-deletes (archive). The row and its timestamps survive, so a future
  /// archive view or undo has real data to restore rather than a guess.
  Future<ProjectWriteResult> delete(Project project) async {
    try {
      await _repository.softDelete(project.id);
      return ProjectSaved(project);
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }

  // ── Phase 06: workspace metadata ─────────────────────────────────────────

  /// Full metadata edit. Name still goes through [ProjectName] validation;
  /// a job-number collision surfaces as [ProjectConflict], not a generic
  /// failure, because the user can fix it by picking another number.
  Future<ProjectWriteResult> edit(
    Project current, {
    required String name,
    String? jobNumber,
    String? customerId,
    required String status,
    required String priority,
    DateTime? dueDate,
    String notes = '',
  }) async {
    final ProjectNameValidation validation = ProjectName.validate(name);
    if (!validation.isValid) return ProjectRejected(validation);
    try {
      await _repository.updateMetadata(
        current.id,
        name: validation.value,
        jobNumber: jobNumber,
        customerId: customerId,
        status: status,
        priority: priority,
        dueDate: dueDate,
        notes: notes,
      );
      return ProjectSaved(current.copyWith(
        name: validation.value,
        jobNumber: jobNumber ?? '',
        clearJobNumber: jobNumber == null || jobNumber.trim().isEmpty,
        customerId: customerId ?? '',
        clearCustomer: customerId == null || customerId.isEmpty,
        status: status,
        priority: priority,
        dueDate: dueDate ?? DateTime(0),
        clearDueDate: dueDate == null,
        notes: notes,
        updatedAt: DateTime.now(),
      ));
    } on ProjectWriteConflict catch (e) {
      return ProjectConflict(e.message);
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }

  /// Duplicates the project (metadata + part/material associations).
  Future<ProjectWriteResult> duplicate(Project source) async {
    try {
      final Project copy = await _repository.duplicate(source);
      return ProjectSaved(copy);
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }

  /// Un-archives: clears the archive flag so the dashboard shows it again.
  Future<ProjectWriteResult> reopen(Project project) async {
    try {
      await _repository.reopen(project.id);
      return ProjectSaved(project.copyWith(
        clearDeletedAt: true,
        updatedAt: DateTime.now(),
      ));
    } catch (error) {
      return ProjectWriteFailed(error);
    }
  }
}
