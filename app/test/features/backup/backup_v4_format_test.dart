/// Backup format v4 — the Phase 04 fabrication-designs section.
///
/// Not executed in the authoring workspace (analyze/test are owner-run).
/// Fixtures come straight from [BackupFormat.build], the same hand-assembly
/// a real file has: no mocked parser, no in-memory shortcut around the
/// checksum.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

BackupProject _datedProject() => BackupProject(
      id: 'p1',
      name: 'Booth',
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );

BackupFabricationDesign _design({
  String id = 'fd1',
  String? projectId = 'p1',
  String name = 'Shell A',
  String familyId = 'cylinder',
}) =>
    BackupFabricationDesign(
      id: id,
      projectId: projectId,
      name: name,
      familyId: familyId,
      engineId: 'f01-cylinder',
      engineVersion: 1,
      revision: 1,
      status: 'valid',
      quantity: 2,
      thicknessM: 0.004,
      inputsJson: '{"D":0.2,"L":0.5}',
      patternJson: '{"familyId":"$familyId","designId":"x","pieces":[]}',
      fingerprint: 'abc123',
      createdAt: DateTime.utc(2026, 2, 1),
      updatedAt: DateTime.utc(2026, 2, 2),
    );

/// This file pins the **v4 read path**: the document is downgraded
/// exactly the way a real v4 file looks — format 4, schema 5, no Phase
/// 05/06/07 sections or counts, re-signed.
Map<String, Object?> _doc({List<BackupFabricationDesign>? designs}) {
  final Map<String, Object?> built = BackupFormat.build(
    projects: <BackupProject>[_datedProject()],
    settings: null,
    createdAt: DateTime.utc(2026, 3, 1),
    fabricationDesigns: designs ?? <BackupFabricationDesign>[_design()],
  );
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
  final Map<String, Object?> unsigned = Map<String, Object?>.from(built)
    ..remove('checksum')
    ..['formatVersion'] = 4
    ..['schemaVersion'] = 5
    ..['contents'] = contents
    ..['manifest'] = manifest;
  return _signed(unsigned);
}

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc)));

void expectRejection(Map<String, Object?> doc, BackupRejection reason) {
  expect(
    () => BackupFormat.parse(_bytes(doc)),
    throwsA(isA<BackupFormatException>()
        .having((BackupFormatException e) => e.reason, 'reason', reason)),
    reason: 'expected rejection ${reason.name}',
  );
}

