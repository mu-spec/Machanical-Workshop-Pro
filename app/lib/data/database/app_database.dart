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

import '../../features/projects/domain/project_name.dart' show ProjectDateBands;
import '../../features/settings/domain/unit_system.dart' show UnitSystem;
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: <Type>[Projects, AppSettings])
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
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          // Fresh installation: both tables, current shape. No migration runs.
          await m.createAll();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          // Ordered, additive, one step per version. There is no `drop` or
          // `deleteTable` anywhere in this file, and there must never be: a
          // workshop's projects are the user's own records.
          if (from < 2) {
            // 1 -> 2 adds `app_settings` and touches nothing else. The Projects
            // table is not recreated, its rows are not copied, and no column of
            // it is altered — `createTable` emits a single
            // `CREATE TABLE IF NOT EXISTS`, which is why existing projects
            // survive byte for byte.
            //
            // No row is seeded here on purpose. An existing install keeps its
            // data and simply has no settings row yet, which the repository reads
            // as "defaults, never written". Seeding would mean a version bump
            // silently overwrote a preference on a later migration; not seeding
            // makes the first write the user's own choice.
            await m.createTable(appSettings);
          }
        },
        beforeOpen: (OpeningDetails details) async {
          // Enforce foreign keys for future tables that reference projects.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // ── Batch 4: settings ─────────────────────────────────────────────────────

  /// The stored preferences, or null when the user has never changed anything.
  ///
  /// Null is meaningful and is not the same as "defaults": it means nothing has
  /// ever been written, which is what lets [ensureSettingsRow] avoid clobbering a
  /// preference that a migration or a previous version might otherwise have
  /// replaced with a default.
  Stream<AppSettingsRow?> watchSettingsRow() {
    return (select(appSettings)
          ..where(($AppSettingsTable t) => t.id.equals(kAppSettingsRowId)))
        .watchSingleOrNull();
  }

  /// Creates the settings row on first use, leaving an existing one untouched.
  ///
  /// `insertOnConflictUpdate` is deliberately NOT used here: it would rewrite
  /// `unit_system` and `onboarding_completed` from whatever the caller passed.
  /// `InsertMode.insertOrIgnore` writes only when the row is absent, so calling
  /// this on every launch is safe and repeated launches cannot reset a saved
  /// preference.
  ///
  /// These writes use the typed query builder rather than `customStatement`.
  /// That is not a style preference: `customStatement` passes its arguments
  /// straight to sqlite3, which rejects a `DateTime` — drift only converts values
  /// to storage types inside the DSL. Passing a DateTime to raw SQL threw at
  /// runtime while compiling perfectly, which is exactly the class of bug the new
  /// repository tests caught on their first real execution.
  Future<void> ensureSettingsRow({
    required String unitSystem,
    required DateTime now,
  }) async {
    await into(appSettings).insert(
      AppSettingsCompanion.insert(
        id: kAppSettingsRowId,
        unitSystem: unitSystem,
        createdAt: now,
        updatedAt: now,
        onboardingCompleted: const Value<bool>(false),
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  /// Updates the stored unit system, creating the row if it is missing.
  ///
  /// A single upsert rather than read-then-write: two screens can save at once
  /// (onboarding and Settings both reach this), and a read-modify-write pair would
  /// let the later write resurrect a stale value.
  Future<void> setUnitSystem(String unitSystem, DateTime now) async {
    await into(appSettings).insert(
      AppSettingsCompanion.insert(
        id: kAppSettingsRowId,
        unitSystem: unitSystem,
        createdAt: now,
        updatedAt: now,
        onboardingCompleted: const Value<bool>(false),
      ),
      onConflict: DoUpdate(
        ($AppSettingsTable old) => AppSettingsCompanion(
          unitSystem: Value<String>(unitSystem),
          updatedAt: Value<DateTime>(now),
        ),
      ),
    );
  }

  /// Marks onboarding complete, creating the row if it is missing and preserving
  /// any unit system already stored.
  ///
  /// The conflict clause touches `onboarding_completed` and `updated_at` only, so
  /// an Imperial preference set before onboarding is still Imperial afterwards.
  Future<void> setOnboardingCompleted(DateTime now) async {
    await into(appSettings).insert(
      AppSettingsCompanion.insert(
        id: kAppSettingsRowId,
        unitSystem: UnitSystem.fallback.storageValue,
        createdAt: now,
        updatedAt: now,
        onboardingCompleted: const Value<bool>(true),
      ),
      onConflict: DoUpdate(
        ($AppSettingsTable old) => AppSettingsCompanion(
          onboardingCompleted: const Value<bool>(true),
          updatedAt: Value<DateTime>(now),
        ),
      ),
    );
  }

  /// Writes both preferences in one statement, atomically.
  ///
  /// This is the path onboarding uses: it must not be possible to record "onboarded"
  /// while losing the unit the user just chose, or vice versa.
  Future<void> completeOnboarding({
    required String unitSystem,
    required DateTime now,
  }) async {
    await into(appSettings).insert(
      AppSettingsCompanion.insert(
        id: kAppSettingsRowId,
        unitSystem: unitSystem,
        createdAt: now,
        updatedAt: now,
        onboardingCompleted: const Value<bool>(true),
      ),
      onConflict: DoUpdate(
        ($AppSettingsTable old) => AppSettingsCompanion(
          unitSystem: Value<String>(unitSystem),
          onboardingCompleted: const Value<bool>(true),
          updatedAt: Value<DateTime>(now),
        ),
      ),
    );
  }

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

  /// One live project by id, or null when it does not exist or is deleted.
  ///
  /// `watchSingleOrNull` rather than `watchSingle`: a project deleted in another
  /// tab, or a stale deep link, must yield null for the details screen to say so
  /// honestly. Throwing would turn a normal race into a crash.
  Stream<ProjectRow?> watchProjectById(String id) {
    return (select(projects)
          ..where(($ProjectsTable t) => t.id.equals(id) & t.deletedAt.isNull()))
        .watchSingleOrNull();
  }

  /// Live projects for the Projects dashboard: filtered, sorted and searched in
  /// SQL rather than in Dart.
  ///
  /// Doing it here matters for a real workshop database: a shop with a few
  /// hundred jobs should not load every row to show today's, and `LIKE` on an
  /// indexed text column is cheaper than filtering a materialised list.
  ///
  /// [sort] and [filter] are plain enums declared beside the repository rather
  /// than Drift-specific values, so the domain never depends on the query
  /// builder. Defaults reproduce [watchRecentProjects] exactly, which is why
  /// Home's behaviour cannot drift when this screen adds options.
  Stream<List<ProjectRow>> watchProjectList({
    ProjectSort sort = ProjectSort.modifiedDesc,
    ProjectFilter filter = ProjectFilter.all,
    String search = '',
    required DateTime now,
  }) {
    // One definition of the bands, shared with the row chips and the tests.
    // Duplicating "six days ago" here is how a filter and its label drift apart.
    final DateTime startOfToday = ProjectDateBands.startOfToday(now);
    final DateTime startOfWeek = ProjectDateBands.startOfWeek(now);

    return (select(projects)
          ..where(($ProjectsTable t) {
            Expression<bool> live = t.deletedAt.isNull();

            // Mutually exclusive date bands, in the user's local timezone: the
            // boundaries are built from local date components, so a job saved at
            // 23:50 yesterday is "Older" at 00:10 today whatever the UTC offset.
            switch (filter) {
              case ProjectFilter.all:
                break;
              case ProjectFilter.today:
                live = live & t.updatedAt.isBiggerOrEqualValue(startOfToday);
              case ProjectFilter.thisWeek:
                live = live &
                    t.updatedAt.isBiggerOrEqualValue(startOfWeek) &
                    t.updatedAt.isSmallerThanValue(startOfToday);
              case ProjectFilter.older:
                live = live & t.updatedAt.isSmallerThanValue(startOfWeek);
            }

            final String term = search.trim();
            if (term.isNotEmpty) {
              // Case-insensitive substring match on the name only. `LIKE` in
              // SQLite is case-insensitive for ASCII by default, which covers the
              // project names this app accepts; the ESCAPE clause keeps a literal
              // % or _ in a name from turning into a wildcard.
              live = live &
                  // A single backslash as the LIKE escape character, named so
                  // the intent is clear rather than a lone r'\\' in an argument.
                  t.name
                      .like('%${_escapeLike(term)}%', escapeChar: _likeEscape);
            }
            return live;
          })
          ..orderBy(<OrderClauseGenerator<$ProjectsTable>>[
            ($ProjectsTable t) {
              switch (sort) {
                case ProjectSort.modifiedDesc:
                  return OrderingTerm(
                    expression: t.updatedAt,
                    mode: OrderingMode.desc,
                  );
                case ProjectSort.createdDesc:
                  return OrderingTerm(
                    expression: t.createdAt,
                    mode: OrderingMode.desc,
                  );
                case ProjectSort.nameAsc:
                  // Collate.noCase so "duct" sorts beside "Duct" rather than
                  // after every capitalised name. Collate is drift's own class
                  // (expressions/text.dart), and `collate` is a method on
                  // Expression<String>, not a constructor wrapper.
                  return OrderingTerm(
                    expression: t.name.collate(Collate.noCase),
                    mode: OrderingMode.asc,
                  );
              }
            },
            // A stable tiebreak, so two projects saved in the same second never
            // swap places between rebuilds. Without it a list can visibly
            // reorder on an unrelated rebuild, which reads as a bug.
            ($ProjectsTable t) => OrderingTerm(
                  expression: t.createdAt,
                  mode: OrderingMode.desc,
                ),
          ]))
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

  // ── Batch 5: backup and restore ───────────────────────────────────────────

  /// Every project row, **including soft-deleted ones**.
  ///
  /// A backup is the user's records; a soft-deleted project is still one. This is
  /// the one query in the app that deliberately does not filter `deletedAt`.
  Future<List<ProjectRow>> readAllProjectsForBackup() {
    return (select(projects)
          ..orderBy(<OrderClauseGenerator<$ProjectsTable>>[
            ($ProjectsTable t) => OrderingTerm(expression: t.id),
          ]))
        .get();
  }

  /// The settings row, or null when none exists. Read once for a backup.
  Future<AppSettingsRow?> readSettingsRowForBackup() {
    return (select(appSettings)
          ..where(($AppSettingsTable t) => t.id.equals(kAppSettingsRowId)))
        .getSingleOrNull();
  }

  /// Replaces the entire contents with [projects] and [settings], atomically.
  ///
  /// **One transaction, all or nothing.** The delete and every insert happen
  /// inside drift's `transaction`, so SQLite either commits the whole replacement
  /// or rolls it back to what was there before. A failure part-way — a constraint,
  /// a name too long, an injected fault — cannot leave a half-restored database
  /// behind, because there is no state in which the transaction is partly applied.
  ///
  /// A transaction is already open by the time this runs, so the caller must not
  /// hold one: see `BackupRepository`, which opens none of its own around the
  /// snapshot and lets this be the only unit of work.
  Future<void> replaceAllForRestore({
    required List<ProjectsCompanion> projectRows,
    required AppSettingsCompanion? settings,
  }) async {
    await transaction(() async {
      // Delete first, then insert: the restored rows may legitimately reuse an id
      // that is currently present, which an insert-first order would reject.
      await delete(projects).go();
      for (final ProjectsCompanion p in projectRows) {
        await into(projects).insert(p);
      }

      await delete(appSettings).go();
      if (settings != null) {
        await into(appSettings).insert(settings);
      }
    });
  }
}

/// The escape character used by [_escapeLike]. Backslash, as SQLite documents.
const String _likeEscape = '\\';

/// Escapes the SQL `LIKE` wildcards so a project literally named "50% jig"
/// matches only itself.
String _escapeLike(String value) =>
    value.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');

/// Sort orders offered by the Projects dashboard.
///
/// Ordering by last modification is the default and was the pre-Batch-3
/// behaviour of Recent Projects, so the existing screen is unchanged.
enum ProjectSort {
  modifiedDesc,
  createdDesc,
  nameAsc,
}

/// Date bands offered by the Projects dashboard.
///
/// These replace the reference's Active / Draft / Completed segments, which
/// cannot be implemented without a `status` column that this phase's frozen
/// schema does not have. The bands are mutually exclusive and cover every live
/// project exactly once, so no project can be hidden by a filter and none
/// appears in two.
enum ProjectFilter {
  all,
  today,
  thisWeek,
  older,
}

QueryExecutor _openConnection() {
  // drift_flutter handles the platform channel and the on-device file location.
  // Offline-first: this is the only persistence, there is no remote sync.
  return driftDatabase(name: 'mwp_workshop');
}
