/// Drift database and its generated-code contract.
///
/// IMPORTANT — generated code is NOT committed by this workspace.
/// `app_database.g.dart` is produced by `dart run build_runner build`. The
/// owner runs that locally; see docs/phase-01/batch-1-report.md for the exact
/// command. Nothing here claims the app compiles before that step has run.
///
/// Schema version 1. Migration strategy is declared up-front so that later
/// batches add tables without guessing what happened in batch 1.
library;

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: <Type>[Projects])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Constructor for tests: pass an in-memory executor (for example
  /// `NativeDatabase.memory()`).
  ///
  /// Written as an explicit positional forward rather than `super.executor`,
  /// because drift's generated base constructor names that parameter `e`. A
  /// super-parameter can only forward to a parameter of the same name.
  AppDatabase.forTesting(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Batch 1 is schema 1 — there is nothing to migrate from yet.
          // Later batches add explicit `from == n` steps here; no destructive
          // fallbacks.
        },
        beforeOpen: (OpeningDetails details) async {
          // Enforce foreign keys for future tables that reference projects.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  /// Live (non-deleted) projects, newest first. Used by Recent Projects.
  ///
  /// Note the `$ProjectsTable` type: drift_dev generates a table class named
  /// after the table with a leading `$`, and that is the type the query builder
  /// hands to `where`/`orderBy` closures.
  Stream<List<ProjectRow>> watchRecentProjects({int limit = 5}) {
    return (select(projects)
          ..where(($ProjectsTable t) => t.deletedAt.isNull())
          ..orderBy(<OrderClauseGenerator<$ProjectsTable>>[
            ($ProjectsTable t) =>
                OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc),
          ])
          ..limit(limit))
        .watch();
  }

  /// Total live project count, for the section header and empty state.
  Stream<int> watchProjectCount() {
    final Expression<int> count = projects.id.count();
    return (selectOnly(projects)
          ..addColumns(<Expression<Object>>[count])
          ..where(projects.deletedAt.isNull()))
        .map((TypedResult row) => row.read(count) ?? 0)
        .watchSingle();
  }
}

QueryExecutor _openConnection() {
  // drift_flutter handles the platform channel and the on-device file location.
  // Offline-first: this is the only persistence, there is no remote sync.
  return driftDatabase(name: 'mwp_workshop');
}
