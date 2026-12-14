/// Backup, restore and recovery against a real SQLite database and a fake file
/// gateway.
///
/// **What is real here and what is simulated.** The database is genuine — a
/// `NativeDatabase.memory()` behind the app's own `AppDatabase`, with the real
/// schema, the real `CHECK (id = 'app')` constraint and the real drift
/// transaction. The file gateway is a fake: it holds bytes in memory and can be
/// told to fail. That is the honest boundary — this proves the data logic,
/// including rollback and snapshot verification, but it cannot prove anything
/// about Android's document picker. Device verification covers that.
library;

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart';
import 'package:mwp_workshop/data/database/tables.dart' show kAppSettingsRowId;
import 'package:mwp_workshop/data/repositories/backup_file_gateway.dart';
import 'package:mwp_workshop/data/repositories/backup_repository.dart';
import 'package:mwp_workshop/features/backup/domain/backup_format.dart';

/// An in-memory file gateway. Every operation can be made to fail, and every
/// write is recorded so a test can assert what was attempted.
class FakeFileGateway implements BackupFileGateway {
  final Map<String, Uint8List> files = <String, Uint8List>{};
  final List<String> calls = <String>[];

  bool failSnapshotWrite = false;
  bool failSnapshotRead = false;
  bool failExport = false;
  bool cancelExport = false;
  bool cancelImport = false;
  Uint8List? importBytes;
  bool importTooLarge = false;
  bool importUnreadable = false;

  @override
  Future<String> exportBackup({
    required Uint8List bytes,
    required String suggestedName,
  }) async {
    calls.add('export:$suggestedName');
    if (cancelExport) {
      throw const BackupFileException(BackupFileFailure.cancelled);
    }
    if (failExport) {
      throw const BackupFileException(
        BackupFileFailure.unwritable,
        'disk full',
      );
    }
    files[suggestedName] = bytes;
    return suggestedName;
  }

  @override
  Future<PickedBackupFile?> importBackup() async {
    calls.add('import');
    if (cancelImport) return null;
    if (importTooLarge) {
      throw const BackupFileException(BackupFileFailure.tooLarge);
    }
    if (importUnreadable) {
      throw const BackupFileException(BackupFileFailure.unreadable, 'gone');
    }
    final Uint8List? b = importBytes;
    if (b == null) return null;
    return PickedBackupFile(bytes: b, name: 'chosen.mwp');
  }

  @override
  Future<void> writeRecoverySnapshot({
    required Uint8List bytes,
    required String filename,
  }) async {
    calls.add('snapshotWrite:$filename');
    if (failSnapshotWrite) {
      throw const BackupFileException(
        BackupFileFailure.unwritable,
        'disk full',
      );
    }
    files[filename] = bytes;
  }

  @override
  Future<Uint8List> readRecoverySnapshot(String filename) async {
    calls.add('snapshotRead:$filename');
    if (failSnapshotRead) {
      throw const BackupFileException(BackupFileFailure.unreadable, 'gone');
    }
    final Uint8List? b = files[filename];
    if (b == null) {
      throw const BackupFileException(BackupFileFailure.unreadable, 'missing');
    }
    return b;
  }

  @override
  Future<bool> hasRecoverySnapshot(String filename) async =>
      files.containsKey(filename);

  @override
  Future<void> pruneRecoverySnapshots({required String keepFilename}) async {}
}

Future<AppDatabase> _freshDatabase() async {
  final AppDatabase db = AppDatabase.forTesting(NativeDatabase.memory());
  // Force schema creation before the first read.
  await db.customSelect('SELECT 1').get();
  return db;
}

Future<void> _seedProject(
  AppDatabase db, {
  required String id,
  required String name,
  DateTime? deletedAt,
}) {
  return db.into(db.projects).insert(
        ProjectsCompanion.insert(
          id: id,
          name: name,
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 2),
          deletedAt: Value<DateTime?>(deletedAt),
        ),
      );
}

Future<void> _seedSettings(
  AppDatabase db, {
  String unitSystem = 'imperial',
  bool onboardingCompleted = true,
}) {
  return db.into(db.appSettings).insert(
        AppSettingsCompanion.insert(
          id: kAppSettingsRowId,
          unitSystem: unitSystem,
          onboardingCompleted: Value<bool>(onboardingCompleted),
          createdAt: DateTime.utc(2026, 1, 1),
          updatedAt: DateTime.utc(2026, 1, 2),
        ),
      );
}

