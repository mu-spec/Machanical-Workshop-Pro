/// Schema 6 → 7 — the Phase 06 workspace: customers, quotations, quote
/// lines, invoice/receipt records, attachment metadata, project service
/// links, the unique job-number index, and the additive metadata columns
/// on `projects`, `app_settings` and `stock_items`.
///
/// **Not executed in the authoring workspace** (analyze/test are
/// owner-run).
///
/// The v6 fixture is the real v7 database with every Phase 06 table and
/// column dropped and `user_version` stamped back to 6 — so the
/// `if (from < 7)` branch is what runs, and every pre-existing row must
/// come back untouched.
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

void _downgradeToSix(String path) {
  final Database raw = sqlite3.open(path);
  try {
    // Phase 07 objects a real Phase 06 install never had (attachments is
    // kept — the 7→8 branch recreates it in place).
    raw.execute('DROP TABLE IF EXISTS maintenance_schedules');
    raw.execute('DROP TABLE IF EXISTS service_parts');
    raw.execute('DROP TABLE IF EXISTS service_records');
    raw.execute('DROP TABLE IF EXISTS inspection_items');
    raw.execute('DROP TABLE IF EXISTS inspections');
    raw.execute('DROP TABLE IF EXISTS investigations');
    raw.execute('DROP TABLE IF EXISTS machines');
    // Phase 06 tables (names as drift emits them).
    raw.execute('DROP TABLE IF EXISTS project_service_links');
    raw.execute('DROP TABLE IF EXISTS attachments');
    raw.execute('DROP TABLE IF EXISTS invoices');
    raw.execute('DROP TABLE IF EXISTS quote_lines');
    raw.execute('DROP TABLE IF EXISTS quotations');
    raw.execute('DROP TABLE IF EXISTS customers');
    // The unique index must go before the column it covers.
    raw.execute('DROP INDEX IF EXISTS idx_projects_job_number');
    // Additive project columns.
    raw.execute('ALTER TABLE projects DROP COLUMN job_number');
    raw.execute('ALTER TABLE projects DROP COLUMN customer_id');
    raw.execute('ALTER TABLE projects DROP COLUMN status');
    raw.execute('ALTER TABLE projects DROP COLUMN priority');
    raw.execute('ALTER TABLE projects DROP COLUMN due_date');
    raw.execute('ALTER TABLE projects DROP COLUMN notes');
    // Workshop profile columns on settings.
    const List<String> settingsCols = <String>[
      'workshop_name', 'workshop_logo_path', 'workshop_address',
      'workshop_phone', 'workshop_email', 'workshop_tax_id',
      'default_currency', 'quotation_terms', 'quote_validity_days',
      'payment_instructions', 'doc_quote_prefix', 'doc_invoice_prefix',
      'doc_receipt_prefix', 'doc_quote_seq', 'doc_invoice_seq',
      'doc_receipt_seq',
    ];
    for (final String col in settingsCols) {
      raw.execute('ALTER TABLE app_settings DROP COLUMN $col');
    }
    // Stock item metadata columns.
    const List<String> stockCols = <String>[
      'category', 'supplier', 'bin_location', 'min_stock', 'unit', 'notes',
    ];
    for (final String col in stockCols) {
      raw.execute('ALTER TABLE stock_items DROP COLUMN $col');
    }
    raw.execute('PRAGMA user_version = 6');
  } finally {
    raw.dispose();
  }
}

