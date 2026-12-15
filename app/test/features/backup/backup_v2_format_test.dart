/// Backup format v2: the Phase 02 sections, v1 compatibility, and every
/// refusal that keeps a bad file from touching user data.
///
/// Pure Dart — no database, no file I/O. The v1 fixture is produced by
/// taking a real v2 document, removing the Phase 02 sections and rewriting
/// the version fields — the checksum is recomputed with the same public
/// canonical-JSON + SHA-256 path the writer uses, so the fixture is exactly
/// what a Phase 01 build would have written.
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
  return BackupFormat.build(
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
}

/// A genuine Phase 01-shaped document: v1 format, schema 2, no Phase 02
/// sections and no new manifest counts.
Map<String, Object?> _v1Doc() {
  final Map<String, Object?> v2 = _v2Doc();
  final Map<String, Object?> contents =
      Map<String, Object?>.from(v2['contents'] as Map<String, Object?>)
        ..remove('savedParts')
        ..remove('projectParts');
  final Map<String, Object?> manifest =
      Map<String, Object?>.from(v2['manifest'] as Map<String, Object?>)
        ..remove('savedPartCount')
        ..remove('associationCount');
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
    test('build writes format 2 / schema 3 with both sections', () {
      final Map<String, Object?> doc = _v2Doc(
        savedParts: <BackupSavedPart>[_saved()],
        projectParts: <BackupProjectPart>[_assoc()],
      );
      expect(doc['formatVersion'], kBackupFormatVersion);
      expect(doc['formatVersion'], 2);
      expect(doc['schemaVersion'], kBackupSchemaVersion);
      expect(doc['schemaVersion'], 3);
      final Map<String, Object?> contents =
          doc['contents'] as Map<String, Object?>;
      expect(contents['savedParts'], hasLength(1));
      expect(contents['projectParts'], hasLength(1));
      final Map<String, Object?> manifest =
          doc['manifest'] as Map<String, Object?>;
      expect(manifest['savedPartCount'], 1);
      expect(manifest['associationCount'], 1);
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

    test('format versions outside {1, 2} are refused', () {
      final Map<String, Object?> older = _v1Doc()
        ..['formatVersion'] = 0
        ..remove('checksum');
      expectRejection(_signed(older), BackupRejection.unsupportedFormatVersion);
      final Map<String, Object?> newer = _v2Doc()
        ..['formatVersion'] = 3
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
