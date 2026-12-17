/// Backup format v5 — the Phase 05 cutting sections (cutJobs, cutPlans,
/// stockItems, stockMovements).
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
/// Fixtures come straight from [BackupFormat.build] with a hand-signed
/// downgrade where a v4 file is needed — no mocked parser, no shortcut
/// around the checksum.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

BackupProject _project() => BackupProject(
      id: 'p1',
      name: 'Booth',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );

BackupCutJob _job({String id = 'cj1', String? projectId = 'p1'}) =>
    BackupCutJob(
      id: id,
      name: 'Shell blanks',
      mode: 'cut2d',
      units: 'mm',
      constraintsJson: '{"trimM":0,"kerfM":0.003}',
      piecesJson: '[{"id":"p1","label":"Blank","widthM":0.6,"heightM":0.4,'
          '"quantity":4}]',
      stockSpecsJson: '[{"id":"s1","label":"Sheet","widthM":2.44,'
          '"heightM":1.22,"quantity":10}]',
      projectId: projectId,
      createdAt: DateTime.utc(2026, 3, 1),
      updatedAt: DateTime.utc(2026, 3, 2),
    );

BackupCutPlan _plan({String id = 'cp1', String jobId = 'cj1'}) =>
    BackupCutPlan(
      id: id,
      cutJobId: jobId,
      revision: 1,
      name: 'Revision 1',
      strategy: 'guillotine-bssf',
      payloadJson: '{"plan":{"mode":"cut2d"},"input":{"mode":"cut2d"}}',
      status: 'validated',
      stockTouched: false,
      createdAt: DateTime.utc(2026, 3, 3),
      updatedAt: DateTime.utc(2026, 3, 3),
    );

BackupStockItem _stockItem({
  String id = 'si1',
  String? sourceCutJobId,
  String? projectId = 'p1',
}) =>
    BackupStockItem(
      id: id,
      name: 'Sheet 2440×1220',
      kind: 'sheet',
      materialId: 'A36',
      widthM: 2.44,
      heightM: 1.22,
      lengthM: 0,
      quantity: 10,
      reserved: 0,
      unitCost: 4500,
      currency: 'PKR',
      isOffcut: false,
      sourceStockItemId: null,
      sourceCutJobId: sourceCutJobId,
      projectId: projectId,
      createdAt: DateTime.utc(2026, 3, 1),
    );

BackupStockMovement _movement({
  String id = 'op-1',
  String stockId = 'si1',
  String kind = 'receive',
  int delta = 10,
  String? jobId,
}) =>
    BackupStockMovement(
      id: id,
      stockItemId: stockId,
      kind: kind,
      deltaQty: delta,
      cutJobId: jobId,
      note: '',
      createdAt: DateTime.utc(2026, 3, 4),
    );

Map<String, Object?> _doc({
  List<BackupCutJob>? jobs,
  List<BackupCutPlan>? plans,
  List<BackupStockItem>? stock,
  List<BackupStockMovement>? moves,
}) =>
    BackupFormat.build(
      projects: <BackupProject>[_project()],
      settings: null,
      createdAt: DateTime.utc(2026, 3, 5),
      cutJobs: jobs ?? <BackupCutJob>[_job()],
      cutPlans: plans ?? <BackupCutPlan>[_plan()],
      stockItems: stock ?? <BackupStockItem>[_stockItem()],
      stockMovements: moves ?? <BackupStockMovement>[_movement()],
    );

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc)));

