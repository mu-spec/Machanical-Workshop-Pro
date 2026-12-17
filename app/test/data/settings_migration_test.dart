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
import 'package:sqlite3/sqlite3.dart';
import 'package:mwp_workshop/data/database/app_database.dart';

/// Opens a database file that has already been written as schema version 1.
///
/// `NativeDatabase` rather than `NativeDatabase.memory()`: the upgrade path only
/// runs when a file exists on disk with an older `user_version`, and an in-memory
/// database starts empty and would take the `onCreate` path instead — testing the
/// wrong branch entirely.
AppDatabase _openAt(String path) =>
    AppDatabase.forTesting(NativeDatabase(File(path)));

/// Writes a genuine schema-1 database **without involving the app's database
/// class at all**.
///
/// This distinction cost a CI run to learn. Opening `AppDatabase` on an empty
/// file runs `onCreate`, which builds the version 2 schema — including
/// `app_settings` — and stamps `user_version = 2`. A raw `CREATE TABLE projects`
/// after that then collides with the table `onCreate` just made. The fixture must
/// therefore be written by bare `sqlite3`, so the file on disk is exactly what a
/// 1.x install left behind and the upgrade path is what reopens it.
void _writeVersionOneFixture(
  String path,
  List<_Seeded> seeded,
  _Seeded deleted,
  DateTime deletedAt,
) {
  final File file = File(path);
  if (file.existsSync()) file.deleteSync();

  final Database raw = sqlite3.open(path);
  try {
    raw.execute('''
      CREATE TABLE projects (
        id TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        deleted_at INTEGER NULL,
        PRIMARY KEY (id)
      )
    ''');
    raw.execute('PRAGMA user_version = 1');
    for (final _Seeded s in seeded) {
      raw.execute(
        'INSERT INTO projects (id, name, created_at, updated_at, deleted_at) '
        'VALUES (?, ?, ?, ?, NULL)',
        <Object?>[
          s.id,
          s.name,
          // Raw sqlite3 binds only primitives; drift's DateTime conversion does
          // not apply here. Drift writes an integer date column as epoch
          // *seconds* and reads it back as `fromMillisecondsSinceEpoch(s * 1000)`
          // (SqlTypes.mapToSqlVariable / _readDateTime), so the fixture uses the
          // same encoding a real 1.x row carries.
          _stored(s.createdAt),
          _stored(s.updatedAt),
        ],
      );
    }
    raw.execute(
      'INSERT INTO projects (id, name, created_at, updated_at, deleted_at) '
      'VALUES (?, ?, ?, ?, ?)',
      <Object?>[
        deleted.id,
        deleted.name,
        _stored(deleted.createdAt),
        _stored(deleted.updatedAt),
        _stored(deletedAt),
      ],
    );
  } finally {
    raw.dispose();
  }
}

