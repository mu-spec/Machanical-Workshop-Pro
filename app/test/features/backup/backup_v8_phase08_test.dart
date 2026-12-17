/// Backup format v8 (Phase 08): the five new sections and their
/// counts, record validation, the version boundary that refuses a
/// pre-v8 file carrying Phase 08 data, cross-link referential checks,
/// and the build-writes-current-constants rule the stale convention
/// requires.
///
/// Fixtures come from the current writer, then downgrade exactly the
/// way a real older file would look (sections + counts removed,
/// version fields rewritten, re-signed through the public canonical
/// JSON + SHA-256 path). When a future phase adds sections, this
/// helper strips them too — the target here is always the v8 era.
///
/// Pure Dart — no database, no file I/O.
/// Not executed in the authoring workspace (analyze/test are owner-run).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

Map<String, Object?> _signed(Map<String, Object?> unsigned) {
  final Map<String, Object?> payload = Map<String, Object?>.from(unsigned)
    ..remove('checksum');
  final String canonical = BackupFormat.canonicalJson(payload);
  final String sum = sha256.convert(utf8.encode(canonical)).toString();
  return <String, Object?>{...payload, 'checksum': sum};
}

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(jsonEncode(_signed(doc))));

BackupProject _project() => BackupProject(
      id: 'p-1',
      name: 'Nesting job store',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
      deletedAt: null,
    );

