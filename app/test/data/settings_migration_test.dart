/// Migration from schema 1 to schema 2, against a real SQLite database.
///
/// **This is the most important test in Batch 4.** The authorisation was explicit
/// that existing project records must survive the migration unchanged, and that
/// both fresh installs and existing installs must initialise correctly. A mocked
/// or in-memory-Dart fake cannot demonstrate any of that: the risk lives in the
/// SQL that actually runs on an upgrade, so these tests build a genuine version 1
/// database, write real rows into it, close it, reopen it through the version 2
/// schema and inspect what came back.
///
/// The version 1 database is created with **raw SQL** rather than by checking out
/// the old Dart table class. That is deliberate: it reproduces what is physically
/// on a user's device today — a `projects` table in the 1.x shape — rather than
/// what the old source happened to look like. If someone later changed the v1
/// class, these tests would not notice; if someone changed the migration, they
/// would.
library;

import 'dart:io';

// `isNotNull` exists in both drift's query builder and the matcher library;
// the matcher is the one these assertions mean.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mwp_workshop/data/database/app_database.dart';

/// Opens a database file that has already been written as schema version 1.
///
/// `NativeDatabase` rather than `NativeDatabase.memory()`: the upgrade path only
/// runs when a file exists on disk with an older `user_version`, and an in-memory
/// database starts empty and would take the `onCreate` path instead — testing the
/// wrong branch entirely.
AppDatabase _openAt(String path) => AppDatabase.forTesting(NativeDatabase(File(path)));

/// Builds a genuine schema-1 database containing [projectCount] live projects and
/// one soft-deleted project, then closes it.
Future<List<_Seeded>> _seedVersionOneDatabase(String path) async {
  final File file = File(path);
  if (file.existsSync()) file.deleteSync();

  final AppDatabase v1 = _openAt(path);
  // A real schema-1 database, exactly as Batch 1-3 shipped it: one table, five
  // columns, `user_version` = 1, and nothing else.
  await v1.customStatement('''
    CREATE TABLE projects (
      id TEXT NOT NULL,
      name TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL,
      deleted_at INTEGER NULL,
      PRIMARY KEY (id)
    )
  ''');
  await v1.customStatement('PRAGMA user_version = 1');

  final DateTime base = DateTime(2026, 11, 30, 9, 15);
  final List<_Seeded> seeded = <_Seeded>[];
  for (int i = 0; i < 3; i++) {
    final _Seeded s = _Seeded(
      id: 'project-$i',
      name: 'Reducer assembly $i',
      createdAt: base.add(Duration(days: i)),
      updatedAt: base.add(Duration(days: i, hours: 2)),
    );
    seeded.add(s);
    await v1.customStatement(
      'INSERT INTO projects (id, name, created_at, updated_at, deleted_at) '
      'VALUES (?, ?, ?, ?, NULL)',
      <Object?>[s.id, s.name, s.createdAt, s.updatedAt],
    );
  }

  // One soft-deleted row, because the migration must preserve those too — they
  // are the user's records, and a "cleanup" during migration would be data loss.
  final _Seeded deleted = _Seeded(
    id: 'project-deleted',
    name: 'Old hopper job',
    createdAt: base.subtract(const Duration(days: 40)),
    updatedAt: base.subtract(const Duration(days: 39)),
  );
  await v1.customStatement(
    'INSERT INTO projects (id, name, created_at, updated_at, deleted_at) '
    'VALUES (?, ?, ?, ?, ?)',
    <Object?>[
      deleted.id,
      deleted.name,
      deleted.createdAt,
      deleted.updatedAt,
      base.subtract(const Duration(days: 2)),
    ],
  );

  // Prove the fixture really is version 1 before the upgrade is exercised.
  final List<QueryRow> version =
      await v1.customSelect('PRAGMA user_version').get();
  expect(
    version.single.read<int>('user_version'),
    1,
    reason: 'fixture must be a real schema-1 database',
  );

  await v1.close();
  return seeded;
}

