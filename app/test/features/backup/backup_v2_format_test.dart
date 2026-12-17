/// Backup format v2: the Phase 02 sections, v1 compatibility, and every
/// refusal that keeps a bad file from touching user data.
///
/// Pure Dart — no database, no file I/O. This build writes v3 (see
/// backup_v3_format_test.dart), so the v2 fixture here is produced by taking
/// a real v3 document, removing the Phase 03 sections and counts, pinning
/// the version fields back and recomputing the checksum with the same public
/// canonical-JSON + SHA-256 path the writer uses — exactly what a Phase 02
/// build would have written. The v1 fixture strips the Phase 02 sections
/// from that on top, which is exactly what a Phase 01 build would have
/// written.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

Map<String, Object?> _signed(Map<String, Object?> unsigned) {
  final String canonical = BackupFormat.canonicalJson(unsigned);
  final String sum = sha256.convert(utf8.encode(canonical)).toString();
  return <String, Object?>{...unsigned, 'checksum': sum};
}

BackupSavedPart _saved({String id = 'sp-1', String designation = '6204-2RS'}) {
  return BackupSavedPart(
    id: id,
    partId: 'brg-6204-2rs',
    designation: designation,
    family: 'bearing',
    description: 'Deep groove ball bearing, contact seals',
    manufacturer: null,
    note: 'for the 20 mm shaft',
    catalogueVersion: 1,
    snapshotJson:
        '{"id":"brg-6204-2rs","designation":"6204-2RS","version":1}',
    createdAt: DateTime.utc(2026, 12, 12, 9, 30),
    updatedAt: DateTime.utc(2026, 12, 12, 10, 0),
  );
}

BackupProjectPart _assoc({String savedPartId = 'sp-1', String projectId = 'p-1'}) {
  return BackupProjectPart(
    savedPartId: savedPartId,
    projectId: projectId,
    createdAt: DateTime.utc(2026, 12, 12, 10, 5),
  );
}

Map<String, Object?> _v2Doc({
  List<BackupSavedPart> savedParts = const <BackupSavedPart>[],
  List<BackupProjectPart> projectParts = const <BackupProjectPart>[],
}) {
  final Map<String, Object?> built = BackupFormat.build(
    projects: <BackupProject>[
      BackupProject(
        id: 'p-1',
        name: 'Pump rebuild',
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 2),
        deletedAt: null,
      ),
    ],
    settings: BackupSettings(
      unitSystem: 'metric',
      onboardingCompleted: true,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
    createdAt: DateTime.utc(2026, 12, 12),
    savedParts: savedParts,
    projectParts: projectParts,
  );
  // A genuine v2 document: this build's v3 output with the Phase 03
  // sections and counts removed and the versions pinned back, re-signed
  // with the same public path the writer uses.
  final Map<String, Object?> contents =
      Map<String, Object?>.from(built['contents'] as Map<String, Object?>)
        ..remove('calculationHistory')
        ..remove('calcPresets')
        ..remove('customFormulas')
        ..remove('materialLinks')
        // Every phase after v2 goes too — a genuine v2 file never carried
        // them (Phase 04–07 sections and counts).
        ..remove('fabricationDesigns')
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
        ..remove('calculationCount')
        ..remove('presetCount')
        ..remove('formulaCount')
        ..remove('materialLinkCount')
        ..remove('fabricationDesignCount')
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
    ..['formatVersion'] = 2
    ..['schemaVersion'] = kBackupLegacyV2SchemaVersion
    ..['contents'] = contents
    ..['manifest'] = manifest;
  return _signed(unsigned);
}

/// A genuine Phase 01-shaped document: v1 format, schema 2, no Phase 02 or
/// Phase 03 sections and none of their manifest counts.
Map<String, Object?> _v1Doc() {
  final Map<String, Object?> v2 = _v2Doc();
  final Map<String, Object?> contents =
      Map<String, Object?>.from(v2['contents'] as Map<String, Object?>)
        ..remove('savedParts')
        ..remove('projectParts')
        // Already absent after the v2 downgrade; removed anyway so this
        // fixture stays genuine if that ever changes.
        ..remove('calculationHistory')
        ..remove('calcPresets')
        ..remove('customFormulas')
        ..remove('materialLinks');
  final Map<String, Object?> manifest =
      Map<String, Object?>.from(v2['manifest'] as Map<String, Object?>)
        ..remove('savedPartCount')
        ..remove('associationCount')
        ..remove('calculationCount')
        ..remove('presetCount')
        ..remove('formulaCount')
        ..remove('materialLinkCount');
  final Map<String, Object?> unsigned = Map<String, Object?>.from(v2)
    ..remove('checksum')
    ..['formatVersion'] = 1
    ..['schemaVersion'] = kBackupLegacyV1SchemaVersion
    ..['manifest'] = manifest
    ..['contents'] = contents;
  return _signed(unsigned);
}

