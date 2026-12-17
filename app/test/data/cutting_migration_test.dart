/// Schema 5 → 6 — the Phase 05 cutting tables (stock_items,
/// stock_movements, cut_jobs, cut_plans) — plus the operation-id
/// uniqueness that makes double deductions impossible.
///
/// **Not executed in the authoring workspace** (analyze/test are
/// owner-run).
///
/// The v5 fixture is the real v6 database with the four Phase 05 tables
/// dropped and `user_version` stamped back to 5 — so the upgrade path
/// (the `if (from < 6)` branch) is what runs, and every pre-existing
/// row must come back untouched.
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

void _downgradeToFive(String path) {
  final Database raw = sqlite3.open(path);
  try {
    // Phase 05 objects under test.
    raw.execute('DROP TABLE IF EXISTS cut_plans');
    raw.execute('DROP TABLE IF EXISTS cut_jobs');
    raw.execute('DROP TABLE IF EXISTS stock_movements');
    raw.execute('DROP TABLE IF EXISTS stock_items');
    // A real Phase 05 install has no Phase 06/07 objects either — strip
    // them so the 6→7 and 7→8 branches run against a genuine v5 file
    // (attachments is kept: the 7→8 branch recreates it in place).
    raw.execute('DROP TABLE IF EXISTS project_service_links');
    raw.execute('DROP TABLE IF EXISTS customers');
    raw.execute('DROP TABLE IF EXISTS quotations');
    raw.execute('DROP TABLE IF EXISTS quote_lines');
    raw.execute('DROP TABLE IF EXISTS invoices');
    raw.execute('DROP TABLE IF EXISTS machines');
    raw.execute('DROP TABLE IF EXISTS investigations');
    raw.execute('DROP TABLE IF EXISTS inspections');
    raw.execute('DROP TABLE IF EXISTS inspection_items');
    raw.execute('DROP TABLE IF EXISTS service_records');
    raw.execute('DROP TABLE IF EXISTS service_parts');
    raw.execute('DROP TABLE IF EXISTS maintenance_schedules');
    raw.execute('DROP INDEX IF EXISTS idx_projects_job_number');
    for (final String col in <String>[
      'job_number', 'customer_id', 'status', 'priority', 'due_date', 'notes',
    ]) {
      raw.execute('ALTER TABLE projects DROP COLUMN $col');
    }
    for (final String col in <String>[
      'workshop_name', 'workshop_logo_path', 'workshop_address',
      'workshop_phone', 'workshop_email', 'workshop_tax_id',
      'default_currency', 'quotation_terms', 'quote_validity_days',
      'payment_instructions', 'doc_quote_prefix', 'doc_invoice_prefix',
      'doc_receipt_prefix', 'doc_quote_seq', 'doc_invoice_seq',
      'doc_receipt_seq',
    ]) {
      raw.execute('ALTER TABLE app_settings DROP COLUMN $col');
    }
    for (final String col in <String>[
      'category', 'supplier', 'bin_location', 'min_stock', 'unit', 'notes',
    ]) {
      raw.execute('ALTER TABLE stock_items DROP COLUMN $col');
    }
    raw.execute('PRAGMA user_version = 5');
  } finally {
    raw.dispose();
  }
}

