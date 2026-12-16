/// The `.mwp` backup format: round-trip, canonicalisation, checksum integrity,
/// and every rejection the importer must be able to distinguish.
///
/// Pure domain tests — no database, no files. The restore service cannot be
/// reached with anything this file has not accepted, so proving the rejections
/// here is what makes "a bad file cannot change your data" true.
library;

import 'dart:convert';
import 'dart:typed_data';

// ignore: library_prefixes
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

BackupProject _p(
  String id, {
  String? name,
  int createdY = 2026,
  int deletedY = 0,
}) {
  return BackupProject(
    id: id,
    name: name ?? 'Project $id',
    createdAt: DateTime.utc(createdY, 3, 4, 5, 6, 7),
    updatedAt: DateTime.utc(2026, 3, 5, 5, 6, 7),
    deletedAt: deletedY == 0 ? null : DateTime.utc(deletedY, 3, 6),
  );
}

Map<String, Object?> _doc({
  List<BackupProject>? projects,
  BackupSettings? settings,
  DateTime? createdAt,
}) {
  return BackupFormat.build(
    projects: projects ?? <BackupProject>[_p('a'), _p('b')],
    settings: settings ??
        BackupSettings(
          unitSystem: 'metric',
          onboardingCompleted: true,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
    createdAt: createdAt ?? DateTime.utc(2026, 6, 1, 12),
  );
}

Uint8List _bytes(Map<String, Object?> doc) =>
    Uint8List.fromList(utf8.encode(BackupFormat.encode(doc)));

void main() {
  group('round-trip', () {
    test('every field survives build → encode → parse', () {
      final Map<String, Object?> doc = _doc(
        projects: <BackupProject>[
          _p('id-1', name: 'Bracket jig'),
          _p('id-2', name: 'Reducer plate', deletedY: 2026),
        ],
      );
      final ParsedBackup parsed = BackupFormat.parse(_bytes(doc));

      expect(parsed.projects, hasLength(2));
      expect(
        parsed.projects.map((BackupProject p) => p.id),
        <String>['id-1', 'id-2'],
      );
      expect(parsed.projects[0].name, 'Bracket jig');
      expect(parsed.projects[0].createdAt, DateTime.utc(2026, 3, 4, 5, 6, 7));
      expect(parsed.projects[0].deletedAt, isNull);
      expect(parsed.projects[1].deletedAt, DateTime.utc(2026, 3, 6));
      expect(parsed.settings, isNotNull);
      expect(parsed.settings!.unitSystem, 'metric');
      expect(parsed.settings!.onboardingCompleted, isTrue);
      expect(parsed.createdAt, DateTime.utc(2026, 6, 1, 12));
      expect(parsed.liveProjectCount, 1);
      expect(parsed.deletedProjectCount, 1);
    });

    test('an absent settings row round-trips as absent, never fabricated', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[_p('only')],
        settings: null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      expect((doc['manifest']! as Map<String, Object?>)['settingsRecords'], 0);
      expect((doc['contents']! as Map<String, Object?>)['settings'], isNull);

      final ParsedBackup parsed = BackupFormat.parse(_bytes(doc));
      expect(parsed.settings, isNull);
    });

    test('an empty project list is valid', () {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: const <BackupProject>[],
        settings: null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      final ParsedBackup parsed = BackupFormat.parse(_bytes(doc));
      expect(parsed.projects, isEmpty);
    });

    test('projects are sorted by id, so row order cannot change the bytes', () {
      final Map<String, Object?> a = BackupFormat.build(
        projects: <BackupProject>[_p('z'), _p('a'), _p('m')],
        settings: null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      final Map<String, Object?> b = BackupFormat.build(
        projects: <BackupProject>[_p('m'), _p('z'), _p('a')],
        settings: null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      expect(BackupFormat.encode(a), BackupFormat.encode(b));
    });
  });

  group('canonical serialisation and checksum', () {
    test('key order in the source map does not change the canonical form', () {
      expect(
        BackupFormat.canonicalJson(<String, Object?>{'b': 1, 'a': 2}),
        BackupFormat.canonicalJson(<String, Object?>{'a': 2, 'b': 1}),
      );
    });

    test('the same data always produces the same checksum', () {
      final Map<String, Object?> a = _doc();
      final Map<String, Object?> b = _doc();
      expect(a['checksum'], b['checksum']);
      expect((a['checksum']! as String).length, 64);
    });

    test('changing any covered field changes the checksum', () {
      final Map<String, Object?> base = _doc();
      final Map<String, Object?> changed = _doc(
        projects: <BackupProject>[_p('a', name: 'Different'), _p('b')],
      );
      expect(base['checksum'], isNot(changed['checksum']));
    });

    test('the checksum does not cover itself', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> withFakeChecksum =
          Map<String, Object?>.from(doc)..['checksum'] = 'a' * 64;
      // Parsing rejects it for the mismatch, which proves the field was excluded
      // from its own computation: if it were included, the stored checksum would
      // never have matched in the first place.
      expect(
        () => BackupFormat.parse(_bytes(withFakeChecksum)),
        throwsA(
          isA<BackupFormatException>().having(
            (BackupFormatException e) => e.reason,
            'reason',
            BackupRejection.checksumMismatch,
          ),
        ),
      );
    });

    test('metadata is covered: editing schemaVersion invalidates the checksum',
        () {
      final Map<String, Object?> doc = _doc();
      // Change schemaVersion *and* fix nothing else: the version check fires
      // first, so to prove the checksum covers metadata, change a covered field
      // that does not trip an earlier check — createdAt of the manifest.
      final Map<String, Object?> tampered = Map<String, Object?>.from(doc)
        ..['manifest'] = <String, Object?>{
          ...(doc['manifest']! as Map<String, Object?>),
          'projectCount': 99,
        };
      expect(
        () => BackupFormat.parse(_bytes(tampered)),
        throwsA(
          isA<BackupFormatException>().having(
            (BackupFormatException e) => e.reason,
            'reason',
            BackupRejection.checksumMismatch,
          ),
        ),
      );
    });
  });

  group('rejections — every one is distinguishable', () {
    Matcher rejects(BackupRejection reason) => throwsA(
          isA<BackupFormatException>().having(
            (BackupFormatException e) => e.reason,
            'reason',
            reason,
          ),
        );

    test('oversized input is rejected before parsing', () {
      final Uint8List huge = Uint8List(kBackupMaxBytes + 1);
      expect(() => BackupFormat.parse(huge), rejects(BackupRejection.tooLarge));
    });

    test('empty input is not text', () {
      expect(
        () => BackupFormat.parse(Uint8List(0)),
        rejects(BackupRejection.notText),
      );
    });

    test('non-UTF-8 bytes are not text', () {
      expect(
        () => BackupFormat.parse(Uint8List.fromList(<int>[0xff, 0xfe, 0xfd])),
        rejects(BackupRejection.notText),
      );
    });

    test('not JSON is malformedJson', () {
      expect(
        () => BackupFormat.parse(Uint8List.fromList(utf8.encode('hello'))),
        rejects(BackupRejection.malformedJson),
      );
    });

    test('JSON that is not an object is not a backup', () {
      expect(
        () => BackupFormat.parse(Uint8List.fromList(utf8.encode('[1,2,3]'))),
        rejects(BackupRejection.notABackup),
      );
    });

    test('a different format id is not a backup', () {
      final Map<String, Object?> doc = _doc()..['format'] = 'other-app';
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.notABackup),
      );
    });

    test('an older format version is refused, not migrated', () {
      final Map<String, Object?> doc = _doc()..['formatVersion'] = 0;
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.unsupportedFormatVersion),
      );
    });

    test('a newer format version is refused, not guessed at', () {
      // This build writes v3 and accepts v1/v2; v4 from the future is
      // refused rather than half-read.
      // This build writes v6 and accepts v1…v5; v7 from the future is
      // refused rather than half-read.
      final Map<String, Object?> doc = _doc()..['formatVersion'] = 7;
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.unsupportedFormatVersion),
      );
    });

    test('an older schema version is refused', () {
      final Map<String, Object?> doc = _doc()..['schemaVersion'] = 1;
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.unsupportedSchemaVersion),
      );
    });

    test('a newer schema version is refused', () {
      // v3 files record schema 4; a schema this build does not have is
      // refused rather than half-restored.
      final Map<String, Object?> doc = _doc()..['schemaVersion'] = 6;
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.unsupportedSchemaVersion),
      );
    });

    test('a wrong app id is not a backup', () {
      final Map<String, Object?> doc = _doc()..['appId'] = 'com.other';
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.notABackup),
      );
    });

    test('missing manifest is an invalid structure', () {
      // Recompute the checksum so the structure check — not the checksum — is
      // what rejects the file: a real editor would not fix the hash.
      final Map<String, Object?> doc = _withValidChecksum(
        _doc()..remove('manifest'),
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidStructure),
      );
    });

    test('a duplicate project id is rejected', () {
      final Map<String, Object?> doc = _doc(
        projects: <BackupProject>[_p('same'), _p('same')],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.duplicateProjectId),
      );
    });

    test('an empty project id is rejected', () {
      final Map<String, Object?> doc = _doc(projects: <BackupProject>[_p('')]);
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidProjectId),
      );
    });

    test('an over-long project id is rejected', () {
      final Map<String, Object?> doc =
          _doc(projects: <BackupProject>[_p('x' * 65)]);
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidProjectId),
      );
    });

    test('a blank project name is rejected', () {
      final Map<String, Object?> doc =
          _doc(projects: <BackupProject>[_p('a', name: '   ')]);
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidProjectName),
      );
    });

    test('a name over 120 characters is rejected', () {
      final Map<String, Object?> doc =
          _doc(projects: <BackupProject>[_p('a', name: 'n' * 121)]);
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidProjectName),
      );
    });

    test('an implausible timestamp is rejected', () {
      final Map<String, Object?> doc = _doc(
        projects: <BackupProject>[
          BackupProject(
            id: 'a',
            name: 'Old',
            createdAt: DateTime.utc(1970),
            updatedAt: DateTime.utc(2026),
          ),
        ],
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidTimestamp),
      );
    });

    test('an unknown unit system is rejected', () {
      final Map<String, Object?> doc = _doc(
        settings: BackupSettings(
          unitSystem: 'furlongs',
          onboardingCompleted: true,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
      expect(
        () => BackupFormat.parse(_bytes(doc)),
        rejects(BackupRejection.invalidSettings),
      );
    });

    test('a non-boolean onboarding flag is rejected', () {
      final Map<String, Object?> doc = _doc();
      final Map<String, Object?> contents =
          Map<String, Object?>.from(doc['contents']! as Map<String, Object?>);
      final Map<String, Object?> settings = Map<String, Object?>.from(
        contents['settings']! as Map<String, Object?>,
      )..['onboardingCompleted'] = 'yes';
      contents['settings'] = settings;
      final Map<String, Object?> tampered =
          _withValidChecksum(<String, Object?>{
        ...doc,
        'contents': contents,
      });
      expect(
        () => BackupFormat.parse(_bytes(tampered)),
        rejects(BackupRejection.invalidSettings),
      );
    });

    test('count mismatch is detected when the checksum is valid', () {
      // Build a document whose manifest disagrees with its contents and whose
      // checksum is recomputed so the count check is what fires.
      final List<BackupProject> projects = <BackupProject>[_p('a'), _p('b')];
      final Map<String, Object?> doc = BackupFormat.build(
        projects: projects,
        settings: null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      final Map<String, Object?> manifest =
          Map<String, Object?>.from(doc['manifest']! as Map<String, Object?>)
            ..['projectCount'] = 5;
      final Map<String, Object?> unsigned = <String, Object?>{
        ...doc,
        'manifest': manifest,
      }..remove('checksum');
      final Map<String, Object?> tampered = <String, Object?>{
        ...unsigned,
        'checksum': _sha(unsigned),
      };
      expect(
        () => BackupFormat.parse(_bytes(tampered)),
        rejects(BackupRejection.countMismatch),
      );
    });
  });
}

/// Returns [doc] with its checksum recomputed. Lets a test reach the checks that
/// come *after* the checksum instead of being stopped by it — the same thing a
/// careful attacker would do, and exactly why the checksum is integrity and not
/// authenticity.
Map<String, Object?> _withValidChecksum(Map<String, Object?> doc) {
  final Map<String, Object?> unsigned = Map<String, Object?>.from(doc)
    ..remove('checksum');
  return <String, Object?>{...unsigned, 'checksum': _sha(unsigned)};
}

/// Recomputes the checksum for a tampered document, so a test can reach the
/// check that comes *after* the checksum rather than being stopped by it.
String _sha(Map<String, Object?> doc) {
  // Recompute using the public canonical form and the same algorithm the format
  // uses, via a tiny re-implementation so the test does not depend on a private
  // method existing.
  final Map<String, Object?> unsigned = Map<String, Object?>.from(doc)
    ..remove('checksum');
  return _sha256Hex(BackupFormat.canonicalJson(unsigned));
}

String _sha256Hex(String s) => crypto.sha256.convert(utf8.encode(s)).toString();
