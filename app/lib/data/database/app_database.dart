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
import '../../features/cutting/domain/cut_types.dart';
import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: <Type>[
    Projects,
    AppSettings,
    CatalogSources,
    PartSpecs,
    CatalogueState,
    SavedParts,
    ProjectParts,
    CalculationHistory,
    CalcPresets,
    CustomFormulas,
    MaterialLinks,
    FabricationDesigns,
    StockItems,
    StockMovements,
    CutJobs,
    CutPlans,
    Customers,
    Quotations,
    QuoteLines,
    Invoices,
    Attachments,
    ProjectServiceLinks,
    Machines,
    Investigations,
    Inspections,
    InspectionItems,
    ServiceRecords,
    ServiceParts,
    MaintenanceSchedules,
    // Phase 08 (registered late — found missing during the Phase 09
    // review; without these five the generated row/companion classes
    // for the schema-9 tables could never exist).
    ModelDocuments,
    DrawingDocuments,
    DrawingAnnotations,
    NestingJobs,
    NestingPlans,
    // Phase 09
    MechanicalAssemblies,
  ],
)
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
  int get schemaVersion => 10;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          // Fresh installation: all tables, current shape. No migration runs.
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
          if (from < 3) {
            // 2 -> 3 adds the Phase 02 catalogue and saved-reference tables.
            // Purely additive: five `CREATE TABLE IF NOT EXISTS` and six
            // `CREATE INDEX IF NOT EXISTS`. `projects` and `app_settings` are
            // not recreated, not copied, not altered — a v2 install keeps its
            // rows byte for byte, which the migration test asserts by reading
            // them back after the upgrade. The catalogue state row is not
            // seeded either (same rule as settings): the importer writes it
            // when the first bundle is actually loaded, so an upgrade followed
            // by a failed asset read leaves an honest "no catalogue" state
            // instead of a version stamp with no data behind it.
            await m.createTable(catalogSources);
            await m.createTable(partSpecs);
            await m.createTable(catalogueState);
            await m.createTable(savedParts);
            await m.createTable(projectParts);

            await m.createIndex(idxPartSpecsDesignationKey);
            await m.createIndex(idxPartSpecsFamilyDims);
            await m.createIndex(idxPartSpecsSource);
            await m.createIndex(idxPartSpecsFamilySubtype);
            await m.createIndex(idxSavedPartsPart);
            await m.createIndex(idxSavedPartsDesignation);
          }
          if (from < 4) {
            // 3 -> 4 adds the Phase 03 user-data tables: calculation history,
            // calculator presets, user custom formulas and material links.
            // Purely additive — four `CREATE TABLE IF NOT EXISTS` and three
            // `CREATE INDEX IF NOT EXISTS`. Nothing existing is recreated,
            // copied or altered, and no row of any kind is seeded (same rule
            // as settings and catalogue state: the first write is the user's
            // own action, not a version stamp).
            await m.createTable(calculationHistory);
            await m.createTable(calcPresets);
            await m.createTable(customFormulas);
            await m.createTable(materialLinks);

            await m.createIndex(idxCalcHistoryCalculator);
            await m.createIndex(idxCalcPresetsCalculator);
            await m.createIndex(idxMaterialLinksMaterial);
          }
          if (from < 5) {
            // 4 -> 5 adds the Phase 04 fabrication designs table. Purely
            // additive: one `CREATE TABLE IF NOT EXISTS` and two
            // `CREATE INDEX IF NOT EXISTS`. Nothing existing is recreated,
            // copied or altered; no row is seeded (the first save is the
            // user's own action, not a version stamp).
            await m.createTable(fabricationDesigns);
            await m.createIndex(idxFabricationDesignsProject);
            await m.createIndex(idxFabricationDesignsFamily);
          }
          if (from < 6) {
            // 5 -> 6 adds the Phase 05 cutting tables (stock_items,
            // stock_movements, cut_jobs, cut_plans). Purely additive:
            // four `CREATE TABLE IF NOT EXISTS`; nothing existing is
            // recreated, copied or altered, and no row is seeded.
            await m.createTable(stockItems);
            await m.createTable(stockMovements);
            await m.createTable(cutJobs);
            await m.createTable(cutPlans);
          }
          if (from < 7) {
            // 6 -> 7 adds the Phase 06 advanced workspace: customers,
            // quotations + quote lines, invoice/receipt records, attachment
            // metadata and project service links, plus the additive metadata
            // columns on `projects`, `app_settings` and `stock_items`.
            // Purely additive — six `CREATE TABLE IF NOT EXISTS`, one
            // `CREATE INDEX IF NOT EXISTS` for the unique job number, and
            // `addColumn` for every new column (all nullable or defaulted,
            // so no existing row changes meaning and no value is rewritten).
            await m.createTable(customers);
            await m.createTable(quotations);
            await m.createTable(quoteLines);
            await m.createTable(invoices);
            await m.createTable(attachments);
            await m.createTable(projectServiceLinks);

            await m.addColumn(projects, projects.jobNumber);
            await m.addColumn(projects, projects.customerId);
            await m.addColumn(projects, projects.status);
            await m.addColumn(projects, projects.priority);
            await m.addColumn(projects, projects.dueDate);
            await m.addColumn(projects, projects.notes);
            await m.createIndex(idxProjectsJobNumber);

            // Tables created earlier in this same upgrade already have the
            // current columns. Only alter tables present in the old database.
            if (from >= 2) {
              await m.addColumn(appSettings, appSettings.workshopName);
              await m.addColumn(appSettings, appSettings.workshopLogoPath);
              await m.addColumn(appSettings, appSettings.workshopAddress);
              await m.addColumn(appSettings, appSettings.workshopPhone);
              await m.addColumn(appSettings, appSettings.workshopEmail);
              await m.addColumn(appSettings, appSettings.workshopTaxId);
              await m.addColumn(appSettings, appSettings.defaultCurrency);
              await m.addColumn(appSettings, appSettings.quotationTerms);
              await m.addColumn(appSettings, appSettings.quoteValidityDays);
              await m.addColumn(appSettings, appSettings.paymentInstructions);
              await m.addColumn(appSettings, appSettings.docQuotePrefix);
              await m.addColumn(appSettings, appSettings.docInvoicePrefix);
              await m.addColumn(appSettings, appSettings.docReceiptPrefix);
              await m.addColumn(appSettings, appSettings.docQuoteSeq);
              await m.addColumn(appSettings, appSettings.docInvoiceSeq);
              await m.addColumn(appSettings, appSettings.docReceiptSeq);
            }

            if (from >= 6) {
              await m.addColumn(stockItems, stockItems.category);
              await m.addColumn(stockItems, stockItems.supplier);
              await m.addColumn(stockItems, stockItems.binLocation);
              await m.addColumn(stockItems, stockItems.minStock);
              await m.addColumn(stockItems, stockItems.unit);
              await m.addColumn(stockItems, stockItems.notes);
            }
          }
          if (from < 8) {
            // 7 -> 8 adds the Phase 07 Machine Doctor & service manager:
            // seven additive tables (machines, investigations, inspections
            // + items, service records + parts, maintenance schedules) with
            // their indexes, plus ONE recreate: `attachments` gains a
            // nullable project_id and subject_kind/subject_id columns so
            // machine, investigation, inspection and service evidence can
            // associate honestly. Every existing row is copied with
            // subject_kind='project' — nothing is lost, no value rewritten.
            await m.createTable(machines);
            await m.createTable(investigations);
            await m.createTable(inspections);
            await m.createTable(inspectionItems);
            await m.createTable(serviceRecords);
            await m.createTable(serviceParts);
            await m.createTable(maintenanceSchedules);

            await m.createIndex(idxInvestigationsMachine);
            await m.createIndex(idxInspectionsMachine);
            await m.createIndex(idxInspectionItemsInspection);
            await m.createIndex(idxServiceRecordsMachine);
            await m.createIndex(idxServicePartsService);
            await m.createIndex(idxMaintenanceSchedulesMachine);

            // SQLite cannot relax a column's nullability in place — the
            // documented table-recreate path: build the new shape, copy,
            // swap. Column order below matches the drift definition; names
            // and defaults are what the schema check compares.
            if (from >= 7) {
              await customStatement(
                'CREATE TABLE attachments_new ('
                'id TEXT NOT NULL PRIMARY KEY, '
                'project_id TEXT, '
                "subject_kind TEXT NOT NULL DEFAULT 'project', "
                'subject_id TEXT, '
                'file_name TEXT NOT NULL, '
                'stored_path TEXT NOT NULL UNIQUE, '
                "mime_type TEXT NOT NULL DEFAULT '', "
                'size_bytes INTEGER NOT NULL DEFAULT 0, '
                "kind TEXT NOT NULL DEFAULT 'other', "
                "note TEXT NOT NULL DEFAULT '', "
                'created_at INTEGER NOT NULL)',
              );
              await customStatement(
                'INSERT INTO attachments_new (id, project_id, subject_kind, '
                'subject_id, file_name, stored_path, mime_type, size_bytes, '
                "kind, note, created_at) SELECT id, project_id, 'project', "
                'NULL, file_name, stored_path, mime_type, size_bytes, kind, '
                'note, created_at FROM attachments',
              );
              await customStatement('DROP TABLE attachments');
              await customStatement(
                'ALTER TABLE attachments_new RENAME TO attachments',
              );
            }
            // The old index was dropped with the recreated table; for an
            // older database, the current-shaped table was just created.
            await m.createIndex(idxAttachmentsProject);
          }
          if (from < 9) {
            // 8 -> 9 adds the Phase 08 persistence: five additive tables
            // (imported model documents, drawing documents + annotations,
            // nesting jobs + plans) with their indexes. Purely additive —
            // every existing row and column is untouched, and the new
            // project/document/job keys are all nullable so nothing
            // dangles when a parent is missing.
            await m.createTable(modelDocuments);
            await m.createTable(drawingDocuments);
            await m.createTable(drawingAnnotations);
            await m.createTable(nestingJobs);
            await m.createTable(nestingPlans);

            await m.createIndex(idxModelDocumentsProject);
            await m.createIndex(idxDrawingDocumentsProject);
            await m.createIndex(idxDrawingAnnotationsDocument);
            await m.createIndex(idxNestingJobsProject);
            await m.createIndex(idxNestingPlansJob);
          }
          if (from < 10) {
            // 9 -> 10 adds the Phase 09 mechanical assemblies table and
            // its project index. Purely additive: one CREATE TABLE IF
            // NOT EXISTS and one CREATE INDEX IF NOT EXISTS — no
            // existing row, column or index is touched, and nothing is
            // seeded (the first assembly is the user's own action).
            await m.createTable(mechanicalAssemblies);
            await m.createIndex(idxMechanicalAssembliesProject);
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

  // ── Phase 02: catalogue, saved references, project links ─────────────────

  /// The single catalogue-state row, or null before the first successful
  /// import (same "absent means never written" contract as settings).
  /// Row count of the imported catalogue — idempotency assertions in tests
  /// and the development progress report. Cheap (single COUNT).
  Future<int> countPartSpecs() async {
    final Expression<int> count = partSpecs.id.count();
    final int? value = await (selectOnly(partSpecs)..addColumns([count]))
        .map((TypedResult row) => row.read(count))
        .getSingle();
    return value ?? 0;
  }

  Future<CatalogueStateRow?> readCatalogueState() {
    return (select(catalogueState)
          ..where(($CatalogueStateTable t) =>
              t.id.equals(kCatalogueStateRowId)))
        .getSingleOrNull();
  }

  /// Atomically replaces **sources, records and the state row** with a newly
  /// validated bundle.
  ///
  /// Called only after the pure importer has accepted the whole JSON — a
  /// half-validated bundle never reaches this method. Inside one transaction:
  /// delete + insert means a crash mid-import leaves the *previous* catalogue
  /// intact, never a torn mixture of two versions. Saved references are not
  /// touched: they snapshot their own copy.
  Future<void> replaceCatalogueBundle({
    required int version,
    required List<CatalogSourcesCompanion> sourceRows,
    required List<PartSpecsCompanion> recordRows,
    required DateTime now,
  }) async {
    await transaction(() async {
      await delete(partSpecs).go();
      await delete(catalogSources).go();
      for (final CatalogSourcesCompanion s in sourceRows) {
        await into(catalogSources).insert(s);
      }
      for (final PartSpecsCompanion r in recordRows) {
        await into(partSpecs).insert(r);
      }

      await into(catalogueState).insert(
        CatalogueStateCompanion.insert(
          id: kCatalogueStateRowId,
          version: version,
          importedAt: now,
        ),
        onConflict: DoUpdate(
          ($CatalogueStateTable old) => CatalogueStateCompanion(
            version: Value<int>(version),
            importedAt: Value<DateTime>(now),
          ),
        ),
      );
    });
  }

  /// Family-scoped candidate loader for the matchers.
  ///
  /// The prefilter narrows in SQL using the family index and, when the search
  /// carries dimensions, an inclusive ±[toleranceM] band on each provided
  /// dimension — the *same* canonical metres the matcher then re-checks in
  /// Dart (SQL never decides a match, it only bounds the work). Hard [limit]
  /// keeps a pathological query from streaming the bundle into memory; the
  /// matchers treat hitting the limit as "possibly truncated" and say so in
  /// their result rather than pretending to be exhaustive.
  ///
  /// Null dimensions are skipped entirely: a designation-only search must not
  /// silently require every dimension column to be non-null.
  Future<List<PartSpecRow>> loadFamilyForMatching({
    required String family,
    double? boreM,
    double? outerM,
    double? widthM,
    double? crossSectionM,
    double? majorDiaM,
    double? pitchM,
    double? topWidthM,
    double? toleranceM,
    int limit = 500,
  }) {
    Expression<bool> conditions = partSpecs.family.equals(family);

    void band(RealColumn column, double? centre) {
      if (centre == null || toleranceM == null) return;
      conditions = conditions &
          column.isNotNull() &
          column.isBiggerOrEqualValue(centre - toleranceM) &
          column.isSmallerOrEqualValue(centre + toleranceM);
    }

    band(partSpecs.boreM, boreM);
    band(partSpecs.outerM, outerM);
    band(partSpecs.widthM, widthM);
    band(partSpecs.crossSectionM, crossSectionM);
    band(partSpecs.majorDiaM, majorDiaM);
    band(partSpecs.pitchM, pitchM);
    band(partSpecs.topWidthM, topWidthM);

    return (select(partSpecs)
          ..where(($PartSpecsTable t) => conditions)
          ..orderBy(<OrderClauseGenerator<$PartSpecsTable>>[
            ($PartSpecsTable t) => OrderingTerm(
                  expression: t.designationKey,
                  mode: OrderingMode.asc,
                ),
          ])
          ..limit(limit))
        .get();
  }

  /// One record by its stable id, or null if the current bundle has no such
  /// record (a saved reference may point at a retired id — callers fall back
  /// to the snapshot in that case).
  Future<PartSpecRow?> getPartById(String id) {
    return (select(partSpecs)..where(($PartSpecsTable t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// One record by normalised designation key (`BRG62042RS`), exact match —
  /// the lookup the "exact designation" result path uses.
  Future<PartSpecRow?> getPartByKey(String designationKey) {
    return (select(partSpecs)
          ..where(($PartSpecsTable t) =>
              t.designationKey.equals(designationKey))
          ..limit(1))
        .getSingleOrNull();
  }

  /// Partial search for Global Search and the finder's "partial name" path:
  /// normalised designation, human description, or family/subtype word —
  /// so `6204`, `6204-2RS` and `bearing` all reach real records. Bounded
  /// and ordered; [family] optionally scopes one family (the finder's
  /// browse) — null searches all families. ASCII case-insensitive LIKE.
  Future<List<PartSpecRow>> searchParts({
    required String key,
    String? family,
    int limit = 30,
  }) {
    final String needle = key.trim().toLowerCase();
    final String pattern = '%${_escapeLike(needle)}%';
    return (select(partSpecs)
          ..where(($PartSpecsTable t) {
            Expression<bool> live = t.designationKey.like(
              pattern,
              escapeChar: _likeEscape,
            ) |
                t.description.like(pattern, escapeChar: _likeEscape) |
                t.family.like(pattern, escapeChar: _likeEscape) |
                t.subtype.like(pattern, escapeChar: _likeEscape) |
                t.designation.like(pattern, escapeChar: _likeEscape);
            if (family != null) {
              live = live & t.family.equals(family);
            }
            return live;
          })
          ..orderBy(<OrderClauseGenerator<$PartSpecsTable>>[
            ($PartSpecsTable t) => OrderingTerm(
                  expression: t.designationKey,
                  mode: OrderingMode.asc,
                ),
          ])
          ..limit(limit))
        .get();
  }

  /// Every source row — the detail screen and the source register render
  /// straight from these (small: a handful of standards, not per-record).
  Future<List<CatalogSourceRow>> getAllSources() {
    return (select(catalogSources)
          ..orderBy(<OrderClauseGenerator<$CatalogSourcesTable>>[
            ($CatalogSourcesTable t) => OrderingTerm(
                  expression: t.id,
                  mode: OrderingMode.asc,
                ),
          ]))
        .get();
  }

  Future<CatalogSourceRow?> getSourceById(String id) {
    return (select(catalogSources)
          ..where(($CatalogSourcesTable t) => t.id.equals(id))
          ..limit(1))
        .getSingleOrNull();
  }

  /// Inserts a saved reference (user action; ids are caller-generated UUIDs).
  Future<void> insertSavedPart(SavedPartsCompanion row) {
    return into(savedParts).insert(row);
  }

  /// One saved reference by id.
  Future<SavedPartRow?> getSavedPart(String id) {
    return (select(savedParts)..where(($SavedPartsTable t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  /// Whether a catalogue record is already saved (duplicate guard for the
  /// save button's honest disabled state).
  Future<bool> isPartSaved(String partId) async {
    final Expression<int> count = savedParts.id.count();
    final int value = await (selectOnly(savedParts)
          ..addColumns(<Expression<Object>>[count])
          ..where(savedParts.partId.equals(partId)))
        .map((TypedResult row) => row.read(count) ?? 0)
        .getSingle();
    return value > 0;
  }

  /// Saved references for the Library, newest first, optional family filter
  /// and designation/note search — all in SQL, bounded by the caller's view.
  Stream<List<SavedPartRow>> watchSavedParts({
    String? family,
    String search = '',
    int limit = 200,
  }) {
    return (select(savedParts)
          ..where(($SavedPartsTable t) {
            Expression<bool> live = const Constant<bool>(true);
            if (family != null) {
              live = live & t.family.equals(family);
            }
            final String term = search.trim().toLowerCase();
            if (term.isNotEmpty) {
              live = live &
                  (t.designation.like('%${_escapeLike(term)}%',
                          escapeChar: _likeEscape) |
                      t.description.like('%${_escapeLike(term)}%',
                          escapeChar: _likeEscape) |
                      t.note.like('%${_escapeLike(term)}%',
                          escapeChar: _likeEscape));
            }
            return live;
          })
          ..orderBy(<OrderClauseGenerator<$SavedPartsTable>>[
            ($SavedPartsTable t) => OrderingTerm(
                  expression: t.updatedAt,
                  mode: OrderingMode.desc,
                ),
          ])
          ..limit(limit))
        .watch();
  }

  /// The saved reference for one catalogue record, newest first — the detail
  /// screen's "already saved" state, note editing and association list all
  /// hang off this row. Null when the record was never saved.
  Future<SavedPartRow?> getSavedPartByPartId(String partId) {
    return (select(savedParts)
          ..where(($SavedPartsTable t) => t.partId.equals(partId))
          ..orderBy(<OrderClauseGenerator<$SavedPartsTable>>[
            ($SavedPartsTable t) => OrderingTerm(
                  expression: t.updatedAt,
                  mode: OrderingMode.desc,
                ),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Updates only the note (and `updated_at`) — a note edit must never touch
  /// the snapshot or the designation.
  Future<void> updateSavedPartNote({
    required String id,
    required String? note,
    required DateTime now,
  }) {
    return (update(savedParts)
          ..where(($SavedPartsTable t) => t.id.equals(id)))
        .write(SavedPartsCompanion(
      note: Value<String?>(note),
      updatedAt: Value<DateTime>(now),
    ));
  }

  /// Hard-deletes a saved reference and, by application-level cascade, its
  /// project links (kept consistent here rather than by SQL FK, per the
  /// table-group note).
  Future<void> deleteSavedPart(String id) async {
    await transaction(() async {
      await (delete(projectParts)
            ..where(($ProjectPartsTable t) => t.savedPartId.equals(id)))
          .go();
      // Phase 03: material links pointing at this part go with it — a link to
      // a record that no longer exists would render as a broken row.
      await (delete(materialLinks)
            ..where(($MaterialLinksTable t) =>
                t.kind.equals('part') & t.refId.equals(id)))
          .go();
      await (delete(savedParts)..where(($SavedPartsTable t) => t.id.equals(id)))
          .go();
    });
  }

  /// Attaches a saved reference to a project. `insertOrIgnore`: tapping
  /// attach twice is a no-op, not a duplicate row.
  Future<void> attachSavedPartToProject({
    required String projectId,
    required String savedPartId,
    required DateTime now,
  }) {
    return into(projectParts).insert(
      ProjectPartsCompanion.insert(
        projectId: projectId,
        savedPartId: savedPartId,
        createdAt: now,
      ),
      mode: InsertMode.insertOrIgnore,
    );
  }

  /// Removes one association without deleting either side.
  Future<void> detachSavedPartFromProject({
    required String projectId,
    required String savedPartId,
  }) {
    return (delete(projectParts)
          ..where(($ProjectPartsTable t) =>
              t.projectId.equals(projectId) &
              t.savedPartId.equals(savedPartId)))
        .go();
  }

  /// Saved references attached to one project, joined against live links —
  /// orphaned links (restored file without their project) are invisible.
  Stream<List<SavedPartRow>> watchSavedPartsForProject(String projectId) {
    final query = select(savedParts).join(<Join>[
      innerJoin(
        projectParts,
        projectParts.savedPartId.equalsExp(savedParts.id) &
            projectParts.projectId.equals(projectId),
      ),
    ])
      ..orderBy(<OrderingTerm>[
        OrderingTerm.asc(savedParts.designation),
      ]);
    return query
        .watch()
        .map((List<TypedResult> rows) =>
            rows.map((TypedResult r) => r.readTable(savedParts)).toList());
  }

  /// Projects a saved reference is attached to (for "attached to" display and
  /// the remove-association list).
  Stream<List<ProjectRow>> watchProjectsForSavedPart(String savedPartId) {
    final query = select(projects).join(<Join>[
      innerJoin(
        projectParts,
        projectParts.projectId.equalsExp(projects.id) &
            projectParts.savedPartId.equals(savedPartId),
      ),
      innerJoin(savedParts, savedParts.id.equalsExp(projectParts.savedPartId)),
    ])
      ..where(projects.deletedAt.isNull())
      ..orderBy(<OrderingTerm>[OrderingTerm.asc(projects.name)]);
    return query
        .watch()
        .map((List<TypedResult> rows) =>
            rows.map((TypedResult r) => r.readTable(projects)).toList());
  }

  /// Every saved reference, including note and snapshot — read once for a
  /// backup.
  Future<List<SavedPartRow>> readAllSavedPartsForBackup() {
    return (select(savedParts)
          ..orderBy(<OrderClauseGenerator<$SavedPartsTable>>[
            ($SavedPartsTable t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  /// Every project association — read once for a backup.
  Future<List<ProjectPartLinkRow>> readAllProjectPartsForBackup() {
    return (select(projectParts)
          ..orderBy(<OrderClauseGenerator<$ProjectPartsTable>>[
            ($ProjectPartsTable t) => OrderingTerm(
                  expression: t.projectId,
                  mode: OrderingMode.asc,
                ),
            ($ProjectPartsTable t) => OrderingTerm(
                  expression: t.savedPartId,
                  mode: OrderingMode.asc,
                ),
          ]))
        .get();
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
  ///
  /// **Phase 02 additions:** [savedPartRows] and [projectPartRows] are the
  /// backup-format v2 sections. `null` means "this backup predates them" —
  /// a v1 Phase 01 backup then leaves the current favourites and attachments
  /// untouched (they are simply not part of that file's world), which is how
  /// "never silently discard favourites or associations" is implemented for
  /// old files. A v2 backup passes real lists (possibly empty) and those
  /// sections are replaced wholesale. The catalogue tables are never restored:
  /// they are reproducible from the bundled assets, not user data.
  ///
  /// **Phase 03 additions:** the four calculation/material sections follow the
  /// same null rule — `null` means the backup predates them and the user's
  /// current history, presets, formulas and links stay untouched; a v3 backup
  /// passes real lists (possibly empty) and those sections replace wholesale.
  Future<void> replaceAllForRestore({
    required List<ProjectsCompanion> projectRows,
    required AppSettingsCompanion? settings,
    List<SavedPartsCompanion>? savedPartRows,
    List<ProjectPartsCompanion>? projectPartRows,
    List<CalculationHistoryCompanion>? calculationRows,
    List<CalcPresetsCompanion>? presetRows,
    List<CustomFormulasCompanion>? formulaRows,
    List<MaterialLinksCompanion>? materialLinkRows,
    List<FabricationDesignsCompanion>? fabricationDesignRows,
    List<CutJobsCompanion>? cutJobRows,
    List<CutPlansCompanion>? cutPlanRows,
    List<StockItemsCompanion>? stockItemRows,
    List<StockMovementsCompanion>? stockMovementRows,
    List<CustomersCompanion>? customerRows,
    List<QuotationsCompanion>? quotationRows,
    List<QuoteLinesCompanion>? quoteLineRows,
    List<InvoicesCompanion>? invoiceRows,
    List<ProjectServiceLinksCompanion>? serviceLinkRows,
    List<MachinesCompanion>? machineRows,
    List<InvestigationsCompanion>? investigationRows,
    List<InspectionsCompanion>? inspectionRows,
    List<InspectionItemsCompanion>? inspectionItemRows,
    List<ServiceRecordsCompanion>? serviceRecordRows,
    List<ServicePartsCompanion>? servicePartRows,
    List<MaintenanceSchedulesCompanion>? scheduleRows,
    List<ModelDocumentsCompanion>? modelDocumentRows,
    List<DrawingDocumentsCompanion>? drawingDocumentRows,
    List<DrawingAnnotationsCompanion>? drawingAnnotationRows,
    List<NestingJobsCompanion>? nestingJobRows,
    List<NestingPlansCompanion>? nestingPlanRows,
    List<MechanicalAssembliesCompanion>? mechanicalAssemblyRows,
    // Attachments are intentionally absent: files are never stored inside a
    // backup archive, so a restore must not replace attachment rows either
    // (the table is simply left untouched). Disclosed in the ledger. The
    // same rule covers imported GLB models and drawing/photo originals:
    // their rows restore, the files stay where they are on disk.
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

      if (savedPartRows != null) {
        await delete(savedParts).go();
        for (final SavedPartsCompanion s in savedPartRows) {
          await into(savedParts).insert(s);
        }
      }

      if (projectPartRows != null) {
        await delete(projectParts).go();
        for (final ProjectPartsCompanion l in projectPartRows) {
          await into(projectParts).insert(l);
        }
      }

      if (calculationRows != null) {
        await delete(calculationHistory).go();
        for (final CalculationHistoryCompanion r in calculationRows) {
          await into(calculationHistory).insert(r);
        }
      }

      if (presetRows != null) {
        await delete(calcPresets).go();
        for (final CalcPresetsCompanion r in presetRows) {
          await into(calcPresets).insert(r);
        }
      }

      if (formulaRows != null) {
        await delete(customFormulas).go();
        for (final CustomFormulasCompanion r in formulaRows) {
          await into(customFormulas).insert(r);
        }
      }

      if (materialLinkRows != null) {
        await delete(materialLinks).go();
        for (final MaterialLinksCompanion r in materialLinkRows) {
          await into(materialLinks).insert(r);
        }
      }

      // Phase 04: null means the backup predates the section and the
      // user's current designs stay untouched; a v4 backup passes a real
      // list (possibly empty) and the table replaces wholesale.
      if (fabricationDesignRows != null) {
        await delete(fabricationDesigns).go();
        for (final FabricationDesignsCompanion r in fabricationDesignRows) {
          await into(fabricationDesigns).insert(r);
        }
      }

      // Phase 05: null means the backup predates the cutting sections and
      // the user's current jobs, plans and stock stay untouched; a newer
      // backup passes real lists (possibly empty) and each table replaces
      // wholesale. Stock movements ride along so operation ids keep their
      // no-double-deduct guarantee across restore.
      if (cutJobRows != null) {
        await delete(cutJobs).go();
        for (final CutJobsCompanion r in cutJobRows) {
          await into(cutJobs).insert(r);
        }
      }
      if (cutPlanRows != null) {
        await delete(cutPlans).go();
        for (final CutPlansCompanion r in cutPlanRows) {
          await into(cutPlans).insert(r);
        }
      }
      if (stockItemRows != null) {
        await delete(stockItems).go();
        for (final StockItemsCompanion r in stockItemRows) {
          await into(stockItems).insert(r);
        }
      }
      if (stockMovementRows != null) {
        await delete(stockMovements).go();
        for (final StockMovementsCompanion r in stockMovementRows) {
          await into(stockMovements).insert(r);
        }
      }

      // Phase 06: null means the backup predates the section and the user's
      // current customers, quotes, invoices and links stay untouched; a v6
      // backup passes real lists (possibly empty) and each table replaces
      // wholesale — same rule as every Phase 02-05 section. Attachment rows
      // are never replaced (files are not in the archive).
      if (customerRows != null) {
        await delete(customers).go();
        for (final CustomersCompanion r in customerRows) {
          await into(customers).insert(r);
        }
      }
      if (serviceLinkRows != null) {
        await delete(projectServiceLinks).go();
        for (final ProjectServiceLinksCompanion r in serviceLinkRows) {
          await into(projectServiceLinks).insert(r);
        }
      }
      if (quotationRows != null) {
        await delete(quotations).go();
        for (final QuotationsCompanion r in quotationRows) {
          await into(quotations).insert(r);
        }
      }
      if (quoteLineRows != null) {
        await delete(quoteLines).go();
        for (final QuoteLinesCompanion r in quoteLineRows) {
          await into(quoteLines).insert(r);
        }
      }
      if (invoiceRows != null) {
        await delete(invoices).go();
        for (final InvoicesCompanion r in invoiceRows) {
          await into(invoices).insert(r);
        }
      }

      // Phase 07: the same null-means-keep-current rule — a pre-v7 file
      // leaves the user's machines, investigations, inspections, service
      // records and schedules untouched; a v7 file replaces wholesale.
      if (machineRows != null) {
        await delete(machines).go();
        for (final MachinesCompanion r in machineRows) {
          await into(machines).insert(r);
        }
      }
      if (investigationRows != null) {
        await delete(investigations).go();
        for (final InvestigationsCompanion r in investigationRows) {
          await into(investigations).insert(r);
        }
      }
      if (inspectionRows != null) {
        await delete(inspections).go();
        for (final InspectionsCompanion r in inspectionRows) {
          await into(inspections).insert(r);
        }
      }
      if (inspectionItemRows != null) {
        await delete(inspectionItems).go();
        for (final InspectionItemsCompanion r in inspectionItemRows) {
          await into(inspectionItems).insert(r);
        }
      }
      if (serviceRecordRows != null) {
        await delete(serviceRecords).go();
        for (final ServiceRecordsCompanion r in serviceRecordRows) {
          await into(serviceRecords).insert(r);
        }
      }
      if (servicePartRows != null) {
        await delete(serviceParts).go();
        for (final ServicePartsCompanion r in servicePartRows) {
          await into(serviceParts).insert(r);
        }
      }
      if (scheduleRows != null) {
        await delete(maintenanceSchedules).go();
        for (final MaintenanceSchedulesCompanion r in scheduleRows) {
          await into(maintenanceSchedules).insert(r);
        }
      }

      // Phase 08: same null-vs-empty rule — null means the backup
      // predates the sections and current rows stay untouched; a v8
      // backup passes real lists (possibly empty) and each table
      // replaces wholesale. Append-only nesting history travels whole.
      if (modelDocumentRows != null) {
        await delete(modelDocuments).go();
        for (final ModelDocumentsCompanion r in modelDocumentRows) {
          await into(modelDocuments).insert(r);
        }
      }
      if (drawingDocumentRows != null) {
        await delete(drawingDocuments).go();
        for (final DrawingDocumentsCompanion r in drawingDocumentRows) {
          await into(drawingDocuments).insert(r);
        }
      }
      if (drawingAnnotationRows != null) {
        await delete(drawingAnnotations).go();
        for (final DrawingAnnotationsCompanion r in drawingAnnotationRows) {
          await into(drawingAnnotations).insert(r);
        }
      }
      if (nestingJobRows != null) {
        await delete(nestingJobs).go();
        for (final NestingJobsCompanion r in nestingJobRows) {
          await into(nestingJobs).insert(r);
        }
      }
      if (nestingPlanRows != null) {
        await delete(nestingPlans).go();
        for (final NestingPlansCompanion r in nestingPlanRows) {
          await into(nestingPlans).insert(r);
        }
      }

      // Phase 09: same null-vs-empty rule — null means the backup
      // predates assemblies and current rows stay untouched; a v9
      // backup passes real lists (possibly empty) and the table
      // replaces wholesale, preserving every stored document JSON
      // byte for byte.
      if (mechanicalAssemblyRows != null) {
        await delete(mechanicalAssemblies).go();
        for (final MechanicalAssembliesCompanion r
            in mechanicalAssemblyRows) {
          await into(mechanicalAssemblies).insert(r);
        }
      }

      // Same keep-the-row, drop-the-link rule as calculations above: a
      // customer or project id that is not in the restored set becomes NULL
      // rather than dangling. Issued quotes keep their frozen JSON snapshots,
      // so an issued document still shows the customer it was issued to even
      // when the live customer row is gone.
      await customStatement(
        'UPDATE projects SET customer_id = NULL '
        'WHERE customer_id IS NOT NULL '
        'AND customer_id NOT IN (SELECT id FROM customers)',
      );
      // Phase 09: an assembly whose project is missing from the
      // restored set keeps its document and loses only the link —
      // historical topology is never discarded for a missing parent.
      await customStatement(
        "UPDATE mechanical_assemblies SET project_id = NULL, document_json = json_remove(document_json, '\$.projectId') "
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'UPDATE quotations SET customer_id = NULL, project_id = NULL '
        'WHERE (customer_id IS NOT NULL AND customer_id NOT IN (SELECT id FROM customers)) '
        'OR (project_id IS NOT NULL AND project_id NOT IN (SELECT id FROM projects))',
      );
      await customStatement(
        'UPDATE invoices SET customer_id = NULL, project_id = NULL, quote_id = NULL '
        'WHERE (customer_id IS NOT NULL AND customer_id NOT IN (SELECT id FROM customers)) '
        'OR (project_id IS NOT NULL AND project_id NOT IN (SELECT id FROM projects)) '
        'OR (quote_id IS NOT NULL AND quote_id NOT IN (SELECT id FROM quotations))',
      );
      // Attachment and service-link rows have no non-null "orphan" state to
      // fall back to (their project id is required), so a project missing
      // from the restored set drops those rows outright — the same rule the
      // backup validator applies to dangling designs. Attachment *files*
      // survive on disk; AttachmentManager.pruneOrphanFiles() removes files
      // whose row is gone, and the ledger discloses both halves.
      await customStatement(
        'DELETE FROM attachments WHERE project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'DELETE FROM project_service_links '
        'WHERE project_id NOT IN (SELECT id FROM projects)',
      );
      // Phase 07 records that require a machine drop when the machine is
      // not in the restored set (their machine id is NOT NULL — there is no
      // honest orphan state). Service rows keep their data and lose only a
      // dangling project link; parts whose stock item vanished are dropped
      // (stockItemId is NOT NULL). Machine attachments (project_id IS
      // NULL) are untouched by the project rule above.
      await customStatement(
        'DELETE FROM investigations WHERE machine_id IS NOT NULL '
        'AND machine_id NOT IN (SELECT id FROM machines)',
      );
      await customStatement(
        'DELETE FROM inspections WHERE machine_id NOT IN '
        '(SELECT id FROM machines)',
      );
      await customStatement(
        'DELETE FROM service_records WHERE machine_id NOT IN '
        '(SELECT id FROM machines)',
      );
      await customStatement(
        'DELETE FROM maintenance_schedules WHERE machine_id NOT IN '
        '(SELECT id FROM machines)',
      );
      await customStatement(
        'UPDATE service_records SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'DELETE FROM service_parts WHERE stock_item_id NOT IN '
        '(SELECT id FROM stock_items)',
      );

      // Projects were replaced wholesale: any history row exported to a
      // project that is not in the restored set loses its link rather than
      // pointing at a record that does not exist. The row itself — inputs,
      // results, formula version — is kept; only the project reference goes.
      // No DateTime is touched, so a statement (not the drift DSL) is safe.
      await customStatement(
        'UPDATE calculation_history SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      // The backup validator already refuses a design whose projectId is
      // not in the file, so this never fires on a file it accepted — it
      // keeps the invariant true after restore regardless.
      await customStatement(
        'UPDATE fabrication_designs SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      // Phase 08 dangling-link rules: project links are dropped to NULL
      // (the row keeps its data); annotations whose document is gone and
      // nesting plans whose job is gone are deleted outright (their
      // parent id is NOT NULL — there is no honest orphan state).
      await customStatement(
        'UPDATE model_documents SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'UPDATE drawing_documents SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'UPDATE drawing_annotations SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'DELETE FROM drawing_annotations WHERE document_id NOT IN '
        '(SELECT id FROM drawing_documents)',
      );
      await customStatement(
        'UPDATE nesting_jobs SET project_id = NULL '
        'WHERE project_id IS NOT NULL '
        'AND project_id NOT IN (SELECT id FROM projects)',
      );
      await customStatement(
        'DELETE FROM nesting_plans WHERE job_id NOT IN '
        '(SELECT id FROM nesting_jobs)',
      );
    });
  }

  // ── Phase 03: calculation history ───────────────────────────────────────

  /// History, newest first. [calculatorId] null = every calculator.
  Stream<List<CalculationHistoryRow>> watchCalculationHistory({
    String? calculatorId,
    int limit = 200,
  }) {
    final query = select(calculationHistory)
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ])
          ..limit(limit);
    if (calculatorId != null) {
      query.where(($CalculationHistoryTable t) =>
          t.calculatorId.equals(calculatorId));
    }
    return query.watch();
  }

  /// One history row by id — used when reopening a saved result.
  Future<CalculationHistoryRow?> getCalculationById(String id) {
    return (select(calculationHistory)
          ..where(($CalculationHistoryTable t) => t.id.equals(id)))
        .getSingleOrNull();
  }

  Future<void> insertCalculation(CalculationHistoryCompanion row) =>
      into(calculationHistory).insert(row);

  Future<void> deleteCalculation(String id) async {
    await (delete(calculationHistory)
          ..where(($CalculationHistoryTable t) => t.id.equals(id)))
        .go();
  }

  /// Removes every history row that exported to [projectId] when that project
  /// is hard-deleted by a restore. Soft delete keeps rows (the project may be
  /// undeleted in a later phase), so this is only called from restore.
  Future<void> detachCalculationsFromProject(String projectId) async {
    await (update(calculationHistory)
          ..where(($CalculationHistoryTable t) =>
              t.projectId.equals(projectId)))
        .write(const CalculationHistoryCompanion(projectId: Value(null)));
  }

  // ── Phase 03: calculator presets ────────────────────────────────────────

  Stream<List<CalcPresetRow>> watchPresetsForCalculator(String calculatorId) {
    return (select(calcPresets)
          ..where(($CalcPresetsTable t) =>
              t.calculatorId.equals(calculatorId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ]))
        .watch();
  }

  Future<void> insertPreset(CalcPresetsCompanion row) =>
      into(calcPresets).insert(row);

  Future<void> updatePreset({
    required String id,
    required String name,
    required String inputsJson,
    required String selectsJson,
    required DateTime now,
  }) async {
    await (update(calcPresets)
          ..where(($CalcPresetsTable t) => t.id.equals(id)))
        .write(CalcPresetsCompanion(
      name: Value(name),
      inputsJson: Value(inputsJson),
      selectsJson: Value(selectsJson),
      updatedAt: Value(now),
    ));
  }

  Future<void> deletePreset(String id) async {
    await (delete(calcPresets)..where(($CalcPresetsTable t) => t.id.equals(id)))
        .go();
  }

  // ── Phase 03: custom formulas ───────────────────────────────────────────

  Stream<List<CustomFormulaRow>> watchCustomFormulas() {
    return (select(customFormulas)
          ..orderBy([
            (t) => OrderingTerm(expression: t.name, mode: OrderingMode.asc),
          ]))
        .watch();
  }

  Future<void> insertCustomFormula(CustomFormulasCompanion row) =>
      into(customFormulas).insert(row);

  Future<void> updateCustomFormula({
    required String id,
    required String name,
    required String expression,
    required String variablesJson,
    required String outputLabel,
    required String outputUnit,
    required DateTime now,
  }) async {
    await (update(customFormulas)
          ..where(($CustomFormulasTable t) => t.id.equals(id)))
        .write(CustomFormulasCompanion(
      name: Value(name),
      expression: Value(expression),
      variablesJson: Value(variablesJson),
      outputLabel: Value(outputLabel),
      outputUnit: Value(outputUnit),
      updatedAt: Value(now),
    ));
  }

  Future<void> deleteCustomFormula(String id) async {
    await (delete(customFormulas)
          ..where(($CustomFormulasTable t) => t.id.equals(id)))
        .go();
  }

  // ── Phase 03: material links ────────────────────────────────────────────

  /// Links for one material, newest first.
  Stream<List<MaterialLinkRow>> watchLinksForMaterial(String materialId) {
    return (select(materialLinks)
          ..where(($MaterialLinksTable t) =>
              t.materialId.equals(materialId))
          ..orderBy([
            (t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
          ]))
        .watch();
  }

  /// All links pointing at one saved part or project (for cleanup and lists).
  Stream<List<MaterialLinkRow>> watchLinksForRef({
    required String kind,
    required String refId,
  }) {
    return (select(materialLinks)
          ..where(($MaterialLinksTable t) =>
              t.kind.equals(kind) & t.refId.equals(refId)))
        .watch();
  }

  /// Ids of materials linked to a given ref — used by list rows to show a
  /// "linked" affordance without a join per row.
  Future<List<String>> materialIdsLinkedTo({
    required String kind,
    required String refId,
  }) async {
    final List<MaterialLinkRow> rows = await (select(materialLinks)
          ..where(($MaterialLinksTable t) =>
              t.kind.equals(kind) & t.refId.equals(refId)))
        .get();
    return rows.map((MaterialLinkRow r) => r.materialId).toList();
  }

  Future<void> insertMaterialLink(MaterialLinksCompanion row) =>
      into(materialLinks).insert(row);

  Future<void> deleteMaterialLink({
    required String materialId,
    required String kind,
    required String refId,
  }) async {
    await (delete(materialLinks)
          ..where(($MaterialLinksTable t) =>
              t.materialId.equals(materialId) &
              t.kind.equals(kind) &
              t.refId.equals(refId)))
        .go();
  }

  // ── Phase 03: backup readers ────────────────────────────────────────────

  Future<List<CalculationHistoryRow>> readAllCalculationsForBackup() {
    return (select(calculationHistory)
          ..orderBy([
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<CalcPresetRow>> readAllPresetsForBackup() {
    return (select(calcPresets)
          ..orderBy([
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<CustomFormulaRow>> readAllCustomFormulasForBackup() {
    return (select(customFormulas)
          ..orderBy([
            (t) => OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<FabricationDesignRow>> readAllFabricationDesignsForBackup() {
    return (select(fabricationDesigns)
          ..orderBy([
            ($FabricationDesignsTable t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  // ── Cutting (Phase 05) ───────────────────────────────────────────────

  Future<int> insertCutJob(CutJobsCompanion row) => into(cutJobs).insert(row);

  Future<void> updateCutJob(String id, CutJobsCompanion row) =>
      (update(cutJobs)..where((CutJobs t) => t.id.equals(id))).write(row);

  Future<int> insertCutPlan(CutPlansCompanion row) =>
      into(cutPlans).insert(row);

  Future<void> updateCutPlan(String id, CutPlansCompanion row) =>
      (update(cutPlans)..where((CutPlans t) => t.id.equals(id))).write(row);

  Future<int> insertStockItem(StockItemsCompanion row) =>
      into(stockItems).insert(row);

  Future<void> updateStockItem(String id, StockItemsCompanion row) =>
      (update(stockItems)..where((StockItems t) => t.id.equals(id))).write(row);

  Future<int> insertStockMovement(StockMovementsCompanion row) =>
      into(stockMovements).insert(row);

  Future<void> deleteCutJobCascade(String id) async {
    await (delete(cutPlans)..where((CutPlans t) => t.cutJobId.equals(id))).go();
    await (delete(cutJobs)..where((CutJobs t) => t.id.equals(id))).go();
  }

  // ── Phase 06 backup readers (same shape as every section above) ──────────

  Future<List<CustomerRow>> readAllCustomersForBackup() {
    return (select(customers)
          ..orderBy([
            (Customers t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<QuotationRow>> readAllQuotationsForBackup() {
    return (select(quotations)
          ..orderBy([
            (Quotations t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<QuoteLineRow>> readAllQuoteLinesForBackup() {
    return (select(quoteLines)
          ..orderBy([
            (QuoteLines t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<InvoiceRow>> readAllInvoicesForBackup() {
    return (select(invoices)
          ..orderBy([
            (Invoices t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<ProjectServiceLinkRow>> readAllServiceLinksForBackup() {
    return (select(projectServiceLinks)
          ..orderBy([
            (ProjectServiceLinks t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  // ── Phase 07 backup readers (same shape as every section above) ─────────

  Future<List<MachineRow>> readAllMachinesForBackup() {
    return (select(machines)
          ..orderBy([
            (Machines t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<InvestigationRow>> readAllInvestigationsForBackup() {
    return (select(investigations)
          ..orderBy([
            (Investigations t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<InspectionRow>> readAllInspectionsForBackup() {
    return (select(inspections)
          ..orderBy([
            (Inspections t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<InspectionItemRow>> readAllInspectionItemsForBackup() {
    return (select(inspectionItems)
          ..orderBy([
            (InspectionItems t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<ServiceRecordRow>> readAllServiceRecordsForBackup() {
    return (select(serviceRecords)
          ..orderBy([
            (ServiceRecords t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<ServicePartRow>> readAllServicePartsForBackup() {
    return (select(serviceParts)
          ..orderBy([
            (ServiceParts t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<ModelDocumentRow>> readAllModelDocumentsForBackup() {
    return (select(modelDocuments)
          ..orderBy([
            (ModelDocuments t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<DrawingDocumentRow>> readAllDrawingDocumentsForBackup() {
    return (select(drawingDocuments)
          ..orderBy([
            (DrawingDocuments t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<DrawingAnnotationRow>> readAllDrawingAnnotationsForBackup() {
    return (select(drawingAnnotations)
          ..orderBy([
            (DrawingAnnotations t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<NestingJobRow>> readAllNestingJobsForBackup() {
    return (select(nestingJobs)
          ..orderBy([
            (NestingJobs t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<NestingPlanRow>> readAllNestingPlansForBackup() {
    return (select(nestingPlans)
          ..orderBy([
            (NestingPlans t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<MechanicalAssemblyRow>> readAllMechanicalAssembliesForBackup() {
    return (select(mechanicalAssemblies)
          ..orderBy([
            (MechanicalAssemblies t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<MaintenanceScheduleRow>> readAllSchedulesForBackup() {
    return (select(maintenanceSchedules)
          ..orderBy([
            (MaintenanceSchedules t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<CutJobRow>> readAllCutJobsForBackup() {
    return (select(cutJobs)
          ..orderBy([
            (CutJobs t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<CutPlanRow>> readAllCutPlansForBackup() {
    return (select(cutPlans)
          ..orderBy([
            (CutPlans t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<StockItemRow>> readAllStockItemsForBackup() {
    return (select(stockItems)
          ..orderBy([
            (StockItems t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<StockMovementRow>> readAllStockMovementsForBackup() {
    return (select(stockMovements)
          ..orderBy([
            (StockMovements t) =>
                OrderingTerm(expression: t.id, mode: OrderingMode.asc),
          ]))
        .get();
  }

  Future<List<MaterialLinkRow>> readAllMaterialLinksForBackup() {
    return (select(materialLinks)
          ..orderBy([
            (t) => OrderingTerm(expression: t.materialId, mode: OrderingMode.asc),
            (t) => OrderingTerm(expression: t.kind, mode: OrderingMode.asc),
            (t) => OrderingTerm(expression: t.refId, mode: OrderingMode.asc),
          ]))
        .get();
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
