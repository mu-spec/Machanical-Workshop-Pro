/// Phase 08 persistence against real in-memory SQLite: model document
/// CRUD + duplicate, drawing/annotation replace semantics with cascade
/// delete, and append-only nesting plans with job cascade.
///
/// What is real: the database (drift `NativeDatabase.memory` through
/// the app's own `AppDatabase`) and the repositories.
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/repositories/phase08_repository.dart';

void main() {
  late AppDatabase db;
  late ModelDocumentRepository models;
  late DrawingRepository drawings;
  late NestingRepository nesting;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    models = ModelDocumentRepository(db);
    drawings = DrawingRepository(db);
    nesting = NestingRepository(db);
  });

  tearDown(() async => db.close());

  group('ModelDocumentRepository', () {
    test('insert → watch → rename → duplicate → delete', () async {
      final String id = await models.insertImported(
        name: 'My rotor',
        family: 'imported',
        filePath: '/tmp/rotor.glb',
        originalFileName: 'rotor.glb',
        licence: 'CC BY4.0',
        attribution: 'me',
        triangleCount: 900,
        byteSize: 12000,
        componentCount: 3,
      );
      List<ModelDocumentRow> rows = await models.watchAll().first;
      expect(rows, hasLength(1));
      expect(rows.single.licence, 'CC BY4.0');
      expect(rows.single.sourceKind, 'imported');

      await models.rename(id, 'Rotor A');
      rows = await models.watchAll().first;
      expect(rows.single.name, 'Rotor A');

      final String copyId = await models.duplicate(id);
      rows = await models.watchAll().first;
      expect(rows, hasLength(2));
      expect(
        rows.firstWhere((ModelDocumentRow r) => r.id == copyId).name,
        'Rotor A (copy)',
      );

      await models.delete(id);
      rows = await models.watchAll().first;
      expect(rows, hasLength(1));
      expect(rows.single.id, copyId);
    });

    test('project association moves a row between scopes', () async {
      final String id = await models.insertImported(
        name: 'm',
        family: 'imported',
        filePath: '/tmp/m.glb',
      );
      await models.setProject(id, 'proj-9');
      ModelDocumentRow row = (await models.byId(id))!;
      expect(row.projectId, 'proj-9');
      await models.setProject(id, null);
      row = (await models.byId(id))!;
      expect(row.projectId, isNull);
      expect(await models.watchForProject('proj-9').first, isEmpty);
    });
  });

  group('DrawingRepository', () {
    test('document + annotations save, replace and cascade delete',
        () async {
      final String docId = await drawings.insertDocument(
        title: 'Plate PDF',
        sourceKind: 'pdf',
        originalPath: '/tmp/plate.pdf',
        originalBytes: 5000,
        widthPt: 595,
        heightPt: 842,
        calibrationJson: '{"method":"uniformScale"}',
      );
      await drawings.insertAnnotation(
          documentId: docId, kind: 'dimension', dataJson: '{"id":"a"}');
      await drawings.insertAnnotation(
          documentId: docId, kind: 'text', dataJson: '{"id":"b"}');
      List<DrawingAnnotationRow> annos =
          await drawings.watchAnnotations(docId).first;
      expect(annos, hasLength(2));

      // Replace semantics: delete + re-insert (editor save path).
      for (final DrawingAnnotationRow a
          in await drawings.watchAnnotations(docId).first) {
        await drawings.deleteAnnotation(a.id);
      }
      await drawings.insertAnnotation(
          documentId: docId, kind: 'line', dataJson: '{"id":"c"}');
      annos = await drawings.watchAnnotations(docId).first;
      expect(annos, hasLength(1));
      expect(annos.single.kind, 'line');

      await drawings.setCalibration(docId, '{"method":"homographyQuad"}');
      final DrawingDocumentRow doc = (await drawings.byId(docId))!;
      expect(doc.calibrationJson, contains('homographyQuad'));

      await drawings.deleteDocument(docId);
      expect(await drawings.watchAll().first, isEmpty);
      expect(await drawings.watchAnnotations(docId).first, isEmpty,
          reason: 'annotations never outlive their document');
    });
  });

  group('NestingRepository', () {
    test('plans are append-only history; deleting a job removes plans',
        () async {
      final String jobId = await nesting.saveJob(
        name: 'Run1',
        inputJson: '{"mode":"polygon"}',
        provenanceJson: '{"designId":"D1"}',
      );
      await nesting.appendPlan(
        jobId: jobId,
        planJson: '{"v":1}',
        strategy: 'polygon-bottom-left-first-fit',
        complete: true,
        unplacedCount: 0,
        utilization: 0.9,
      );
      await nesting.appendPlan(
        jobId: jobId,
        planJson: '{"v":2}',
        strategy: 'polygon-bottom-left-first-fit',
        complete: false,
        unplacedCount: 3,
        utilization: 0.4,
      );
      List<NestingPlanRow> plans = await nesting.watchPlans(jobId).first;
      expect(plans, hasLength(2),
          reason: 'a new run appends — the old plan is never replaced');
      expect(plans.first.utilization, 0.9,
          reason: 'newest first: the first run is still on top');

      final NestingJobRow? job = await nesting.jobById(jobId);
      expect(job!.provenanceJson, contains('D1'));

      await nesting.renameJob(jobId, 'Renamed');
      expect((await nesting.jobById(jobId))!.name, 'Renamed');

      await nesting.deleteJob(jobId);
      plans = await nesting.watchPlans(jobId).first;
      expect(plans, isEmpty, reason: 'plans never orphan');
      expect(await nesting.watchAll().first, isEmpty);
    });

    test('job update path keeps id stable', () async {
      final String jobId = await nesting.saveJob(
        name: 'A',
        inputJson: '{}',
      );
      final String again = await nesting.saveJob(
        id: jobId,
        name: 'B',
        inputJson: '{"x":1}',
      );
      expect(again, jobId);
      expect((await nesting.jobById(jobId))!.name, 'B');
      expect(await nesting.watchAll().first, hasLength(1));
    });
  });
}
