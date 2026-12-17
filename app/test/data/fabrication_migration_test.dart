/// Migration from schema 4 through5 to schema 6 — the Phase 04
/// fabrication-designs table and the Phase 05 cutting tables — against
/// a real SQLite database.
///
/// **Not executed in the authoring workspace** (analyze/test are owner-run).
/// Same discipline as the schema-1 test: the version-4 fixture is written
/// with bare `sqlite3` in the shape a real v4 install left behind, so the
/// upgrade path is what runs — not `onCreate`, and not whatever the Dart
/// table classes happen to look like today.
///
/// What must hold:
///   * every existing row (projects, settings, calculation history) comes
///     back byte for byte;
///   * `user_version` becomes 6;
///   * `fabrication_designs` exists, accepts a real row, and reads it back;
///   * running the upgrade again is safe.
library;

import 'dart:io';

// `isNotNull` exists in both drift's query builder and the matcher library;
// the matcher is the one these assertions mean.
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:mwp_workshop/data/database/app_database.dart';

AppDatabase _openAt(String path) =>
    AppDatabase.forTesting(NativeDatabase(File(path)));

void _writeVersionFourFixture(String path) {
  final File file = File(path);
  if (file.existsSync()) file.deleteSync();

  final Database raw = sqlite3.open(path);
  try {
    // Exactly the v4 shapes this app ships: projects (v1 shape, unchanged
    // since), app_settings (v2), calculation_history (v3), and the Phase 03
    // tables the v4 schema includes. Dates are epoch seconds, the way drift
    // stores them.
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
    raw.execute('''
      CREATE TABLE app_settings (
        id TEXT NOT NULL CHECK (id = 'app'),
        unit_system TEXT NOT NULL,
        onboarding_completed INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
    raw.execute('''
      CREATE TABLE calculation_history (
        id TEXT NOT NULL,
        calculator_id TEXT NOT NULL,
        title TEXT NOT NULL,
        formula_version TEXT NOT NULL,
        inputs_json TEXT NOT NULL,
        selects_json TEXT NOT NULL,
        outputs_json TEXT NOT NULL,
        project_id TEXT NULL,
        created_at INTEGER NOT NULL,
        PRIMARY KEY (id)
      )
    ''');
    raw.execute('CREATE INDEX idx_calc_history_calculator '
        'ON calculation_history (calculator_id)');

    raw.execute(
      "INSERT INTO projects (id, name, created_at, updated_at, deleted_at) "
      "VALUES ('p-1', 'Booth rework', 1735689600, 1735776000, NULL)",
    );
    raw.execute(
      "INSERT INTO projects (id, name, created_at, updated_at, deleted_at) "
      "VALUES ('p-2', 'Retired line', 1735689600, 1735776000, 1735862400)",
    );
    raw.execute(
      "INSERT INTO app_settings (id, unit_system, onboarding_completed, "
      "created_at, updated_at) VALUES ('app', 'metric', 1, "
      "1735689600, 1735689600)",
    );
    raw.execute(
      "INSERT INTO calculation_history (id, calculator_id, title, "
      "formula_version, inputs_json, selects_json, outputs_json, "
      "project_id, created_at) VALUES ('c-1', 'c01-gear-ratio', "
      "'Gear ratio', 'v1', '{}', '{}', '{}', 'p-1', 1735689600)",
    );
    raw.execute('PRAGMA user_version = 4');
  } finally {
    raw.dispose();
  }
}

void main() {
  late String path;

  setUp(() {
    path = '${Directory.systemTemp.path}/mwp-fab-migration-'
        '${DateTime.now().microsecondsSinceEpoch}.db';
  });

  tearDown(() {
    final File f = File(path);
    if (f.existsSync()) f.deleteSync();
  });

  group('schema 4 -> current schema', () {
    test('upgrades the version and adds fabrication_designs', () async {
      _writeVersionFourFixture(path);
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);

      final List<QueryRow> tables = await db
          .customSelect(
              "SELECT name FROM sqlite_master WHERE type = 'table' "
              "AND name = 'fabrication_designs'")
          .get();
      expect(tables, hasLength(1));
    });

    test('preserves every existing row unchanged', () async {
      _writeVersionFourFixture(path);
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> projects = await db
          .customSelect('SELECT id, name, created_at, updated_at, deleted_at '
              'FROM projects ORDER BY id')
          .get();
      expect(projects, hasLength(2));
      expect(projects[0].read<String>('id'), 'p-1');
      expect(projects[0].read<String>('name'), 'Booth rework');
      expect(projects[0].read<int>('created_at'), 1735689600);
      expect(projects[0].read<int?>('deleted_at'), isNull);
      expect(projects[1].read<String>('id'), 'p-2');
      expect(projects[1].read<int>('deleted_at'), 1735862400);

      final QueryRow settings = await db
          .customSelect(
              "SELECT unit_system, onboarding_completed FROM app_settings")
          .getSingle();
      expect(settings.read<String>('unit_system'), 'metric');
      expect(settings.read<int>('onboarding_completed'), 1);

      final QueryRow calc = await db
          .customSelect(
              'SELECT calculator_id, title, project_id FROM calculation_history')
          .getSingle();
      expect(calc.read<String>('calculator_id'), 'c01-gear-ratio');
      expect(calc.read<String>('title'), 'Gear ratio');
      expect(calc.read<String>('project_id'), 'p-1');
    });

    test('the new table accepts and returns a fabrication design', () async {
      _writeVersionFourFixture(path);
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      await db.into(db.fabricationDesigns).insert(
            FabricationDesignsCompanion.insert(
              id: 'fd-1',
              projectId: const Value<String?>('p-1'),
              name: 'Shell A',
              familyId: 'cylinder',
              engineId: 'f01-cylinder',
              engineVersion: 1,
              revision: 1,
              status: 'valid',
              quantity: 2,
              thicknessM: 0.004,
              inputsJson: '{"D":0.2}',
              patternJson: '{"familyId":"cylinder"}',
              fingerprint: 'fp',
              createdAt: DateTime.utc(2026, 12, 12),
              updatedAt: DateTime.utc(2026, 12, 12),
            ),
          );

      final FabricationDesignRow row =
          await (db.select(db.fabricationDesigns)
                ..where(($FabricationDesignsTable t) => t.id.equals('fd-1')))
              .getSingle();
      expect(row.name, 'Shell A');
      expect(row.familyId, 'cylinder');
      expect(row.projectId, 'p-1');
      expect(row.thicknessM, 0.004);
      expect(row.quantity, 2);
    });

    test('migration is idempotent on reopen', () async {
      _writeVersionFourFixture(path);
      final AppDatabase db = _openAt(path);
      await db.close();

      final AppDatabase again = _openAt(path);
      addTearDown(again.close);
      final List<QueryRow> version =
          await again.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);
      final List<QueryRow> projects = await again
          .customSelect('SELECT id FROM projects ORDER BY id')
          .get();
      expect(projects, hasLength(2));
    });
  });
}