void expectRejection(Map<String, Object?> doc, BackupRejection reason) {
  expect(
    () => BackupFormat.parse(
      Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc))),
    ),
    throwsA(isA<BackupFormatException>()
        .having((BackupFormatException e) => e.reason, 'reason', reason)),
    reason: 'expected rejection ${reason.name}',
  );
}

void main() {
  group('v2 writing and round trip', () {
    test('build writes format 9 / schema 10 with every section', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[
          BackupProject(
            id: 'p-1',
            name: 'Pump rebuild',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 2),
            deletedAt: null,
          ),
        ],
        settings: BackupSettings(
          unitSystem: 'metric',
          onboardingCompleted: true,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 1),
        ),
        createdAt: DateTime.utc(2026, 12, 12),
        savedParts: <BackupSavedPart>[_saved()],
        projectParts: <BackupProjectPart>[_assoc()],
      );
      expect(doc['formatVersion'], kBackupFormatVersion);
      expect(doc['formatVersion'], 9);
      expect(doc['schemaVersion'], kBackupSchemaVersion);
      expect(doc['schemaVersion'], 10);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents['savedParts'], hasLength(1));
      expect(contents['projectParts'], hasLength(1));
      expect(contents['calculationHistory'], isEmpty);
      expect(contents['calcPresets'], isEmpty);
      expect(contents['customFormulas'], isEmpty);
      expect(contents['materialLinks'], isEmpty);
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest['savedPartCount'], 1);
      expect(manifest['associationCount'], 1);
      expect(manifest['calculationCount'], 0);
      expect(manifest['presetCount'], 0);
      expect(manifest['formulaCount'], 0);
      expect(manifest['materialLinkCount'], 0);
    });

    test('the v2 fixture is a genuine v2 document', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved()],
        projectParts: <BackupProjectPart>[_assoc()],
      );
      expect(doc['formatVersion'], 2);
      expect(doc['schemaVersion'], kBackupLegacyV2SchemaVersion);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents.containsKey('calculationHistory'), isFalse);
      expect(contents.containsKey('calcPresets'), isFalse);
      expect(contents.containsKey('customFormulas'), isFalse);
      expect(contents.containsKey('materialLinks'), isFalse);
      expect(contents['savedParts'], hasLength(1));
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest.containsKey('calculationCount'), isFalse);
      expect(manifest.containsKey('presetCount'), isFalse);
      expect(manifest.containsKey('formulaCount'), isFalse);
      expect(manifest.containsKey('materialLinkCount'), isFalse);
      final ParsedBackup parsed = BackupFormat.parse(
        Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc))),
      );
      expect(parsed.savedParts, hasLength(1));
      expect(parsed.calculationHistory, isNull,
          reason: 'a v2 file never carries Phase 03 — restore keeps current');
      expect(parsed.calcPresets, isNull);
      expect(parsed.customFormulas, isNull);
      expect(parsed.materialLinks, isNull);
    });

    test('round-trip preserves the snapshot and note exactly', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[
          _saved(),
          _saved(id: 'sp-2', designation: 'M6×1'),
        ],
        projectParts: <BackupProjectPart>[
          _assoc(),
          _assoc(savedPartId: 'sp-2'),
        ],
      );
      final ParsedBackup parsed = BackupFormat.parse(
        Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(doc))),
      );
      expect(parsed.savedParts, hasLength(2));
      expect(parsed.projectParts, hasLength(2));
      final BackupSavedPart first = parsed.savedParts!
          .firstWhere((BackupSavedPart s) => s.id == 'sp-1');
      expect(first.designation, '6204-2RS');
      expect(first.family, 'bearing');
      expect(first.note, 'for the 20 mm shaft');
      expect(first.catalogueVersion, 1);
      expect(
        first.snapshotJson,
        '{"id":"brg-6204-2rs","designation":"6204-2RS","version":1}',
      );
      expect(parsed.savedPartCount, 2);
    });

    test('empty sections are honest empties, not nulls', () {
      final ParsedBackup parsed = BackupFormat.parse(
        Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(_v2Doc()))),
      );
      expect(parsed.savedParts, isNotNull);
      expect(parsed.savedParts, isEmpty);
      expect(parsed.projectParts, isNotNull);
      expect(parsed.projectParts, isEmpty);
      expect(parsed.savedPartCount, 0);
      // Phase 03 did not exist in v2: null (leave current data alone), never
      // an empty list, which would mean "replace with nothing".
      expect(parsed.calculationHistory, isNull);
      expect(parsed.calcPresets, isNull);
      expect(parsed.customFormulas, isNull);
      expect(parsed.materialLinks, isNull);
    });
  });

  group('v1 compatibility — Phase 01 files still restore', () {
    test('a genuine v1 document parses with null sections', () {
      final ParsedBackup parsed = BackupFormat.parse(
        Uint8List.fromList(utf8.encode(BackupFormat.canonicalJson(_v1Doc()))),
      );
      expect(parsed.projects, hasLength(1));
      expect(parsed.settings, isNotNull);
      // Null (not empty) is what tells the restore to leave favourites alone.
      expect(parsed.savedParts, isNull);
      expect(parsed.projectParts, isNull);
      expect(parsed.savedPartCount, 0);
      expect(parsed.calculationHistory, isNull);
      expect(parsed.calcPresets, isNull);
      expect(parsed.customFormulas, isNull);
      expect(parsed.materialLinks, isNull);
    });

    test('v1 with schema 3 is refused — versions stay pinned in pairs', () {
      final Map<String, Object?> doc = _v1Doc()
        ..['schemaVersion'] = 3
        ..remove('checksum');
      expectRejection(_signed(doc), BackupRejection.unsupportedSchemaVersion);
    });

    test('v2 with schema 2 is refused the same way', () {
      final Map<String, Object?> doc = _v2Doc()
        ..['schemaVersion'] = 2
        ..remove('checksum');
      expectRejection(_signed(doc), BackupRejection.unsupportedSchemaVersion);
    });

    test('format versions outside the supported range are refused', () {
      final Map<String, Object?> older = _v1Doc()
        ..['formatVersion'] = 0
        ..remove('checksum');
      expectRejection(_signed(older), BackupRejection.unsupportedFormatVersion);
      final Map<String, Object?> newer = _v2Doc()
        ..['formatVersion'] = kBackupFormatVersion + 1
        ..remove('checksum');
      expectRejection(_signed(newer), BackupRejection.unsupportedFormatVersion);
    });

    test('a v1 manifest claiming saved parts is refused', () {
      final Map<String, Object?> doc = _v1Doc();
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['savedPartCount'] = 3;
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['manifest'] = manifest;
      expectRejection(_signed(tampered), BackupRejection.countMismatch);
    });
  });

  group('v2 section validation', () {
    test('duplicate saved ids refuse', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved(), _saved()],
      );
      expectRejection(doc, BackupRejection.duplicateSavedId);
    });

    test('duplicate associations refuse', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved()],
        projectParts: <BackupProjectPart>[_assoc(), _assoc()],
      );
      expectRejection(doc, BackupRejection.duplicateAssociation);
    });

    test('unknown family refuses', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[
          BackupSavedPart(
            id: 'sp-1',
            partId: 'x',
            designation: 'X',
            family: 'gearbox', // not a Phase 02 family
            description: 'd',
            catalogueVersion: 1,
            snapshotJson: '{"a":1}',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidSavedPart);
    });

    test('snapshot that is not a JSON object refuses', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[
          BackupSavedPart(
            id: 'sp-1',
            partId: 'x',
            designation: 'X',
            family: 'bearing',
            description: 'd',
            catalogueVersion: 1,
            snapshotJson: 'not json at all',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        ],
      );
      expectRejection(doc, BackupRejection.invalidSavedPart);
    });

    test('manifest count disagreeing with contents refuses', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved()],
      );
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest'] as Map<String, Object?>)
            ..['savedPartCount'] = 5;
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..remove('checksum')
        ..['manifest'] = manifest;
      expectRejection(_signed(tampered), BackupRejection.countMismatch);
    });

    test('an association with an empty savedPartId refuses', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved()],
        projectParts: <BackupProjectPart>[
          _assoc(savedPartId: '   '),
        ],
      );
      expectRejection(doc, BackupRejection.invalidAssociation);
    });
  });
}
