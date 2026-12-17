/// Phase 08 persistence: imported model documents, drawing documents +
/// annotations, and irregular-nesting jobs + plans.
///
/// Lean drift repositories over the schema-v9 tables. Every operation
/// the spec requires is real: save, reopen, edit, rename, duplicate,
/// delete, project association and append-only plan history (a new run
/// appends a [NestingPlanRow] — an old plan is never replaced).
library;

import 'package:drift/drift.dart';

import '../../core/utils/id.dart';
import '../database/app_database.dart';
import '../database/tables.dart';

// ── imported 3D models ──────────────────────────────────────────────────────

class ModelDocumentRepository {
  ModelDocumentRepository(this._db);

  final AppDatabase _db;

  Stream<List<ModelDocumentRow>> watchAll() {
    return (_db.select(_db.modelDocuments)
          ..orderBy([
            (ModelDocuments t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<ModelDocumentRow>> watchForProject(String projectId) {
    return (_db.select(_db.modelDocuments)
          ..where((ModelDocuments t) => t.projectId.equals(projectId))
          ..orderBy([
            (ModelDocuments t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<ModelDocumentRow?> byId(String id) =>
      (_db.select(_db.modelDocuments)..where((ModelDocuments t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<String> insertImported({
    required String name,
    required String family,
    required String filePath,
    String? originalFileName,
    String licence = '',
    String attribution = '',
    String geometryRevision = '',
    int triangleCount = 0,
    int byteSize = 0,
    int componentCount = 0,
    String? projectId,
  }) async {
    final DateTime now = DateTime.now();
    final String id = newUuidV4();
    await _db.into(_db.modelDocuments).insert(ModelDocumentsCompanion(
          id: Value<String>(id),
          projectId: Value<String?>(projectId),
          name: Value<String>(name),
          family: Value<String>(family),
          sourceKind: const Value<String>('imported'),
          filePath: Value<String>(filePath),
          originalFileName: Value<String?>(originalFileName),
          licence: Value<String>(licence),
          attribution: Value<String>(attribution),
          geometryRevision: Value<String>(geometryRevision),
          triangleCount: Value<int>(triangleCount),
          byteSize: Value<int>(byteSize),
          componentCount: Value<int>(componentCount),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ));
    return id;
  }

  Future<void> rename(String id, String name) =>
      _update(id, ModelDocumentsCompanion(
        name: Value<String>(name),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  Future<void> setProject(String id, String? projectId) =>
      _update(id, ModelDocumentsCompanion(
        projectId: Value<String?>(projectId),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  Future<void> recordExport(String id, String path) =>
      _update(id, ModelDocumentsCompanion(
        lastExportPath: Value<String?>(path),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  /// Duplicate keeps geometry identity (same file) under a new row —
  /// the copy can be renamed or re-associated independently.
  Future<String> duplicate(String id) async {
    final ModelDocumentRow? row = await byId(id);
    if (row == null) {
      throw StateError('model document $id not found');
    }
    final DateTime now = DateTime.now();
    final String newId = newUuidV4();
    await _db.into(_db.modelDocuments).insert(ModelDocumentsCompanion(
          id: Value<String>(newId),
          projectId: Value<String?>(row.projectId),
          name: Value<String>('${row.name} (copy)'),
          family: Value<String>(row.family),
          sourceKind: Value<String>(row.sourceKind),
          filePath: Value<String>(row.filePath),
          originalFileName: Value<String?>(row.originalFileName),
          licence: Value<String>(row.licence),
          attribution: Value<String>(row.attribution),
          geometryRevision: Value<String>(row.geometryRevision),
          triangleCount: Value<int>(row.triangleCount),
          byteSize: Value<int>(row.byteSize),
          componentCount: Value<int>(row.componentCount),
          technicalReviewStatus: Value<String>(row.technicalReviewStatus),
          lastExportPath: Value<String?>(row.lastExportPath),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ));
    return newId;
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.modelDocuments)
          ..where((ModelDocuments t) => t.id.equals(id)))
        .go();
  }

  Future<void> _update(String id, ModelDocumentsCompanion patch) async {
    await (_db.update(_db.modelDocuments)
          ..where((ModelDocuments t) => t.id.equals(id)))
        .write(patch);
  }
}

// ── drawings + annotations ──────────────────────────────────────────────────

class DrawingRepository {
  DrawingRepository(this._db);

  final AppDatabase _db;

  Stream<List<DrawingDocumentRow>> watchAll() {
    return (_db.select(_db.drawingDocuments)
          ..orderBy([
            (DrawingDocuments t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<DrawingDocumentRow>> watchForProject(String projectId) {
    return (_db.select(_db.drawingDocuments)
          ..where((DrawingDocuments t) => t.projectId.equals(projectId))
          ..orderBy([
            (DrawingDocuments t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<DrawingDocumentRow?> byId(String id) =>
      (_db.select(_db.drawingDocuments)
            ..where((DrawingDocuments t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<String> insertDocument({
    required String title,
    required String sourceKind,
    required String originalPath,
    required int originalBytes,
    required double widthPt,
    required double heightPt,
    int pageIndex = 0,
    int pageCount = 1,
    String? projectId,
    String? calibrationJson,
  }) async {
    final DateTime now = DateTime.now();
    final String id = newUuidV4();
    await _db.into(_db.drawingDocuments).insert(DrawingDocumentsCompanion(
          id: Value<String>(id),
          projectId: Value<String?>(projectId),
          title: Value<String>(title),
          sourceKind: Value<String>(sourceKind),
          originalPath: Value<String>(originalPath),
          originalBytes: Value<int>(originalBytes),
          pageIndex: Value<int>(pageIndex),
          pageCount: Value<int>(pageCount),
          widthPt: Value<double>(widthPt),
          heightPt: Value<double>(heightPt),
          calibrationJson: Value<String?>(calibrationJson),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ));
    return id;
  }

  Future<void> rename(String id, String title) => _updateDoc(id,
      DrawingDocumentsCompanion(
        title: Value<String>(title),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  Future<void> setProject(String id, String? projectId) => _updateDoc(id,
      DrawingDocumentsCompanion(
        projectId: Value<String?>(projectId),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  /// Calibration is a snapshot record — replacing it stores the NEW
  /// calibration while the old one stays recoverable in exports/notes
  /// only through history: we keep the previous JSON under
  /// `calibrationHistory` inside the new payload? No — honest approach:
  /// the row stores the CURRENT calibration; older calibrations survive
  /// in annotated-drawing exports that were made under them. Stated in
  /// the m69 UI copy.
  Future<void> setCalibration(String id, String? calibrationJson) =>
      _updateDoc(id, DrawingDocumentsCompanion(
        calibrationJson: Value<String?>(calibrationJson),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  Future<void> recordExport(String id, String path) => _updateDoc(id,
      DrawingDocumentsCompanion(
        lastExportPath: Value<String?>(path),
        updatedAt: Value<DateTime>(DateTime.now()),
      ));

  Future<void> deleteDocument(String id) async {
    // Annotations follow their document (required parent id — no
    // honest orphan state).
    await (_db.delete(_db.drawingAnnotations)
          ..where((DrawingAnnotations t) => t.documentId.equals(id)))
        .go();
    await (_db.delete(_db.drawingDocuments)
          ..where((DrawingDocuments t) => t.id.equals(id)))
        .go();
  }

  Stream<List<DrawingAnnotationRow>> watchAnnotations(String documentId) {
    return (_db.select(_db.drawingAnnotations)
          ..where((DrawingAnnotations t) => t.documentId.equals(documentId))
          ..orderBy([
            (DrawingAnnotations t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc),
          ]))
        .watch();
  }

  Future<String> insertAnnotation({
    required String documentId,
    required String kind,
    required String dataJson,
    String? projectId,
  }) async {
    final DateTime now = DateTime.now();
    final String id = newUuidV4();
    await _db.into(_db.drawingAnnotations).insert(DrawingAnnotationsCompanion(
          id: Value<String>(id),
          documentId: Value<String>(documentId),
          projectId: Value<String?>(projectId),
          kind: Value<String>(kind),
          dataJson: Value<String>(dataJson),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ));
    return id;
  }

  Future<void> updateAnnotation(String id, String dataJson) async {
    await (_db.update(_db.drawingAnnotations)
          ..where((DrawingAnnotations t) => t.id.equals(id)))
        .write(DrawingAnnotationsCompanion(
          dataJson: Value<String>(dataJson),
          updatedAt: Value<DateTime>(DateTime.now()),
        ));
  }

  Future<void> deleteAnnotation(String id) async {
    await (_db.delete(_db.drawingAnnotations)
          ..where((DrawingAnnotations t) => t.id.equals(id)))
        .go();
  }

  Future<void> _updateDoc(String id, DrawingDocumentsCompanion patch) async {
    await (_db.update(_db.drawingDocuments)
          ..where((DrawingDocuments t) => t.id.equals(id)))
        .write(patch);
  }
}

// ── nesting jobs + plans ────────────────────────────────────────────────────

class NestingRepository {
  NestingRepository(this._db);

  final AppDatabase _db;

  Stream<List<NestingJobRow>> watchAll() {
    return (_db.select(_db.nestingJobs)
          ..orderBy([
            (NestingJobs t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Stream<List<NestingJobRow>> watchForProject(String projectId) {
    return (_db.select(_db.nestingJobs)
          ..where((NestingJobs t) => t.projectId.equals(projectId))
          ..orderBy([
            (NestingJobs t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<NestingJobRow?> jobById(String id) =>
      (_db.select(_db.nestingJobs)..where((NestingJobs t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<String> saveJob({
    required String name,
    required String inputJson,
    String units = 'mm',
    String? provenanceJson,
    String? projectId,
    String? id,
  }) async {
    final DateTime now = DateTime.now();
    if (id != null) {
      await (_db.update(_db.nestingJobs)
            ..where((NestingJobs t) => t.id.equals(id)))
          .write(NestingJobsCompanion(
            name: Value<String>(name),
            inputJson: Value<String>(inputJson),
            units: Value<String>(units),
            provenanceJson: Value<String?>(provenanceJson),
            updatedAt: Value<DateTime>(now),
          ));
      return id;
    }
    final String newId = newUuidV4();
    await _db.into(_db.nestingJobs).insert(NestingJobsCompanion(
          id: Value<String>(newId),
          projectId: Value<String?>(projectId),
          name: Value<String>(name),
          units: Value<String>(units),
          inputJson: Value<String>(inputJson),
          provenanceJson: Value<String?>(provenanceJson),
          createdAt: Value<DateTime>(now),
          updatedAt: Value<DateTime>(now),
        ));
    return newId;
  }

  Future<void> renameJob(String id, String name) async {
    await (_db.update(_db.nestingJobs)
          ..where((NestingJobs t) => t.id.equals(id)))
        .write(NestingJobsCompanion(
          name: Value<String>(name),
          updatedAt: Value<DateTime>(DateTime.now()),
        ));
  }

  Future<void> setJobProject(String id, String? projectId) async {
    await (_db.update(_db.nestingJobs)
          ..where((NestingJobs t) => t.id.equals(id)))
        .write(NestingJobsCompanion(
          projectId: Value<String?>(projectId),
          updatedAt: Value<DateTime>(DateTime.now()),
        ));
  }

  /// Deleting a job removes its plans too — the parent id is required,
  /// so there is no honest orphan state.
  Future<void> deleteJob(String id) async {
    await (_db.delete(_db.nestingPlans)
          ..where((NestingPlans t) => t.jobId.equals(id)))
        .go();
    await (_db.delete(_db.nestingJobs)
          ..where((NestingJobs t) => t.id.equals(id)))
        .go();
  }

  Stream<List<NestingPlanRow>> watchPlans(String jobId) {
    return (_db.select(_db.nestingPlans)
          ..where((NestingPlans t) => t.jobId.equals(jobId))
          ..orderBy([
            (NestingPlans t) =>
                OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  Future<NestingPlanRow?> planById(String id) =>
      (_db.select(_db.nestingPlans)..where((NestingPlans t) => t.id.equals(id)))
          .getSingleOrNull();

  /// Append-only: every run stores a NEW plan row. [planJson] is the
  /// full CutPlanResult payload — historical plans are never rewritten.
  Future<String> appendPlan({
    required String jobId,
    required String planJson,
    required String strategy,
    required bool complete,
    required int unplacedCount,
    required double utilization,
  }) async {
    final String id = newUuidV4();
    await _db.into(_db.nestingPlans).insert(NestingPlansCompanion(
          id: Value<String>(id),
          jobId: Value<String>(jobId),
          planJson: Value<String>(planJson),
          strategy: Value<String>(strategy),
          complete: Value<bool>(complete),
          unplacedCount: Value<int>(unplacedCount),
          utilization: Value<double>(utilization),
          createdAt: Value<DateTime>(DateTime.now()),
        ));
    return id;
  }

  Future<void> deletePlan(String id) async {
    await (_db.delete(_db.nestingPlans)
          ..where((NestingPlans t) => t.id.equals(id)))
        .go();
  }
}