Map<String, Object?> _signed(Map<String, Object?> unsigned) {
  final Map<String, Object?> base = Map<String, Object?>.from(unsigned)
    ..remove('checksum');
  final String sum =
      sha256.convert(utf8.encode(BackupFormat.canonicalJson(base))).toString();
  return <String, Object?>{...base, 'checksum': sum};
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
  group('v5 writing and round trip', () {
    test('build writes the current format with the four cutting sections',
        () {
      final Map<String, Object?> doc = _doc();
      expect(doc['formatVersion'], kBackupFormatVersion);
      expect(doc['schemaVersion'], kBackupSchemaVersion);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents['cutJobs'], hasLength(1));
      expect(contents['cutPlans'], hasLength(1));
      expect(contents['stockItems'], hasLength(1));
      expect(contents['stockMovements'], hasLength(1));
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest['cutJobCount'], 1);
      expect(manifest['stockMovementCount'], 1);
    });

    test('round trip keeps every cutting field', () {
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_doc()));
      final BackupCutJob j = parsed.cutJobs!.single;
      expect(j.id, 'cj1');
      expect(j.mode, 'cut2d');
      expect(j.units, 'mm');
      expect(j.projectId, 'p1');
      expect(j.piecesJson, contains('Blank'));
      final BackupCutPlan pl = parsed.cutPlans!.single;
      expect(pl.cutJobId, 'cj1');
      expect(pl.strategy, 'guillotine-bssf');
      expect(pl.status, 'validated');
      final BackupStockItem si = parsed.stockItems!.single;
      expect(si.widthM, closeTo(2.44, 1e-12));
      expect(si.unitCost, closeTo(4500, 1e-9));
      final BackupStockMovement mv = parsed.stockMovements!.single;
      expect(mv.id, 'op-1');
      expect(mv.deltaQty, 10);
      expect(parsed.cutJobCount, 1);
      expect(parsed.stockMovementCount, 1);
    });

    test('editing a cutting section invalidates the checksum', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>);
      final List<Object?> jobs =
          List<Object?>.from(contents['cutJobs'] as List<Object?>);
      final Map<String, Object?> entry =
          Map<String, Object?>.from(jobs.single as Map<String, Object?>);
      entry['name'] = 'Tampered';
      jobs[0] = entry;
      contents['cutJobs'] = jobs;
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..['contents'] = contents;
      // Original checksum kept — the hash is what must catch this.
      expect(
        () => BackupFormat.parse(_bytes(tampered)),
        throwsA(isA<BackupFormatException>().having(
            (BackupFormatException e) => e.reason,
            'reason',
            BackupRejection.checksumMismatch)),
      );
    });
  });

  group('v5 refusals', () {
    test('a plan whose job is missing in this file is refused', () {
      final Map<String, Object?> doc =
          _doc(plans: <BackupCutPlan>[_plan(jobId: 'ghost')]);
      expectRejection(doc, BackupRejection.invalidCutRecord);
    });

    test('a movement whose stock item is missing is refused', () {
      final Map<String, Object?> doc =
          _doc(moves: <BackupStockMovement>[_movement(stockId: 'ghost')]);
      expectRejection(doc, BackupRejection.invalidCutRecord);
    });

    test('a job pointing at an unknown project is refused', () {
      final Map<String, Object?> doc =
          _doc(jobs: <BackupCutJob>[_job(projectId: 'ghost')]);
      expectRejection(doc, BackupRejection.invalidCutRecord);
    });

    test('duplicate operation ids are refused (no double deduction ever)',
        () {
      final Map<String, Object?> doc = _doc(
        moves: <BackupStockMovement>[
          _movement(id: 'op-1'),
          _movement(id: 'op-1'),
        ],
      );
      expectRejection(doc, BackupRejection.duplicateCutId);
    });

    test('duplicate job ids are refused', () {
      final Map<String, Object?> doc = _doc(
        jobs: <BackupCutJob>[_job(id: 'cj1'), _job(id: 'cj1')],
        plans: <BackupCutPlan>[],
        stock: <BackupStockItem>[],
        moves: <BackupStockMovement>[],
      );
      expectRejection(doc, BackupRejection.duplicateCutId);
    });

    test('manifest count lying about the cutting sections is refused', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['cutJobCount'] = 7;
      final Map<String, Object?> lying = Map<String, Object?>.from(doc)
        ..['manifest'] = manifest
        ..remove('checksum');
      expectRejection(_signed(lying), BackupRejection.countMismatch);
    });

    test('a stock item reserving more than it holds is refused', () {
      final Map<String, Object?> doc = _doc(
        stock: <BackupStockItem>[
          BackupStockItem(
            id: 'si1',
            name: 'Sheet',
            kind: 'sheet',
            materialId: '',
            widthM: 1,
            heightM: 1,
            lengthM: 0,
            quantity: 2,
            reserved: 5,
            unitCost: null,
            currency: '',
            isOffcut: false,
            sourceStockItemId: null,
            sourceCutJobId: null,
            projectId: null,
            createdAt: DateTime.utc(2026, 3, 1),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidCutRecord);
    });
  });

  group('v4 files still restore (keep-current semantics)', () {
    test('a v4 file parses with all cutting sections null', () {
      final Map<String, Object?> built = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(built['contents'] as Map<String, Object?>)
            ..remove('cutJobs')
            ..remove('cutPlans')
            ..remove('stockItems')
            ..remove('stockMovements')
            ..remove('customers')
            ..remove('quotations')
            ..remove('quoteLines')
            ..remove('invoices')
            ..remove('projectServiceLinks')
            ..remove('machines')
            ..remove('investigations')
            ..remove('inspections')
            ..remove('serviceRecords')
            ..remove('maintenanceSchedules')
        ..remove('modelDocuments')
        ..remove('drawingDocuments')
        ..remove('drawingAnnotations')
        ..remove('nestingJobs')
        ..remove('nestingPlans')
        ..remove('mechanicalAssemblies');
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(built['manifest'] as Map<String, Object?>)
            ..remove('cutJobCount')
            ..remove('cutPlanCount')
            ..remove('stockItemCount')
            ..remove('stockMovementCount')
            ..remove('customerCount')
            ..remove('quotationCount')
            ..remove('quoteLineCount')
            ..remove('invoiceCount')
            ..remove('serviceLinkCount')
            ..remove('machineCount')
            ..remove('investigationCount')
            ..remove('inspectionCount')
            ..remove('serviceRecordCount')
            ..remove('scheduleCount')
        ..remove('modelDocumentCount')
        ..remove('drawingDocumentCount')
        ..remove('drawingAnnotationCount')
        ..remove('nestingJobCount')
        ..remove('nestingPlanCount')
        ..remove('mechanicalAssemblyCount');
      final Map<String, Object?> v4 = Map<String, Object?>.from(built)
        ..remove('checksum')
        ..['formatVersion'] = 4
        ..['schemaVersion'] = 5
        ..['contents'] = contents
        ..['manifest'] = manifest;
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_signed(v4)));
      expect(parsed.cutJobs, isNull,
          reason: 'null means restore leaves current cutting state alone');
      expect(parsed.cutPlans, isNull);
      expect(parsed.stockItems, isNull);
      expect(parsed.stockMovements, isNull);
      expect(parsed.cutJobCount, 0);
    });

    test('a v4 manifest claiming Phase 05 counts is refused', () {
      final Map<String, Object?> built = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(built['contents'] as Map<String, Object?>)
            ..remove('cutJobs')
            ..remove('cutPlans')
            ..remove('stockItems')
            ..remove('stockMovements');
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(built['manifest'] as Map<String, Object?>)
            ..['cutJobCount'] = 1;
      final Map<String, Object?> v4 = Map<String, Object?>.from(built)
        ..remove('checksum')
        ..['formatVersion'] = 4
        ..['schemaVersion'] = 5
        ..['contents'] = contents
        ..['manifest'] = manifest;
      expectRejection(_signed(v4), BackupRejection.countMismatch);
    });

    test('a v4 file carrying Phase 05 sections is refused', () {
      final Map<String, Object?> built = _doc();
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(built['manifest'] as Map<String, Object?>)
            ..remove('cutJobCount')
            ..remove('cutPlanCount')
            ..remove('stockItemCount')
            ..remove('stockMovementCount');
      // Keep the Phase 05 sections under test but remove all later
      // sections and counts, so no unrelated version gate fires first.
      final Map<String, Object?> contents =
          Map<String, Object?>.from(built['contents'] as Map<String, Object?>);
      for (final String key in <String>[
        'customers', 'quotations', 'quoteLines', 'invoices',
        'projectServiceLinks', 'machines', 'investigations', 'inspections',
        'serviceRecords', 'maintenanceSchedules', 'modelDocuments',
        'drawingDocuments', 'drawingAnnotations', 'nestingJobs',
        'nestingPlans', 'mechanicalAssemblies',
      ]) {
        contents.remove(key);
      }
      for (final String key in <String>[
        'customerCount', 'quotationCount', 'quoteLineCount', 'invoiceCount',
        'serviceLinkCount', 'machineCount', 'investigationCount',
        'inspectionCount', 'serviceRecordCount', 'scheduleCount',
        'modelDocumentCount', 'drawingDocumentCount', 'drawingAnnotationCount',
        'nestingJobCount', 'nestingPlanCount', 'mechanicalAssemblyCount',
      ]) {
        manifest.remove(key);
      }
      final Map<String, Object?> v4 = Map<String, Object?>.from(built)
        ..remove('checksum')
        ..['formatVersion'] = 4
        ..['schemaVersion'] = 5
        ..['contents'] = contents
        ..['manifest'] = manifest;
      expectRejection(_signed(v4), BackupRejection.invalidStructure);
    });
  });
}