void main() {
  late String path;

  setUp(() {
    final Directory dir = Directory.systemTemp.createTempSync('mwp_p6');
    path = '${dir.path}/phase06.db';
  });

  tearDown(() {
    for (final String suffix in <String>['', '-wal', '-shm']) {
      final File file = File('$path$suffix');
      if (file.existsSync()) file.deleteSync();
    }
  });

  group('schema 6 -> 7', () {
    test('upgrade creates the workspace tables and stamps version 7',
        () async {
      // First open: create the full v7 schema with pre-existing data.
      final AppDatabase seed = _openAt(path);
      await seed.customInsert(
          "INSERT INTO projects (id, name, created_at, updated_at) "
          "VALUES ('p1', 'Booth', 1700000000, 1700000000)");
      await seed.customInsert(
          "INSERT INTO app_settings (id, unit_system, created_at, updated_at) "
          "VALUES ('app', 'metric', 1700000000, 1700000000)");
      await seed.close();

      // Make the file look exactly like a Phase 05 install.
      _downgradeToSix(path);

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
      final List<QueryRow> settings =
          await db.customSelect('SELECT id FROM app_settings').get();
      expect(settings, hasLength(1));

      // New columns arrived with honest defaults, no value rewritten.
      final List<QueryRow> upgraded =
          await db.customSelect('SELECT job_number, status, priority, notes '
              'FROM projects WHERE id = \'p1\'')
              .get();
      expect(upgraded.single.read<String?>('job_number'), isNull);
      expect(upgraded.single.read<String>('status'), 'draft');
      expect(upgraded.single.read<String>('priority'), 'normal');
      expect(upgraded.single.read<String>('notes'), '');

      final List<QueryRow> profile = await db
          .customSelect('SELECT workshop_name, default_currency '
              'FROM app_settings WHERE id = \'app\'')
          .get();
      expect(profile.single.read<String?>('workshop_name'), isNull,
          reason: 'a v6 profile is absent until the user enters one');

      // Every new table exists and accepts a real row.
      await db.customInsert(
          "INSERT INTO customers (id, name, created_at, updated_at) "
          "VALUES ('c1', 'Acme Fab', 1700000001, 1700000001)");
      await db.customInsert(
          "INSERT INTO quotations (id, group_id, revision, status, title, "
          "currency, tax_rate_ppm, discount_rate_ppm, overhead_minor, "
          "markup_ppm, validity_days, terms, subtotal_minor, "
          "discount_minor, tax_minor, total_minor, cost_minor, "
          "source_outdated, created_at, updated_at) "
          "VALUES ('q1', 'g1', 1, 'draft', 'Quote', 'USD', 0, 0, 0, 0, "
          "30, '', 1000, 0, 0, 1000, 0, 0, 1700000002, 1700000002)");
      final List<QueryRow> customers =
          await db.customSelect('SELECT id FROM customers').get();
      expect(customers, hasLength(1));
      final List<QueryRow> quotes =
          await db.customSelect('SELECT id FROM quotations').get();
      expect(quotes, hasLength(1));
    });

    test('the unique job number is enforced after the upgrade', () async {
      final AppDatabase seed = _openAt(path);
      await seed.close();
      _downgradeToSix(path);

      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      await db.customInsert(
          "INSERT INTO projects (id, name, job_number, created_at, updated_at) "
          "VALUES ('p1', 'Frame', 'JOB-2026-014', 1700000000, 1700000000)");

      // Two NULL job numbers never collide (SQLite unique-index rules).
      await db.customInsert(
          "INSERT INTO projects (id, name, created_at, updated_at) "
          "VALUES ('p2', 'One', 1700000000, 1700000000)");
      await db.customInsert(
          "INSERT INTO projects (id, name, created_at, updated_at) "
          "VALUES ('p3', 'Two', 1700000000, 1700000000)");

      // A duplicate job number is refused by the index, not by hope.
      bool rejected = false;
      try {
        await db.customInsert(
            "INSERT INTO projects (id, name, job_number, created_at, "
            "updated_at) VALUES ('p4', 'Frame again', 'JOB-2026-014', "
            "1700000000, 1700000000)");
      } catch (_) {
        // drift may surface the index violation as the sqlite3
        // exception or a wrapped one; either way the insert was refused.
        rejected = true;
      }
      expect(rejected, isTrue,
          reason: 'idx_projects_job_number must exist after the upgrade');
    });

    test('a fresh v7 install already carries the workspace schema',
        () async {
      // No downgrade: the onCreate path creates v7 directly, so the
      // same tables and index must be present without running onUpgrade.
      final AppDatabase db = _openAt(path);
      addTearDown(db.close);

      final List<QueryRow> version =
          await db.customSelect('PRAGMA user_version').get();
      expect(version.single.read<int>('user_version'), 8);

      final List<QueryRow> tables = await db.customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'table' "
          "AND name IN ('customers','quotations','quote_lines','invoices',"
          "'attachments','project_service_links')")
          .get();
      expect(tables, hasLength(6));

      final List<QueryRow> index = await db.customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'index' "
          "AND name = 'idx_projects_job_number'")
          .get();
      expect(index, hasLength(1));
    });
  });
}