BackupSettings _settings() => BackupSettings(
      unitSystem: 'metric',
      onboardingCompleted: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

BackupModelDocument _modelDoc({String id = 'm1', String? projectId}) =>
    BackupModelDocument(
      id: id,
      projectId: projectId,
      name: 'Bearing 6204',
      family: 'bearing',
      sourceKind: 'bundled',
      filePath: 'assets/models/bearing-6204.glb',
      originalFileName: null,
      licence: 'original-procedural',
      attribution: '',
      geometryRevision: 'g1',
      triangleCount: 4200,
      byteSize: 60000,
      componentCount: 5,
      technicalReviewStatus: 'pending-technical-review',
      lastExportPath: null,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );

BackupDrawingDocument _drawingDoc({String id = 'd1'}) =>
    BackupDrawingDocument(
      id: id,
      projectId: null,
      title: 'Shaft drawing',
      sourceKind: 'pdf',
      originalPath: '/docs/shaft.pdf',
      originalBytes: 12345,
      pageIndex: 0,
      pageCount: 2,
      widthPt: 595,
      heightPt: 842,
      calibrationJson: null,
      lastExportPath: null,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );

BackupDrawingAnnotation _annotation({String id = 'a1', String doc = 'd1'}) =>
    BackupDrawingAnnotation(
      id: id,
      documentId: doc,
      projectId: null,
      kind: 'dimension',
      dataJson: '{"id":"a1","kind":"dimension","points":[]}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );

BackupNestingJob _nestJob({String id = 'j1', String? projectId}) =>
    BackupNestingJob(
      id: id,
      projectId: projectId,
      name: 'Plate nesting',
      units: 'mm',
      inputJson: '{"mode":"polygon"}',
      provenanceJson: '{"designId":"D1"}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );

BackupNestingPlan _nestPlan({String id = 'n1', String job = 'j1'}) =>
    BackupNestingPlan(
      id: id,
      jobId: job,
      planJson: '{"mode":"polygon"}',
      strategy: 'polygon-bottom-left-first-fit',
      complete: true,
      unplacedCount: 0,
      utilization: 0.81,
      createdAt: DateTime.utc(2026, 12, 1),
    );

Map<String, Object?> _v8Doc({
  List<BackupModelDocument> models = const <BackupModelDocument>[],
  List<BackupDrawingDocument> drawings = const <BackupDrawingDocument>[],
  List<BackupDrawingAnnotation> annotations =
      const <BackupDrawingAnnotation>[],
  List<BackupNestingJob> jobs = const <BackupNestingJob>[],
  List<BackupNestingPlan> plans = const <BackupNestingPlan>[],
}) =>
    BackupFormat.build(
      projects: <BackupProject>[_project()],
      settings: _settings(),
      createdAt: DateTime.utc(2026, 12, 12),
      modelDocuments: models,
      drawingDocuments: drawings,
      drawingAnnotations: annotations,
      nestingJobs: jobs,
      nestingPlans: plans,
    );

/// Downgrade a current-writer document to the v8 era: strip every
/// Phase 08 section/count (optionally keeping them — that is how the
/// stale-file fixtures are built), drop anything a later phase added,
/// rewrite the version fields, and re-sign.
Map<String, Object?> _toV8(
  Map<String, Object?> current, {
  bool keepPhase08 = false,
}) {
  final Map<String, Object?> contents =
      Map<String, Object?>.from(current['contents'] as Map<String, Object?>);
  final Map<String, Object?> manifest =
      Map<String, Object?>.from(current['manifest'] as Map<String, Object?>);
  if (!keepPhase08) {
    contents
      ..remove('modelDocuments')
      ..remove('drawingDocuments')
      ..remove('drawingAnnotations')
      ..remove('nestingJobs')
      ..remove('nestingPlans');
    manifest
      ..remove('modelDocumentCount')
      ..remove('drawingDocumentCount')
      ..remove('drawingAnnotationCount')
      ..remove('nestingJobCount')
      ..remove('nestingPlanCount');
  }
  // A format-8 document predates mechanical assemblies (format 9).
  contents.remove('mechanicalAssemblies');
  manifest.remove('mechanicalAssemblyCount');
  return <String, Object?>{
    ...current,
    'formatVersion': 8,
    'schemaVersion': 9,
    'contents': contents,
    'manifest': manifest,
  }..remove('checksum');
}

void expectRejection(Map<String, Object?> doc, BackupRejection reason) {
  expect(
    () => BackupFormat.parse(_bytes(doc)),
    throwsA(isA<BackupFormatException>()
        .having((BackupFormatException e) => e.reason, 'reason', reason)),
    reason: 'expected rejection ${reason.name}',
  );
}

void main() {
  group('build writes the current constants (stale convention)', () {
    test('the writer stamps kBackupFormatVersion and kBackupSchemaVersion',
        () {
      final Map<String, Object?> doc = _v8Doc();
      expect(doc['formatVersion'], kBackupFormatVersion);
      expect(doc['schemaVersion'], kBackupSchemaVersion);
      // This test file targets the v8 era — keep the pair honest if a
      // future phase bumps either constant.
      expect(kBackupFormatVersion, greaterThanOrEqualTo(8));
      expect(kBackupSchemaVersion, greaterThanOrEqualTo(9));
    });
  });

  group('v8 sections round-trip', () {
    test('all five sections survive build → parse with counts', () {
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_v8Doc(
        models: <BackupModelDocument>[_modelDoc()],
        drawings: <BackupDrawingDocument>[_drawingDoc()],
        annotations: <BackupDrawingAnnotation>[_annotation()],
        jobs: <BackupNestingJob>[_nestJob()],
        plans: <BackupNestingPlan>[_nestPlan()],
      )));
      expect(parsed.modelDocuments, hasLength(1));
      expect(parsed.drawingDocuments, hasLength(1));
      expect(parsed.drawingAnnotations, hasLength(1));
      expect(parsed.nestingJobs, hasLength(1));
      expect(parsed.nestingPlans, hasLength(1));
      expect(parsed.modelDocumentCount, 1);
      expect(parsed.drawingDocumentCount, 1);
      expect(parsed.drawingAnnotationCount, 1);
      expect(parsed.nestingJobCount, 1);
      expect(parsed.nestingPlanCount, 1);
      expect(parsed.modelDocuments!.single.family, 'bearing');
      expect(parsed.nestingPlans!.single.strategy,
          'polygon-bottom-left-first-fit');
      expect(parsed.nestingJobs!.single.provenanceJson, contains('D1'));
    });

    test('present-but-empty sections parse as empty (replace with none)',
        () {
      final ParsedBackup parsed =
          BackupFormat.parse(_bytes(_v8Doc()));
      expect(parsed.modelDocuments, isEmpty);
      expect(parsed.drawingDocuments, isEmpty);
      expect(parsed.drawingAnnotations, isEmpty);
      expect(parsed.nestingJobs, isEmpty);
      expect(parsed.nestingPlans, isEmpty);
    });

    test('a dangling annotation document id is refused', () {
      expectRejection(
        _v8Doc(
          annotations: <BackupDrawingAnnotation>[
            _annotation(doc: 'missing-doc'),
          ],
        ),
        BackupRejection.invalidPhase08Record,
      );
    });

    test('a dangling nesting plan job id is refused', () {
      expectRejection(
        _v8Doc(
          plans: <BackupNestingPlan>[_nestPlan(job: 'missing-job')],
        ),
        BackupRejection.invalidPhase08Record,
      );
    });

    test('duplicate Phase 08 ids are refused', () {
      expectRejection(
        _v8Doc(
          models: <BackupModelDocument>[
            _modelDoc(id: 'dup'),
            _modelDoc(id: 'dup'),
          ],
        ),
        BackupRejection.duplicatePhase08Id,
      );
    });
  });

  group('version boundary', () {
    test('a pre-v9 manifest cannot claim mechanical assemblies', () {
      final Map<String, Object?> doc = _toV8(_v8Doc(), keepPhase08: true);
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['mechanicalAssemblyCount'] = 0;
      expectRejection(<String, Object?>{...doc, 'manifest': manifest},
          BackupRejection.countMismatch);
    });

    test('a genuine v7-era file (no Phase 08 sections) still parses', () {
      // Downgrade the current writer's output all the way to the v7
      // era: sections + counts gone, legacy schema pair, re-signed.
      final Map<String, Object?> doc = _toV8(
        _v8Doc(),
        keepPhase08: false,
      );
      final Map<String, Object?> v7 = <String, Object?>{
        ...doc,
        'formatVersion': 7,
        'schemaVersion': kBackupLegacyV7SchemaVersion,
      }..remove('checksum');
      final ParsedBackup parsed = BackupFormat.parse(_bytes(v7));
      expect(parsed.modelDocuments, isNull,
          reason: 'null section = the file predates Phase 08');
      expect(parsed.drawingDocuments, isNull);
      expect(parsed.drawingAnnotations, isNull);
      expect(parsed.nestingJobs, isNull);
      expect(parsed.nestingPlans, isNull);
      expect(parsed.modelDocumentCount, 0);
      expect(parsed.nestingPlanCount, 0);
    });

    test('a pre-v8 file CARRYING Phase 08 sections is refused', () {
      final Map<String, Object?> doc = _toV8(
        _v8Doc(models: <BackupModelDocument>[_modelDoc()]),
        keepPhase08: true,
      );
      // Format7 with its LEGACY schema pair (8) passes the version
      // gates, then the contents gate refuses Phase 08 data an older
      // writer could never have produced.
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..remove('modelDocumentCount')
            ..remove('drawingDocumentCount')
            ..remove('drawingAnnotationCount')
            ..remove('nestingJobCount')
            ..remove('nestingPlanCount');
      final Map<String, Object?> v7 = <String, Object?>{...doc}
        ..['formatVersion'] = 7
        ..['schemaVersion'] = kBackupLegacyV7SchemaVersion
        ..['manifest'] = manifest;
      expectRejection(v7, BackupRejection.invalidStructure);
    });

    test('a pre-v8 file CARRYING Phase 08 counts is refused', () {
      final Map<String, Object?> doc = _toV8(
        _v8Doc(models: <BackupModelDocument>[_modelDoc()]),
        keepPhase08: true,
      );
      final Map<String, Object?> v6 = <String, Object?>{...doc}
        ..['formatVersion'] = 6
        ..['schemaVersion'] = kBackupLegacyV6SchemaVersion;
      // Keep ONLY the Phase 08 counts (strip every section and every
      // other phase's counts) — so the refusal that fires is precisely
      // the pre-v8 Phase 08 count gate, not an earlier phase's.
      final Map<String, Object?> contents =
          Map<String, Object?>.from(v6['contents'] as Map<String, Object?>)
            ..remove('modelDocuments')
            ..remove('drawingDocuments')
            ..remove('drawingAnnotations')
            ..remove('nestingJobs')
            ..remove('nestingPlans')
            ..remove('machines')
            ..remove('investigations')
            ..remove('inspections')
            ..remove('serviceRecords')
            ..remove('maintenanceSchedules');
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(v6['manifest'] as Map<String, Object?>)
            ..remove('machineCount')
            ..remove('investigationCount')
            ..remove('inspectionCount')
            ..remove('serviceRecordCount')
            ..remove('scheduleCount');
      final Map<String, Object?> stripped = <String, Object?>{
        ...v6,
        'contents': contents,
        'manifest': manifest,
      }..remove('checksum');
      expectRejection(stripped, BackupRejection.countMismatch);
    });
  });

  group('record validation', () {
    test('a model document with a non-UTC-parseable timestamp is refused',
        () {
      final Map<String, Object?> doc = _v8Doc(
        models: <BackupModelDocument>[_modelDoc()],
      );
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>);
      final List<Object?> rows =
          List<Object?>.from(contents['modelDocuments'] as List<Object?>);
      final Map<String, Object?> row =
          Map<String, Object?>.from(rows.first as Map<String, Object?>);
      row['createdAt'] = 'not-a-date';
      rows[0] = row;
      contents['modelDocuments'] = rows;
      expectRejection(
        <String, Object?>{...doc, 'contents': contents}..remove('checksum'),
        BackupRejection.invalidPhase08Record,
      );
    });
  });
}