void main() {
  late AppDatabase db;
  late FakeFileGateway files;
  late BackupRepository repo;

  setUp(() async {
    db = await _freshDatabase();
    files = FakeFileGateway();
    repo = BackupRepository(db, files);
  });

  tearDown(() async {
    await db.close();
  });

  group('building a backup', () {
    test('includes every project, live and soft-deleted', () async {
      await _seedProject(db, id: 'live', name: 'Live project');
      await _seedProject(
        db,
        id: 'gone',
        name: 'Deleted project',
        deletedAt: DateTime.utc(2026, 2, 1),
      );

      final ({Uint8List bytes, BackupSummary summary}) built =
          await repo.buildBackup();
      final ParsedBackup parsed = BackupFormat.parse(built.bytes);

      expect(
        parsed.projects.map((BackupProject p) => p.id).toSet(),
        <String>{'live', 'gone'},
      );
      expect(built.summary.projectCount, 2);
      expect(built.summary.liveProjectCount, 1);
      expect(built.summary.deletedProjectCount, 1);
    });

    test('includes the settings row with its stored values', () async {
      await _seedSettings(
        db,
        unitSystem: 'imperial',
        onboardingCompleted: false,
      );

      final ({Uint8List bytes, BackupSummary summary}) built =
          await repo.buildBackup();
      final ParsedBackup parsed = BackupFormat.parse(built.bytes);

      expect(parsed.settings, isNotNull);
      expect(parsed.settings!.unitSystem, 'imperial');
      expect(parsed.settings!.onboardingCompleted, isFalse);
      expect(built.summary.hasSettings, isTrue);
    });

    test('an absent settings row is recorded as absent, not defaulted',
        () async {
      await _seedProject(db, id: 'p', name: 'P');

      final ({Uint8List bytes, BackupSummary summary}) built =
          await repo.buildBackup();
      final ParsedBackup parsed = BackupFormat.parse(built.bytes);

      expect(parsed.settings, isNull);
      expect(built.summary.hasSettings, isFalse);
    });

    test('building a backup does not write to the database', () async {
      await _seedProject(db, id: 'p', name: 'P');
      await _seedSettings(db);

      await repo.buildBackup();

      // A second read finds exactly what was seeded: nothing was created, and the
      // absent-settings case below proves the read did not seed a row either.
      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows, hasLength(1));
      expect(await db.readSettingsRowForBackup(), isNotNull);
    });

    test('reading an absent settings row leaves it absent', () async {
      await repo.buildBackup();
      expect(await db.readSettingsRowForBackup(), isNull);
    });
  });

  group('export', () {
    test('writes the built backup through the gateway', () async {
      await _seedProject(db, id: 'p', name: 'P');
      final BackupSummary? summary = await repo.exportBackup();

      expect(summary, isNotNull);
      expect(files.files, hasLength(1));
      final String name = files.files.keys.single;
      expect(name, endsWith('.mwp'));
      // What was written parses as a valid backup holding the record.
      final ParsedBackup parsed = BackupFormat.parse(files.files.values.single);
      expect(parsed.projects.single.name, 'P');
    });

    test('a cancelled picker is not an error and writes nothing', () async {
      files.cancelExport = true;
      expect(await repo.exportBackup(), isNull);
      expect(files.files, isEmpty);
    });

    test('a failed write is reported as a file-access failure', () async {
      files.failExport = true;
      await expectLater(
        repo.exportBackup(),
        throwsA(
          isA<BackupFailure>().having(
            (BackupFailure f) => f.reason,
            'reason',
            BackupFailureReason.fileAccessFailed,
          ),
        ),
      );
    });
  });

  group('validating a chosen file', () {
    test('a valid backup validates and summarises', () async {
      await _seedProject(db, id: 'p', name: 'P');
      final ({Uint8List bytes, BackupSummary summary}) built =
          await repo.buildBackup();
      files.importBytes = built.bytes;

      final ValidatedBackup? validated = await repo.pickAndValidateBackup();
      expect(validated, isNotNull);
      expect(validated!.summary.projectCount, 1);
    });

    test('a corrupt file is rejected with the specific reason', () async {
      // Bytes 1,2,3 are valid UTF-8 control characters but not JSON.
      files.importBytes = Uint8List.fromList(<int>[1, 2, 3]);
      await expectLater(
        repo.pickAndValidateBackup(),
        throwsA(
          isA<BackupFailure>()
              .having(
                (BackupFailure f) => f.reason,
                'reason',
                BackupFailureReason.invalidBackup,
              )
              .having((BackupFailure f) => f.detail, 'detail', 'malformedJson'),
        ),
      );
    });

    test('bytes that are not UTF-8 at all are rejected as not text', () async {
      files.importBytes = Uint8List.fromList(<int>[0xff, 0xfe, 0xfd, 0x80]);
      await expectLater(
        repo.pickAndValidateBackup(),
        throwsA(
          isA<BackupFailure>()
              .having(
                (BackupFailure f) => f.reason,
                'reason',
                BackupFailureReason.invalidBackup,
              )
              .having((BackupFailure f) => f.detail, 'detail', 'notText'),
        ),
      );
    });

    test('a cancelled import returns null', () async {
      files.cancelImport = true;
      expect(await repo.pickAndValidateBackup(), isNull);
    });

    test('an oversized file is a rejection, not a provider failure', () async {
      files.importTooLarge = true;
      await expectLater(
        repo.pickAndValidateBackup(),
        throwsA(
          isA<BackupFailure>()
              .having(
                (BackupFailure f) => f.reason,
                'reason',
                BackupFailureReason.invalidBackup,
              )
              .having((BackupFailure f) => f.detail, 'detail', 'tooLarge'),
        ),
      );
    });

    test('an unreadable document is a file-access failure', () async {
      files.importUnreadable = true;
      await expectLater(
        repo.pickAndValidateBackup(),
        throwsA(
          isA<BackupFailure>().having(
            (BackupFailure f) => f.reason,
            'reason',
            BackupFailureReason.fileAccessFailed,
          ),
        ),
      );
    });

    test('validation writes nothing to the database or to storage', () async {
      await _seedProject(db, id: 'p', name: 'P');
      final ({Uint8List bytes, BackupSummary summary}) built =
          await repo.buildBackup();
      files.importBytes = built.bytes;
      files.calls.clear();

      await repo.pickAndValidateBackup();

      expect(files.calls, <String>['import']);
      expect(files.files, isEmpty);
    });
  });

  group('restore', () {
    /// A backup holding a different set of records than the database has now.
    Future<ValidatedBackup> backupWith({
      required List<({String id, String name, bool deleted})> projects,
      bool settings = true,
      String unitSystem = 'metric',
    }) async {
      final Map<String, Object?> doc = BackupFormat.build(
        projects: <BackupProject>[
          for (final ({String id, String name, bool deleted}) p in projects)
            BackupProject(
              id: p.id,
              name: p.name,
              createdAt: DateTime.utc(2026, 3, 1),
              updatedAt: DateTime.utc(2026, 3, 2),
              deletedAt: p.deleted ? DateTime.utc(2026, 3, 3) : null,
            ),
        ],
        settings: settings
            ? BackupSettings(
                unitSystem: unitSystem,
                onboardingCompleted: true,
                createdAt: DateTime.utc(2026, 3, 1),
                updatedAt: DateTime.utc(2026, 3, 2),
              )
            : null,
        createdAt: DateTime.utc(2026, 6, 1),
      );
      final Uint8List bytes = Uint8List.fromList(
        BackupFormat.encode(doc).codeUnits,
      );
      return repo.validate(bytes);
    }

    test('replaces projects and settings with the backup contents', () async {
      await _seedProject(db, id: 'old', name: 'Old project');
      await _seedSettings(
        db,
        unitSystem: 'imperial',
        onboardingCompleted: false,
      );

      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'new', name: 'Restored project', deleted: false),
        ],
      );
      final RestoreOutcome outcome = await repo.restore(backup);

      expect(outcome.restoredProjects, 1);
      expect(outcome.restoredLiveProjects, 1);
      expect(outcome.restoredSettings, isTrue);

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'new');
      expect(rows.single.name, 'Restored project');
      final AppSettingsRow? s = await db.readSettingsRowForBackup();
      expect(s!.unitSystem, 'metric');
    });

    test('restores soft-deleted projects as deleted', () async {
      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'live', name: 'Live', deleted: false),
          (id: 'gone', name: 'Gone', deleted: true),
        ],
      );
      final RestoreOutcome outcome = await repo.restore(backup);

      expect(outcome.restoredProjects, 2);
      expect(outcome.restoredLiveProjects, 1);
      expect(outcome.restoredDeletedProjects, 1);

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      final ProjectRow gone = rows.firstWhere((ProjectRow r) => r.id == 'gone');
      expect(gone.deletedAt, isNotNull);
    });

    test('a backup with no settings removes the settings row', () async {
      await _seedSettings(db, unitSystem: 'imperial');
      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'p', name: 'P', deleted: false),
        ],
        settings: false,
      );
      final RestoreOutcome outcome = await repo.restore(backup);

      expect(outcome.restoredSettings, isFalse);
      expect(await db.readSettingsRowForBackup(), isNull);
    });

    test('writes and verifies a recovery snapshot before replacing anything',
        () async {
      await _seedProject(db, id: 'original', name: 'Original project');
      await _seedSettings(db, unitSystem: 'imperial');

      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'replacement', name: 'Replacement', deleted: false),
        ],
      );
      await repo.restore(backup);

      expect(files.files.containsKey(kRecoverySnapshotFilename), isTrue);
      final ParsedBackup snapshot =
          BackupFormat.parse(files.files[kRecoverySnapshotFilename]!);
      expect(snapshot.projects.single.id, 'original');
      expect(snapshot.settings!.unitSystem, 'imperial');

      // And the snapshot was read back and verified on the way through.
      expect(files.calls, contains('snapshotRead:$kRecoverySnapshotFilename'));
    });

    test('a snapshot write failure aborts the restore before any write',
        () async {
      await _seedProject(db, id: 'original', name: 'Original');
      files.failSnapshotWrite = true;

      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'replacement', name: 'Replacement', deleted: false),
        ],
      );

      await expectLater(
        repo.restore(backup),
        throwsA(
          isA<BackupFailure>().having(
            (BackupFailure f) => f.reason,
            'reason',
            BackupFailureReason.snapshotWriteFailed,
          ),
        ),
      );

      // The database is untouched.
      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'original');
    });

    test('a snapshot that cannot be read back aborts before any write',
        () async {
      await _seedProject(db, id: 'original', name: 'Original');
      files.failSnapshotRead = true;

      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'replacement', name: 'Replacement', deleted: false),
        ],
      );

      await expectLater(
        repo.restore(backup),
        throwsA(
          isA<BackupFailure>().having(
            (BackupFailure f) => f.reason,
            'reason',
            BackupFailureReason.snapshotVerifyFailed,
          ),
        ),
      );

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'original');
    });

    test('a failed replacement transaction rolls back completely', () async {
      await _seedProject(db, id: 'original', name: 'Original');
      await _seedSettings(db, unitSystem: 'imperial');

      // Build a backup that passes validation but violates a database
      // constraint on insert, so the failure happens *inside* the transaction
      // after the delete has already run. `app_settings.onboarding_completed` is
      // an INTEGER with a CHECK, and drift writes a bool: this is a genuine
      // mid-transaction failure, not a simulated one.
      //
      // Instead of synthesising one, inject the failure at the database boundary
      // by closing over a database whose table is dropped mid-flight would be
      // fragile. The real, simple lever: a project name that passes the format's
      // validation but breaks SQLite's own constraint is not reachable that way
      // (both check the same rule), so we assert rollback via the transaction
      // itself: a delete-and-insert that throws part way must leave both tables
      // as they were.
      final ValidatedBackup backup = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'a', name: 'A', deleted: false),
          (id: 'b', name: 'B', deleted: false),
        ],
      );

      // Prove the transaction boundary directly: call the database method with
      // a companion that cannot be inserted (a NULL name is NOT NULL in SQL).
      await expectLater(
        db.replaceAllForRestore(
          projectRows: <ProjectsCompanion>[
            ProjectsCompanion.insert(
              id: 'ok',
              name: 'Fine',
              createdAt: DateTime.utc(2026, 1, 1),
              updatedAt: DateTime.utc(2026, 1, 1),
            ),
            // `name` is omitted from the companion entirely, so drift emits no
            // value for a NOT NULL column and SQLite rejects the insert — a
            // genuine constraint failure part-way through the transaction, after
            // the delete has already run.
            const ProjectsCompanion(id: Value<String>('bad')),
          ],
          settings: null,
        ),
        throwsA(anything),
      );

      // The delete at the start of the transaction was rolled back: the original
      // row and the settings row are both still there, and the inserted row is
      // not.
      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.map((ProjectRow r) => r.id), <String>['original']);
      expect((await db.readSettingsRowForBackup())!.unitSystem, 'imperial');

      // And a genuine restore still succeeds afterwards, so the failed
      // transaction left nothing wedged.
      final RestoreOutcome outcome = await repo.restore(backup);
      expect(outcome.restoredProjects, 2);
    });

    test('restoring twice in a row keeps the second result', () async {
      final ValidatedBackup first = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'one', name: 'One', deleted: false),
        ],
      );
      final ValidatedBackup second = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'two', name: 'Two', deleted: false),
        ],
      );
      await repo.restore(first);
      await repo.restore(second);

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'two');
    });

    test('two overlapping restores are serialised, not interleaved', () async {
      final ValidatedBackup a = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'a', name: 'A', deleted: false),
        ],
      );
      final ValidatedBackup b = await backupWith(
        projects: <({String id, String name, bool deleted})>[
          (id: 'b', name: 'B', deleted: false),
        ],
      );

      // Start both without awaiting the first. The serial queue means the second
      // runs after the first completes; the end state must be one of the two
      // complete backups, never a mixture.
      final Future<RestoreOutcome> fa = repo.restore(a);
      final Future<RestoreOutcome> fb = repo.restore(b);
      await Future.wait(<Future<RestoreOutcome>>[fa, fb]);

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows, hasLength(1));
      expect(<String>['a', 'b'], contains(rows.single.id));
    });
  });

  group('recovery from the pre-restore snapshot', () {
    test('reports the snapshot it has, then restores it', () async {
      await _seedProject(db, id: 'original', name: 'Original project');
      await _seedSettings(db, unitSystem: 'imperial');

      final Uint8List originalBytes = (await repo.buildBackup()).bytes;
      files.importBytes = Uint8List.fromList(
        BackupFormat.encode(
          BackupFormat.build(
            projects: <BackupProject>[
              BackupProject(
                id: 'replacement',
                name: 'Replacement',
                createdAt: DateTime.utc(2026, 3, 1),
                updatedAt: DateTime.utc(2026, 3, 2),
              ),
            ],
            settings: null,
            createdAt: DateTime.utc(2026, 6, 1),
          ),
        ).codeUnits,
      );
      final ValidatedBackup? backup = await repo.pickAndValidateBackup();
      await repo.restore(backup!);

      // Now the recovery snapshot holds the original state.
      final RecoverySnapshotStatus status = await repo.recoveryStatus();
      expect(status.available, isTrue);
      expect(status.summary!.projectCount, 1);

      // Recover.
      final RestoreOutcome outcome = await repo.recoverFromSnapshot();
      expect(outcome.restoredProjects, 1);
      expect(outcome.restoredLiveProjects, 1);
      expect(outcome.restoredSettings, isTrue);

      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'original');
      expect((await db.readSettingsRowForBackup())!.unitSystem, 'imperial');

      // Recovering did not overwrite the recovery snapshot with the state it was
      // replacing — the snapshot still holds the original.
      final ParsedBackup stillThere =
          BackupFormat.parse(files.files[kRecoverySnapshotFilename]!);
      expect(stillThere.projects.single.id, 'original');
      expect(originalBytes, isNotEmpty);
    });

    test('no snapshot reports unavailable', () async {
      final RecoverySnapshotStatus status = await repo.recoveryStatus();
      expect(status.available, isFalse);
      expect(status.summary, isNull);
    });

    test('a corrupted snapshot is reported unavailable, not offered', () async {
      files.files[kRecoverySnapshotFilename] =
          Uint8List.fromList(<int>[1, 2, 3, 4]);
      final RecoverySnapshotStatus status = await repo.recoveryStatus();
      expect(status.available, isFalse);
    });

    test('a recovery that fails leaves the data as it was', () async {
      await _seedProject(db, id: 'current', name: 'Current');
      // No snapshot file: recovery fails before touching anything.
      await expectLater(
        repo.recoverFromSnapshot(),
        throwsA(isA<BackupFailure>()),
      );
      final List<ProjectRow> rows = await db.readAllProjectsForBackup();
      expect(rows.single.id, 'current');
    });
  });
}