class _Seeded {
  const _Seeded({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
}

void main() {
  late Directory temp;
  late String path;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('mwp_migration_');
    path = '${temp.path}/mwp_workshop.sqlite';
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  group('schema 1 -> schema 2', () {
    test('upgrades the version and adds app_settings', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      // Touching the schema forces the migration to run.
      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 2);

      final List<QueryRow> tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final Set<String> names =
          tables.map((QueryRow r) => r.read<String>('name')).toSet();
      expect(names, contains('app_settings'));
      expect(names, contains('projects'));
    });

    test('preserves every existing project record unchanged', () async {
      final List<_Seeded> seeded = await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> rows =
          await db.customSelect('SELECT * FROM projects ORDER BY id').get();
      expect(rows.length, seeded.length,
          reason: 'a migration must not add or remove project rows',
      );

      for (final _Seeded expected in seeded) {
        final QueryRow row =
            rows.firstWhere((QueryRow r) => r.read<String>('id') == expected.id);
        expect(row.read<String>('name'), expected.name);
        // Drift stores DateTime as epoch milliseconds; the value compared here is
        // rounded to the millisecond, which is the storage precision.
        expect(
          row.read<DateTime>('created_at').millisecondsSinceEpoch,
          expected.createdAt.millisecondsSinceEpoch,
          reason: 'createdAt must survive byte for byte',
        );
        expect(
          row.read<DateTime>('updated_at').millisecondsSinceEpoch,
          expected.updatedAt.millisecondsSinceEpoch,
          reason: 'updatedAt must survive byte for byte',
        );
        expect(row.read<DateTime?>('deleted_at'), isNull);
      }
    });

    test('preserves soft-deleted records', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> rows = await db
          .customSelect(
            "SELECT * FROM projects WHERE id = 'project-deleted'",
          )
          .get();
      expect(rows, hasLength(1));
      expect(rows.single.read<String>('name'), 'Old hopper job');
      expect(rows.single.read<DateTime?>('deleted_at'), isNotNull,
          reason: 'a soft-deleted record is still the user\'s record',
      );
    });

    test('does not seed a settings row during the migration', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> rows =
          await db.customSelect('SELECT * FROM app_settings').get();
      expect(
        rows,
        isEmpty,
        reason: 'a migration that wrote a default row could overwrite a '
            'preference on a later upgrade; the first row must be the '
            "user's own choice",
      );
    });

    test('the migrated database answers real queries', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      // Not just "the table exists": the app's own query must run against the
      // migrated schema and return the rows.
      final List<ProjectRow> recent = await db.watchRecentProjects().first;
      expect(recent, hasLength(3));
      expect(
        recent.every((ProjectRow p) => p.deletedAt == null),
        isTrue,
        reason: 'Recent Projects excludes soft-deleted rows',
      );
    });

    test('an unset settings read reports the documented defaults', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      // Force the migration, then read through the typed query.
      await db.customSelect('PRAGMA user_version').get();
      final AppSettingsRow? row = await db.watchSettingsRow().first;
      expect(
        row,
        isNull,
        reason: 'no row means "nothing chosen yet", which the repository '
            'maps to the documented defaults',
      );
    });

    test('migrating twice is safe (idempotent upgrade)', () async {
      await _seedVersionOneDatabase(path);

      final AppDatabase first = _openAt(path);
      await first.customSelect('PRAGMA user_version').get();
      await first.close();

      // Reopening must not attempt the 1 -> 2 step again, and must not fail.
      final AppDatabase second = _openAt(path);
      addTearDown(second.close);
      final List<QueryRow> version =
          await second.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 2);

      final List<ProjectRow> rows = await second.watchRecentProjects().first;
      expect(rows, hasLength(3));
    });
  });

  group('fresh installation', () {
    test('creates schema 2 with both tables and no settings row', () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 2);

      final List<QueryRow> tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final Set<String> names =
          tables.map((QueryRow r) => r.read<String>('name')).toSet();
      expect(names, containsAll(<String>['projects', 'app_settings']));

      expect(await db.watchSettingsRow().first, isNull);
      expect(await db.watchRecentProjects().first, isEmpty);
    });

    test('the settings table has the documented constraints', () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);
      await db.customSelect('PRAGMA user_version').get();

      // A free-text unit system would let an unrecognised value reach the UI, and
      // a missing check would let a non-boolean "completed" through.
      await expectLater(
        db.customStatement(
          'INSERT INTO app_settings '
          '(id, unit_system, onboarding_completed, created_at, updated_at) '
          // Double quotes because the fragment itself contains single quotes.
          // ignore: prefer_single_quotes
          "VALUES ('app', 'furlongs', 1, 0, 0)",
        ),
        throwsA(anything),
        reason: 'unit_system is length-constrained to real values',
      );

      // The primary key makes a second row impossible, which is what "single row"
      // means in practice.
      await db.customStatement(
        'INSERT INTO app_settings '
        '(id, unit_system, onboarding_completed, created_at, updated_at) '
        "VALUES ('app', 'metric', 0, 0, 0)",
      );
      await expectLater(
        db.customStatement(
          'INSERT INTO app_settings '
          '(id, unit_system, onboarding_completed, created_at, updated_at) '
          "VALUES ('app', 'imperial', 0, 0, 0)",
        ),
        throwsA(anything),
        reason: 'the primary key must reject a duplicate settings row',
      );
    });
  });
}