void main() {
  group('v4 writing and round trip', () {
    test('the v4 fixture carries format 4 / schema 5 with the fabrication '
        'section',
        () {
      final Map<String, Object?> doc = _doc();
      expect(doc['formatVersion'], 4);
      expect(doc['schemaVersion'], 5);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents['fabricationDesigns'], hasLength(1));
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest['fabricationDesignCount'], 1);
    });

    test('round trip keeps every fabrication field', () {
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_doc()));
      expect(parsed.fabricationDesigns, hasLength(1));
      final BackupFabricationDesign d = parsed.fabricationDesigns!.single;
      expect(d.id, 'fd1');
      expect(d.projectId, 'p1');
      expect(d.name, 'Shell A');
      expect(d.familyId, 'cylinder');
      expect(d.engineId, 'f01-cylinder');
      expect(d.status, 'valid');
      expect(d.quantity, 2);
      expect(d.thicknessM, 0.004);
      expect(d.inputsJson, '{"D":0.2,"L":0.5}');
      expect(d.fingerprint, 'abc123');
      expect(parsed.fabricationDesignCount, 1);
    });

    test('editing the fabrication section invalidates the checksum', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>);
      final List<Object?> designs =
          List<Object?>.from(contents['fabricationDesigns'] as List<Object?>);
      final Map<String, Object?> entry =
          Map<String, Object?>.from(designs.single as Map<String, Object?>);
      entry['name'] = 'Tampered';
      designs[0] = entry;
      contents['fabricationDesigns'] = designs;
      // Original checksum kept — the hash is what must catch this.
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..['contents'] = contents;
      expectRejection(tampered, BackupRejection.checksumMismatch);
    });
  });

  group('v4 field validation', () {
    test('a dangling projectId refuses', () {
      final Map<String, Object?> doc =
          _doc(designs: <BackupFabricationDesign>[_design(projectId: 'ghost')]);
      // Re-sign after hand-building so the field check, not the checksum,
      // is what rejects.
      final Map<String, Object?> unsigned = Map<String, Object?>.from(doc)
        ..remove('checksum');
      expectRejection(_signed(unsigned), BackupRejection.invalidFabricationDesign);
    });

    test('a duplicated design id refuses', () {
      final Map<String, Object?> doc = _doc(
        designs: <BackupFabricationDesign>[_design(), _design()],
      );
      expectRejection(doc, BackupRejection.duplicateFabricationId);
    });

    test('inputsJson over 64 KB refuses', () {
      final String big = '{"pad":"${'x' * (64 * 1024 + 1)}"}';
      final BackupFabricationDesign d = BackupFabricationDesign(
        id: 'fd1',
        projectId: null,
        name: 'Big',
        familyId: 'cylinder',
        engineId: 'f01-cylinder',
        engineVersion: 1,
        revision: 1,
        status: 'valid',
        quantity: 1,
        thicknessM: 0.004,
        inputsJson: big,
        patternJson: '{"familyId":"cylinder"}',
        fingerprint: 'f',
        createdAt: DateTime.utc(2026, 2, 1),
        updatedAt: DateTime.utc(2026, 2, 1),
      );
      expectRejection(
        _signed(Map<String, Object?>.from(
                _doc(designs: <BackupFabricationDesign>[d]))
            ..remove('checksum')),
        BackupRejection.invalidFabricationDesign,
      );
    });

    test('patternJson that is not JSON refuses', () {
      final BackupFabricationDesign d = BackupFabricationDesign(
        id: 'fd1',
        projectId: null,
        name: 'Bad',
        familyId: 'cylinder',
        engineId: 'f01-cylinder',
        engineVersion: 1,
        revision: 1,
        status: 'valid',
        quantity: 1,
        thicknessM: 0.004,
        inputsJson: '{}',
        patternJson: 'not-json',
        fingerprint: 'f',
        createdAt: DateTime.utc(2026, 2, 1),
        updatedAt: DateTime.utc(2026, 2, 1),
      );
      expectRejection(
        _signed(Map<String, Object?>.from(
                _doc(designs: <BackupFabricationDesign>[d]))
            ..remove('checksum')),
        BackupRejection.invalidFabricationDesign,
      );
    });

    test('patternJson familyId disagreeing with the row refuses', () {
      final BackupFabricationDesign d = _design(familyId: 'flange');
      // _design builds patternJson with familyId 'flange' — build a
      // disagreeing one by hand.
      final BackupFabricationDesign mismatched = BackupFabricationDesign(
        id: d.id,
        projectId: d.projectId,
        name: d.name,
        familyId: 'flange',
        engineId: d.engineId,
        engineVersion: d.engineVersion,
        revision: d.revision,
        status: d.status,
        quantity: d.quantity,
        thicknessM: d.thicknessM,
        inputsJson: d.inputsJson,
        patternJson: '{"familyId":"cylinder"}',
        fingerprint: d.fingerprint,
        createdAt: d.createdAt,
        updatedAt: d.updatedAt,
      );
      expectRejection(
        _signed(Map<String, Object?>.from(
                _doc(designs: <BackupFabricationDesign>[mismatched]))
            ..remove('checksum')),
        BackupRejection.invalidFabricationDesign,
      );
    });

    test('manifest count disagreeing with the section refuses', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['fabricationDesignCount'] = 7;
      expectRejection(
        _signed(Map<String, Object?>.from(doc)
          ..remove('checksum')
          ..['manifest'] = manifest),
        BackupRejection.countMismatch,
      );
    });

    test('a v3 file (no section) parses with designs null', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents'] as Map<String, Object?>)
            ..remove('fabricationDesigns');
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..remove('fabricationDesignCount');
      final Map<String, Object?> v3 = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['formatVersion'] = 3
        ..['schemaVersion'] = kBackupLegacyV3SchemaVersion
        ..['contents'] = contents
        ..['manifest'] = manifest;
      final ParsedBackup parsed = BackupFormat.parse(_bytes(_signed(v3)));
      expect(parsed.fabricationDesigns, isNull,
          reason: 'null means restore leaves current designs alone');
      expect(parsed.fabricationDesignCount, 0);
    });
  });
}

/// Re-signs a hand-modified document (strip → canonical hash → reinsert),
/// the same operation the import path performs.
Map<String, Object?> _signed(Map<String, Object?> unsigned) {
  final Map<String, Object?> base = Map<String, Object?>.from(unsigned)
    ..remove('checksum');
  final String sum =
      sha256.convert(utf8.encode(BackupFormat.canonicalJson(base))).toString();
  return <String, Object?>{...base, 'checksum': sum};
}