/// Builds a genuine schema-1 database containing three live projects and one
/// soft-deleted project, then closes it and returns the rows it wrote.
Future<List<_Seeded>> _seedVersionOneDatabase(String path) async {
  final DateTime base = DateTime(2026, 11, 30, 9, 15);
  final List<_Seeded> seeded = <_Seeded>[];
  for (int i = 0; i < 3; i++) {
    seeded.add(
      _Seeded(
        id: 'project-$i',
        name: 'Reducer assembly $i',
        createdAt: base.add(Duration(days: i)),
        updatedAt: base.add(Duration(days: i, hours: 2)),
      ),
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

  _writeVersionOneFixture(
    path,
    seeded,
    deleted,
    base.subtract(const Duration(days: 2)),
  );

  // Prove the fixture really is version 1 before the upgrade is exercised.
  final Database raw = sqlite3.open(path);
  try {
    final int version =
        raw.select('PRAGMA user_version').first.columnAt(0)! as int;
    expect(
      version,
      1,
      reason: 'fixture must be a real schema-1 database',
    );
  } finally {
    raw.dispose();
  }

  return seeded;
}

/// What drift actually puts in an integer date column for [value]: epoch
/// seconds. Named rather than inlined so the encoding is stated once.
int _stored(DateTime value) => value.millisecondsSinceEpoch ~/ 1000;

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
      expect(version.single.read<int>('user_version'), 10);

      final List<QueryRow> tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
          .get();
      final Set<String> names =
          tables.map((QueryRow r) => r.read<String>('name')).toSet();
      expect(names, contains('app_settings'));
      expect(names, contains('projects'));
    });

    test('historical schema 1 upgrades to schema 10 with defaults and uniqueness',
        () async {
      // Schema-1 columns are independently specified above from the
      // historical table definition at commit 1735c46; do not downgrade a
      // current database to construct this fixture.
      await _seedVersionOneDatabase(path);
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);
      final List<QueryRow> rows = await db.customSelect(
          'SELECT id, status, priority, notes, job_number FROM projects '
          'ORDER BY id').get();
      expect(rows, hasLength(4));
      for (final QueryRow row in rows) {
        expect(row.read<String>('status'), 'draft');
        expect(row.read<String>('priority'), 'normal');
        expect(row.read<String>('notes'), '');
        expect(row.read<String?>('job_number'), isNull);
      }
      await db.customStatement(
          "UPDATE projects SET job_number = 'JOB-1' WHERE id = 'project-0'");
      await expectLater(
        db.customStatement(
            "UPDATE projects SET job_number = 'JOB-1' WHERE id = 'project-1'"),
        throwsA(predicate<Object>((Object error) => error.toString().contains(
            'UNIQUE constraint failed: projects.job_number'))),
      );
      final List<QueryRow> unchanged = await db.customSelect(
          "SELECT job_number FROM projects WHERE id = 'project-1'").get();
      expect(unchanged.single.read<String?>('job_number'), isNull);
    });

    test('preserves every existing project record unchanged', () async {
      final List<_Seeded> seeded = await _seedVersionOneDatabase(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> rows =
          await db.customSelect('SELECT * FROM projects ORDER BY id').get();
      // The fixture is [seeded] live rows plus the one soft-deleted row, which
      // is preserved too and asserted separately below — so the table must hold
      // exactly one more row than [seeded].
      expect(rows.length, seeded.length + 1,
          reason: 'a migration must not add or remove project rows',
      );

      for (final _Seeded expected in seeded) {
        final QueryRow row =
            rows.firstWhere((QueryRow r) => r.read<String>('id') == expected.id);
        expect(row.read<String>('name'), expected.name);
        // The column keeps whole seconds — that is drift's storage precision for
        // an integer date column, so comparing at that precision is exact, not a
        // widened tolerance. Comparing milliseconds would demand precision the
        // schema never had.
        expect(
          row.read<DateTime>('created_at').millisecondsSinceEpoch,
          _stored(expected.createdAt) * 1000,
          reason: 'createdAt must survive byte for byte',
        );
        expect(
          row.read<DateTime>('updated_at').millisecondsSinceEpoch,
          _stored(expected.updatedAt) * 1000,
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
      expect(version.single.read<int>('user_version'), 10);

      final List<ProjectRow> rows = await second.watchRecentProjects().first;
      expect(rows, hasLength(3));
    });
  });

  group('fresh installation', () {
    test('creates the current schema with both tables and no settings row', () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 10);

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

      Future<Object?> insertAs(String id, String unitSystem, int completed) async {
        await db.customStatement(
          'INSERT INTO app_settings '
          '(id, unit_system, onboarding_completed, created_at, updated_at) '
          'VALUES (?, ?, ?, 0, 0)',
          <Object?>[id, unitSystem, completed],
        );
        return null;
      }

      Future<Object?> insert(String unitSystem, int completed) =>
          insertAs('app', unitSystem, completed);

      // A free-text unit system would let an unrecognised value reach the UI, and
      // a missing check would let a non-boolean "completed" through. Both are
      // enforced by the schema rather than by the Dart layer, because a constraint
      // the database does not hold is not a constraint.
      await expectLater(
        // Nine characters: outside the 6-8 range, so it cannot be a real
        // storage value however plausible it looks as a unit name.
        insert('kilogrammes', 1),
        throwsA(isA<Exception>()),
        reason: 'unit_system is length-constrained to real values',
      );
      await expectLater(
        insert('metric', 7),
        throwsA(isA<Exception>()),
        reason: 'onboarding_completed is CHECKed to 0 or 1',
      );

      // A duplicate id is rejected by the primary key...
      await insert('metric', 0);
      await expectLater(
        insert('imperial', 0),
        throwsA(isA<Exception>()),
        reason: 'the primary key must reject a duplicate settings row',
      );

      // ...but a primary key alone does NOT make this a single-row table. It only
      // makes the value 'app' unique, so a row with any other id would be
      // accepted and the table would silently hold two settings records. Batch 4
      // claimed otherwise in a comment; these two assertions are what make the
      // claim true, via CHECK (id = 'app') in the emitted DDL.
      for (final String other in <String>['another', 'APP', ' app', 'app2']) {
        await expectLater(
          insertAs(other, 'metric', 0),
          throwsA(isA<Exception>()),
          reason: "id '$other' must be rejected: only 'app' is a legal row id",
        );
      }

      final List<QueryRow> rows =
          await db.customSelect('SELECT id FROM app_settings').get();
      expect(
        rows.map((QueryRow r) => r.read<String>('id')).toList(),
        <String>['app'],
        reason: 'exactly one settings row can exist',
      );
    });
  });
}
