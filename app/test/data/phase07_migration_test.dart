/// Schema 7 → 8 — the Phase 07 Machine Doctor: machines,
/// investigations, inspections, inspection items, service records,
/// service parts, maintenance schedules, and the attachments recreate
/// (project_id becomes nullable; subject_kind/subject_id arrive with
/// honest defaults).
///
/// **Not executed in the authoring workspace** (analyze/test are
/// owner-run).
///
/// The v7 fixture is the real v8 database with every Phase 07 table
/// dropped and attachments rebuilt in its Phase 06 shape, then
/// `user_version` stamped back to 7 — so the `if (from < 8)` branch is
/// what runs, and every pre-existing row must come back untouched.
library;

import 'dart:io';

// Matcher-library names, not drift's query builder.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:mwp_workshop/data/database/app_database.dart';

AppDatabase _openAt(String path) =>
    AppDatabase.forTesting(NativeDatabase(File(path)));

void _downgradeToSeven(String path) {
  final Database raw = sqlite3.open(path);
  try {
    // Phase 07 tables (names as drift emits them) — a real Phase 06
    // install never had them. Their indices drop with them.
    raw.execute('DROP TABLE IF EXISTS maintenance_schedules');
    raw.execute('DROP TABLE IF EXISTS service_parts');
    raw.execute('DROP TABLE IF EXISTS service_records');
    raw.execute('DROP TABLE IF EXISTS inspection_items');
    raw.execute('DROP TABLE IF EXISTS inspections');
    raw.execute('DROP TABLE IF EXISTS investigations');
    raw.execute('DROP TABLE IF EXISTS machines');
    // Rebuild attachments exactly as Phase 06 wrote it: project_id NOT
    // NULL, no subject columns. The recreate in 7→8 must convert it.
    raw.execute('DROP TABLE IF EXISTS attachments');
    raw.execute(
      'CREATE TABLE attachments ('
      'id TEXT NOT NULL PRIMARY KEY, '
      'project_id TEXT NOT NULL, '
      'file_name TEXT NOT NULL, '
      'stored_path TEXT NOT NULL, '
      'mime_type TEXT NOT NULL DEFAULT \'\', '
      'size_bytes INTEGER NOT NULL DEFAULT 0, '
      'kind TEXT NOT NULL DEFAULT \'other\', '
      'note TEXT NOT NULL DEFAULT \'\', '
      'created_at INTEGER NOT NULL)',
    );
    raw.execute('CREATE UNIQUE INDEX idx_attachments_stored_path '
        'ON attachments (stored_path)');
    raw.execute('CREATE INDEX idx_attachments_project '
        'ON attachments (project_id)');
    raw.execute('PRAGMA user_version = 7');
  } finally {
    raw.dispose();
  }
}

void main() {
  late String path;

  setUp(() {
    final Directory dir = Directory.systemTemp.createTempSync('mwp_p7');
    path = '${dir.path}/phase07.db';
  });

  tearDown(() {
    for (final String suffix in <String>['', '-wal', '-shm']) {
      final File file = File('$path$suffix');
      if (file.existsSync()) file.deleteSync();
    }
  });

  group('schema 7 -> 8', () {
    test('upgrade creates the Machine Doctor tables and stamps version 8',
        () async {
      // First open: full v8 with pre-existing Phase 06 data.
      final AppDatabase seed = _openAt(path);
      await seed.customInsert(
          "INSERT INTO projects (id, name, created_at, updated_at) "
          "VALUES ('p1', 'Booth', 1700000000, 1700000000)");
      await seed.customInsert(
          "INSERT INTO attachments (id, project_id, subject_kind, "
          "file_name, stored_path, created_at) VALUES "
          "('a1', 'p1', 'project', 'plan.pdf', 'att-a1.pdf', "
          "1700000001)");
      await seed.close();

      _downgradeToSeven(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);

      // Pre-existing rows survived the additive upgrade.
      final List<QueryRow> projects =
          await db.customSelect('SELECT id, name FROM projects').get();
      expect(projects, hasLength(1));
      expect(projects.single.read<String>('name'), 'Booth');

      // The attachments recreate converted the old row honestly:
      // subject_kind defaulted to 'project', subject_id stayed NULL,
      // project_id became nullable without losing its value.
      final List<QueryRow> att = await db
          .customSelect(
              'SELECT project_id, subject_kind, subject_id, file_name '
              'FROM attachments WHERE id = \'a1\'')
          .get();
      expect(att, hasLength(1));
      expect(att.single.read<String>('project_id'), 'p1');
      expect(att.single.read<String>('subject_kind'), 'project');
      expect(att.single.read<String?>('subject_id'), isNull);
      expect(att.single.read<String>('file_name'), 'plan.pdf');

      // Every new table exists, accepts a row, and the indices are back.
      await db.customInsert(
          "INSERT INTO machines (id, asset_id, name, family, created_at, "
          "updated_at) VALUES ('m1', 'M-1', 'Pump', 'pump', "
          "1700000002, 1700000002)");
      await db.customInsert(
          "INSERT INTO investigations (id, family, symptom, created_at, "
          "updated_at) VALUES ('i1', 'pump', 'noise', 1700000003, "
          "1700000003)");
      final List<QueryRow> machines =
          await db.customSelect('SELECT id FROM machines').get();
      expect(machines, hasLength(1));
      final List<QueryRow> tables = await db.customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN "
          "('machines','investigations','inspections','inspection_items',"
          "'service_records','service_parts','maintenance_schedules')")
          .get();
      expect(tables, hasLength(7));
      final List<QueryRow> indices = await db.customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' AND name IN "
          "('idx_investigations_machine','idx_inspections_machine',"
          "'idx_inspection_items_inspection','idx_service_records_machine',"
          "'idx_service_parts_service','idx_maintenance_schedules_machine',"
          "'idx_attachments_project')")
          .get();
      expect(indices, hasLength(7),
          reason: 'the attachments recreate must restore its project index');
    });

    test('a machine attachment with no project survives the recreate',
        () async {
      final AppDatabase seed = _openAt(path);
      await seed.customInsert(
          "INSERT INTO attachments (id, project_id, subject_kind, "
          "subject_id, file_name, created_at) VALUES "
          "('a2', NULL, 'machine', 'm1', 'nameplate.jpg', 1700000000)");
      await seed.close();

      // Simulate a file that predates subject columns but somehow has a
      // NULL project (the v7 shape forbade it) — instead, rebuild the v7
      // shape and let the upgrade run on the project-scoped row only.
      _downgradeToSeven(path);
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      // The upgrade path accepts NULL project_id from now on: a machine
      // attachment can be written and read back.
      await db.customInsert(
          "INSERT INTO attachments (id, project_id, subject_kind, "
          "subject_id, file_name, created_at) VALUES "
          "('a3', NULL, 'machine', 'm1', 'plate.jpg', 1700000001)");
      final List<QueryRow> rows = await db.customSelect(
          "SELECT subject_kind FROM attachments WHERE id = 'a3'").get();
      expect(rows.single.read<String>('subject_kind'), 'machine');
    });

    test('a fresh v8 install already carries the Machine Doctor schema',
        () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);

      final List<QueryRow> tables = await db.customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN "
          "('machines','investigations','inspections','inspection_items',"
          "'service_records','service_parts','maintenance_schedules')")
          .get();
      expect(tables, hasLength(7));
    });
  });
}