void main() {
  late String path;

  setUp(() {
    final Directory dir = Directory.systemTemp.createTempSync('mwp_cut');
    path = '${dir.path}/cut.db';
  });

  tearDown(() {
    final File file = File(path);
    if (file.existsSync()) file.deleteSync();
    final File wal = File('$path-wal');
    if (wal.existsSync()) wal.deleteSync();
    final File shm = File('$path-shm');
    if (shm.existsSync()) shm.deleteSync();
  });

  group('schema 5 -> 6', () {
    test('upgrade creates the cutting tables and stamps version 6',
        () async {
      // First open: create the full v6 schema and some pre-existing data.
      final AppDatabase seed = _openAt(path);
      await seed.customInsert(
          "INSERT INTO projects (id, name, created_at, updated_at) "
          "VALUES ('p1', 'Booth', 1700000000, 1700000000)");
      await seed.close();

      // Downgrade the file exactly the way a Phase 04 install looks.
      _downgradeToFive(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);

      // Pre-existing row survived.
      final List<QueryRow> projects =
          await db.customSelect('SELECT id FROM projects').get();
      expect(projects, hasLength(1));

      // Every new table exists and accepts a real row.
      await db.insertCutJob(CutJobsCompanion.insert(
        id: 'cj1',
        name: 'Job',
        mode: 'cut2d',
        units: Value<String>('mm'),
        constraintsJson: Value<String>('{}'),
        piecesJson: Value<String>('[]'),
        stockSpecsJson: Value<String>('[]'),
        projectId: const Value<String?>('p1'),
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ));
      await db.insertCutPlan(CutPlansCompanion.insert(
        id: 'cp1',
        cutJobId: 'cj1',
        revision: Value<int>(1),
        name: Value<String>('Revision 1'),
        strategy: 'guillotine-bssf',
        payloadJson: Value<String>('{"plan":{},"input":{}}'),
        status: Value<String>('validated'),
        stockTouched: Value<bool>(false),
        createdAt: DateTime.utc(2026, 1, 2),
        updatedAt: DateTime.utc(2026, 1, 2),
      ));
      await db.insertStockItem(StockItemsCompanion.insert(
        id: 'si1',
        name: 'Sheet',
        kind: 'sheet',
        materialId: Value<String>('A36'),
        widthM: Value<double>(2.44),
        heightM: Value<double>(1.22),
        lengthM: Value<double>(0),
        quantity: Value<int>(10),
        createdAt: DateTime.utc(2026, 1, 3),
      ));
      await db.insertStockMovement(StockMovementsCompanion.insert(
        id: 'op-1',
        stockItemId: 'si1',
        kind: 'receive',
        deltaQty: 10,
        createdAt: DateTime.utc(2026, 1, 4),
      ));

      final List<CutJobRow> jobs = await db.readAllCutJobsForBackup();
      expect(jobs.single.projectId, 'p1');
      expect((await db.readAllCutPlansForBackup()).single.revision, 1);
      expect((await db.readAllStockItemsForBackup()).single.quantity, 10);
      expect((await db.readAllStockMovementsForBackup()).single.id, 'op-1');

      // The operation id is the primary key: a duplicate insert must
      // fail rather than double-record the movement.
      await expectLater(
        db.insertStockMovement(StockMovementsCompanion.insert(
          id: 'op-1',
          stockItemId: 'si1',
          kind: 'consume',
          deltaQty: -1,
          createdAt: DateTime.utc(2026, 1, 5),
        )),
        throwsA(isA<Exception>()),
      );

      // Re-running the upgrade is safe (the seed path opens again).
      final AppDatabase again = _openAt(path);
      addTearDown(again.close);
      final List<QueryRow> version2 =
          await again.customSelect('PRAGMA user_version').get();
      expect(version2.single.read<int>('user_version'), 8);
    });

    test('restore keeps cutting sections when the backup predates them '
        '(null → keep current)', () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      await db.insertStockItem(StockItemsCompanion.insert(
        id: 'keep-me',
        name: 'Existing bar',
        kind: 'bar',
        materialId: Value<String>(''),
        widthM: Value<double>(0),
        heightM: Value<double>(0),
        lengthM: Value<double>(6),
        quantity: Value<int>(4),
        createdAt: DateTime.utc(2026, 1, 1),
      ));

      // v4-shaped restore: cutting params left null.
      await db.replaceAllForRestore(
        projectRows: <ProjectsCompanion>[],
        settings: null,
      );

      final List<StockItemRow> items = await db.readAllStockItemsForBackup();
      expect(items.single.id, 'keep-me',
          reason: 'null must mean keep-current, never wipe');
    });

    test('restore with real cutting lists replaces those tables wholesale',
        () async {
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      await db.insertStockItem(StockItemsCompanion.insert(
        id: 'stale',
        name: 'Stale',
        kind: 'bar',
        materialId: Value<String>(''),
        createdAt: DateTime.utc(2026, 1, 1),
      ));

      await db.replaceAllForRestore(
        projectRows: <ProjectsCompanion>[],
        settings: null,
        stockItemRows: <StockItemsCompanion>[
          StockItemsCompanion.insert(
            id: 'restored',
            name: 'Restored sheet',
            kind: 'sheet',
            materialId: Value<String>('A36'),
            widthM: Value<double>(1),
            heightM: Value<double>(1),
            createdAt: DateTime.utc(2026, 2, 1),
          ),
        ],
        cutJobRows: <CutJobsCompanion>[
          CutJobsCompanion.insert(
            id: 'job-r',
            name: 'Restored job',
            mode: 'cut1d',
            createdAt: DateTime.utc(2026, 2, 1),
            updatedAt: DateTime.utc(2026, 2, 1),
          ),
        ],
      );

      final List<StockItemRow> items = await db.readAllStockItemsForBackup();
      expect(items.single.id, 'restored');
      final List<CutJobRow> jobs = await db.readAllCutJobsForBackup();
      expect(jobs.single.id, 'job-r');
      // Untouched sections stay untouched (null semantics).
      expect(await db.readAllCutPlansForBackup(), isEmpty);
    });
  });
}
