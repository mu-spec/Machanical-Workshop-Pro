/// Drift table definitions — the persistence foundation.
///
/// Batch 1 only needs enough schema to make Recent Projects honest: a real
/// local table that real rows are written to. Tables for parts, calculations,
/// cut plans and quotes belong to their own batches and are deliberately absent
/// — inventing empty ones now would misrepresent what exists.
///
/// Batch 4 adds exactly one more: [AppSettings]. Only two preferences are
/// stored, because only two exist. `architecture.md` §5 reserves columns for
/// decimals, theme mode and locale as well; none of them is added here, because
/// nothing yet reads them and a stored field with no consumer is a claim the app
/// cannot back up.
library;

import 'package:drift/drift.dart';

/// A user-created project. This is the entity Recent Projects lists.
///
/// `deletedAt` implements soft deletion so a future undo or archive feature has
/// something to work with; the Home query filters on `deletedAt IS NULL`.
@DataClassName('ProjectRow')
class Projects extends Table {
  /// UUID v4 generated at creation time, not an autoincrement int, so records
  /// remain stable if data is ever exported or synced in a later phase.
  TextColumn get id => text()();

  TextColumn get name => text().withLength(min: 1, max: 120)();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft-delete marker. Null means live.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// The single row of application preferences.
///
/// **One row, always.** The row is addressed by a fixed primary key
/// ([kAppSettingsRowId]) rather than inserted freely, so a second settings row is
/// impossible by construction instead of by convention. Reading settings when the
/// row does not exist yet returns an in-code default; the row is only written when
/// the user actually changes something. That is what makes repeated launches safe
/// — nothing ever writes a default over a saved choice.
///
/// Deliberately not present: `decimals`, `theme_mode`, `locale`. The architecture
/// doc reserves them for later phases, and Phase 01 is light-theme only with no
/// locale work. They arrive with the code that reads them.
@DataClassName('AppSettingsRow')
class AppSettings extends Table {
  /// Always [kAppSettingsRowId].
  ///
  /// **A primary key alone does not make this a single-row table.** It makes the
  /// *value* `app` unique, so `INSERT ... VALUES ('another', ...)` is accepted and
  /// a second, invisible settings row can exist. That was true in Batch 4 and the
  /// comment here claimed otherwise.
  ///
  /// So the constraint is explicit: the column may only hold
  /// [kAppSettingsRowId], which makes a row whose id is anything else impossible
  /// rather than merely unusual. Together with the primary key that yields exactly
  /// one possible row.
  ///
  /// Added in place — no schema migration. `app_settings` was created in schema 2
  /// and no build carrying version 2 has ever been distributed, so this changes
  /// the shape schema 2 has always had rather than altering a shipped table. The
  /// migration test asserts the constraint exists in the *emitted DDL*, so a fresh
  /// install and the v1 -> v2 path are both covered.
  TextColumn get id => text().customConstraint("NOT NULL CHECK (id = 'app')")();

  /// `metric` or `imperial`, stored as entered, per the architecture doc's
  /// cross-cutting column contract. The domain enum is the only thing allowed to
  /// produce these values; the column stays a string so the database has no
  /// opinion about Dart types.
  ///
  /// The allowed values are enforced by a real SQL `CHECK`, not by Dart-side
  /// validation alone. `withLength(min:, max:)` looks like it does this and does
  /// not: drift's generated DDL for a length constraint is just `TEXT NOT NULL`,
  /// and the length rule is applied by `validateIntegrity` inside the query
  /// builder. A raw statement — a migration, a corrupt file, a future caller —
  /// would sail straight past it. Since this column is what the UI reads back and
  /// trusts, the two legal literals are named in the schema itself.
  ///
  /// The literal list duplicates [UnitSystem]'s storage values on purpose: the
  /// schema is versioned and forward-only, so it must not change shape when a
  /// third system is added later. Adding one is a migration, and the `CHECK` is
  /// supposed to make that visible.
  TextColumn get unitSystem => text().customConstraint(
        "NOT NULL CHECK (unit_system IN ('metric', 'imperial'))",
      )();

  /// Whether the optional two-screen welcome has been completed or skipped.
  /// Defaults to false, which is also what an absent row means.
  BoolColumn get onboardingCompleted =>
      boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// The primary key of the single settings row.
const String kAppSettingsRowId = 'app';

// ── Phase 02: mechanical parts catalogue ────────────────────────────────────
//
// Five additive tables, schema 3. Design rules, all of them deliberate:
//
//  * **Catalogue data is reproducible, not user data.** `catalog_sources`,
//    `part_specs` and `catalogue_state` are seeded from the bundled JSON
//    assets and are *not* part of a user backup: they come back from the
//    assets on every fresh install, so backing them up would duplicate what
//    the app already ships.
//  * **Saved references are user data.** `saved_parts` (favourites + notes +
//    a specification snapshot) and `project_parts` (attach-to-project) are
//    backed up and restored.
//  * **No SQL foreign key from `saved_parts.part_id` to `part_specs`.** A
//    saved reference must survive a catalogue update that retires or re-shapes
//    a record; the snapshot columns are the source of truth for what the user
//    saw. A dangling `part_id` simply means "look it up live, else show the
//    snapshot" — never an error, never a silent deletion.
//  * **No SQL foreign key from `project_parts.project_id` either.** Restore
//    replaces every project row; a cascade would silently destroy the
//    associations this phase just added (the task forbids silently discarding
//    them). Links are re-attached when the same ids come back from a backup
//    and are filtered against live projects at query time. Application-level
//    integrity, documented, rather than a constraint that loses data.

/// One provenance source: a standard, a public reference, or a compiled
/// manufacturer document. Every `part_specs` row names exactly one.
@DataClassName('CatalogSourceRow')
class CatalogSources extends Table {
  /// Stable key (`iso-15`, `iso-261`, `asme-b1-1`, …) — referenced by
  /// catalogue records and by the source register document.
  TextColumn get id => text()();

  /// Human title, e.g. `Rolling bearings — Dimensions — radial bearings`.
  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// Issuing body (`International Organization for Standardization`, …).
  TextColumn get publisher => text().withLength(min: 1, max: 160)();

  /// Edition string when known (`2017`); null when not confirmed — an
  /// unconfirmed edition is recorded as unknown, never guessed.
  TextColumn get edition => text().nullable()();

  /// Document identifier as cited (`ISO 15`, `ASME B1.1`, …).
  TextColumn get documentRef => text().withLength(min: 1, max: 120)();

  /// Reference URL when one is known and citable; null otherwise.
  TextColumn get url => text().nullable()();

  /// Honest licence/redistribution note for this source. Required: the
  /// release blocker on catalogue rights is only closable when every source
  /// carries its basis here.
  TextColumn get licenseNote => text().withLength(min: 1, max: 500)();

  /// `source-reviewed` | `technically-signed-off` — nothing in this build may
  /// claim sign-off, because no technical reviewer has been named (PRD B2).
  TextColumn get verificationStatus => text().withLength(min: 1, max: 40)();

  TextColumn get notes => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// A single verified catalogue record — one candidate the finder can return.
///
/// Dimensions are stored **canonical SI (metres)** in named columns, not JSON:
/// the finder has to range-query bore/OD/width with an index, and a JSON blob
/// would either scan-parse or need a redundant indexed copy. Nullable columns
/// are per family: a belt profile has no bore, a fitting has no OD — null
/// means "not part of this family's geometry", never "zero".
///
/// Indexes (declared here so drift binds them to this table): designation
/// lookup, the family-scoped dimension range scan every dimension search
/// runs, provenance joins, and family/subtype browse filters.
@TableIndex(name: 'idx_part_specs_designation_key', columns: {#designationKey})
@TableIndex(
  name: 'idx_part_specs_family_dims',
  columns: {#family, #boreM, #outerM, #widthM},
)
@TableIndex(name: 'idx_part_specs_source', columns: {#sourceId})
@TableIndex(
  name: 'idx_part_specs_family_subtype',
  columns: {#family, #subtype},
)
@DataClassName('PartSpecRow')
class PartSpecs extends Table {
  /// Stable identifier (`brg-6204`, `brg-6204-2rs`, `orc-20x2`, …). Stable
  /// across catalogue versions so favourites and attachments keep working.
  TextColumn get id => text()();

  /// `bearing` | `fastener` | `seal` | `belt` | `fitting` (SQL CHECK below).
  TextColumn get family => text().customConstraint(
        "NOT NULL CHECK (family IN ('bearing','fastener','seal','belt','fitting'))",
      )();

  /// Family-specific subtype (`deep-groove-ball`, `metric-coarse`,
  /// `o-ring-metric`, `oil-seal-tc`, `v-belt-profile`, `bsp-parallel`, …).
  TextColumn get subtype => text().withLength(min: 1, max: 60)();

  /// Display designation exactly as a workshop reads it (`6204-2RS`,
  /// `M6×1`, `20 × 2.5`, `JIC -6`).
  TextColumn get designation => text().withLength(min: 1, max: 80)();

  /// Upper-cased, separator-normalised key for exact/partial lookup — the
  /// only thing the designation index runs against, so `6204 2rs` and
  /// `6204-2RS` resolve identically.
  TextColumn get designationKey => text().withLength(min: 1, max: 120)();

  /// One-line honest description (`Deep groove ball bearing`).
  TextColumn get description => text().withLength(min: 1, max: 200)();

  /// Null for generic standard parts; set when a record is genuinely
  /// manufacturer-specific. Never filled with a guess.
  TextColumn get manufacturer => text().nullable()();

  TextColumn get material => text().nullable()();

  /// Closure/variant suffix for bearing records (`2RS`, `ZZ`) — kept as its
  /// own field because suffixes are the thing users must not conflate.
  TextColumn get variantSuffix => text().nullable()();

  /// When this record is a variant of another, the base designation
  /// (`6204` → `6204-2RS`). Null for base records.
  TextColumn get baseDesignation => text().nullable()();

  // ── Dimensions, canonical SI (metres), family-dependent ───────────────────

  /// Bearing bore `d`, O-ring inside diameter, oil-seal inside diameter.
  RealColumn get boreM => real().nullable()();

  /// Bearing / oil-seal outside diameter `D`.
  RealColumn get outerM => real().nullable()();

  /// Bearing width `B`, oil-seal width.
  RealColumn get widthM => real().nullable()();

  /// O-ring cross-section `CS`, and any other section thickness.
  RealColumn get crossSectionM => real().nullable()();

  /// Thread major diameter (fasteners, fittings).
  RealColumn get majorDiaM => real().nullable()();

  /// Thread pitch in metres (metric threads, and every thread after the TPI
  /// conversion). Stored alongside `tpi` rather than instead of it: the
  /// published form for unified threads is TPI, and the conversion
  /// `pitch = 0.0254 / tpi` is exact.
  RealColumn get pitchM => real().nullable()();

  /// Threads per inch, as published for unified/pipe threads. Null for
  /// metric-pitch-only records.
  RealColumn get tpi => real().nullable()();

  /// Thread angle in degrees (60° metric/UN/NPT, 55° BSP, 37° JIC flare).
  RealColumn get threadAngleDeg => real().nullable()();

  /// Source-backed tapping drill diameter for fastener records; null when
  /// the source does not publish one for that size (honest absence, never a
  /// computed guess).
  RealColumn get tappingDrillM => real().nullable()();

  /// Belt profile top width.
  RealColumn get topWidthM => real().nullable()();

  /// Belt profile section height, when the source publishes it.
  RealColumn get profileHeightM => real().nullable()();

  /// Belt groove angle in degrees (40° for the compiled profiles).
  RealColumn get grooveAngleDeg => real().nullable()();

  /// Nominal length in metres for records that carry one. Null for every
  /// belt record in this build — see the length-convention blocker in
  /// `docs/phase-02/catalogue-records.md`.
  RealColumn get lengthM => real().nullable()();

  /// Which published convention [lengthM] follows (`inside`, `outside`,
  /// `effective`, `pitch`) when set. Required if `lengthM` is set.
  TextColumn get lengthConvention => text().nullable()();

  // ── Provenance ────────────────────────────────────────────────────────────

  /// FK-free reference to `catalog_sources.id` (same snapshot reasoning as
  /// `saved_parts`; validated by the importer, which rejects unknown ids).
  TextColumn get sourceId => text().withLength(min: 1, max: 80)();

  /// Where in the source: table, clause, annex (`Table 1`, `Table A.1`…).
  TextColumn get sourceLocator => text().nullable()();

  /// `source-reviewed` | `fixture` — fixture rows live only under
  /// `test/fixtures/` and can never reach this table; production accepts
  /// `source-reviewed` only. `technically-signed-off` will exist only after a
  /// named reviewer signs (PRD B2).
  TextColumn get verificationStatus =>
      text().withLength(min: 1, max: 40).customConstraint(
            "NOT NULL CHECK (verification_status IN ('source-reviewed','technically-signed-off'))",
          )();

  /// Honest per-record caveat (`load ratings vary by manufacturer — not
  /// compiled`, `edition unconfirmed`, …). Shown on the detail screen.
  TextColumn get reviewNote => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Single row recording which bundled catalogue version is imported.
///
/// Same one-row construction as [AppSettings]: fixed primary key plus a CHECK,
/// so a second state row is impossible by schema, not by convention.
@DataClassName('CatalogueStateRow')
class CatalogueState extends Table {
  TextColumn get id => text().customConstraint(
        "NOT NULL CHECK (id = 'catalogue')",
      )();

  /// The bundled JSON `version` currently loaded. Higher bundled version →
  /// transactional replace of sources + records; equal → no-op.
  IntColumn get version => integer()();

  DateTimeColumn get importedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Fixed primary key of the catalogue state row.
const String kCatalogueStateRowId = 'catalogue';

/// A saved reference: a verified candidate the user chose to keep, with its
/// note and an immutable snapshot of what the catalogue said at save time.
///
/// The snapshot is the whole point (task §14): if a later catalogue bundle
/// changes a dimension or retires a record, this row still shows the user
/// what they saved, under the catalogue version they saved it from.
///
/// Indexed on the live catalogue id (for lookup attempts) and on the
/// designation (for search) — both without a hard FK, per the group note.
@TableIndex(name: 'idx_saved_parts_part', columns: {#partId})
@TableIndex(name: 'idx_saved_parts_designation', columns: {#designation})
@DataClassName('SavedPartRow')
class SavedParts extends Table {
  TextColumn get id => text()();

  /// Live catalogue id at save time; may dangle after a catalogue update —
  /// see the table-level note. Never a SQL FK.
  TextColumn get partId => text()();

  TextColumn get designation => text().withLength(min: 1, max: 80)();

  /// Denormalised for list rendering without a catalogue join.
  TextColumn get family => text().customConstraint(
        "NOT NULL CHECK (family IN ('bearing','fastener','seal','belt','fitting'))",
      )();

  TextColumn get description => text().withLength(min: 1, max: 200)();

  /// JSON snapshot of the record's dimensions and provenance as saved
  /// (canonical SI + the entered-unit display strings). Bounded by the
  /// backup size limit like everything else.
  TextColumn get specSnapshotJson => text()();

  /// Catalogue bundle version the snapshot came from.
  IntColumn get catalogueVersion => integer()();

  /// User note; null when never edited (not an empty string, so "has a note"
  /// is a real distinction).
  TextColumn get note => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// A saved reference attached to a project — the "Parts" artefact list.
///
/// No SQL FKs by design (see the table-group note): restore replaces project
/// rows wholesale, and links must survive to re-attach when ids return.
/// Queries inner-join live projects and live saved parts, so an orphan link
/// is invisible rather than fatal.
@DataClassName('ProjectPartLinkRow')
class ProjectParts extends Table {
  TextColumn get projectId => text()();
  TextColumn get savedPartId => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{projectId, savedPartId};
}

// ── Phase 03: calculations, presets, custom formulas, material links ────────
//
// Same rules as the Phase 02 group above: additive, no SQL foreign keys,
// restore decides what survives. Everything here is user data — a calculation
// the user kept, a preset they named, a formula they wrote, a material they
// linked. None of it is reproducible from bundled assets, so all of it rides
// in backup sections.

/// One saved calculation result — the history row that lets a result reopen
/// with its original inputs, formula version and units.
///
/// `inputsJson` stores the **entered** strings and unit symbols verbatim
/// (never re-derived canonical values), so reopening shows exactly what the
/// user typed. `outputsJson` stores the canonical SI results plus the display
/// unit chosen per output. `formulaVersion` pins the calculator version that
/// produced the numbers: if the registry later ships a corrected formula, an
/// old history row is distinguishable from a fresh one instead of silently
/// reinterpreting old numbers.
@TableIndex(name: 'idx_calc_history_calculator', columns: {#calculatorId})
@DataClassName('CalculationHistoryRow')
class CalculationHistory extends Table {
  TextColumn get id => text()();

  /// Registry id (e.g. `c01-gear-ratio`) — may dangle if a calculator is ever
  /// retired; the history row then shows an honest "no longer available"
  /// rather than vanishing.
  TextColumn get calculatorId => text()();

  /// Title at save time, for the list without a registry lookup.
  TextColumn get title => text().withLength(min: 1, max: 120)();

  /// Calculator formula version that produced this result.
  TextColumn get formulaVersion => text().withLength(min: 1, max: 20)();

  /// JSON object: `{ "<key>": { "value": "<entered>", "unit": "<symbol>" } }`.
  TextColumn get inputsJson => text()();

  /// JSON object: `{ "<selectKey>": "<chosen option>" }`.
  TextColumn get selectsJson => text()();

  /// JSON object: `{ "<outputKey>": { "value": <canonical double>,
  /// "unit": "<display symbol>" } }`.
  TextColumn get outputsJson => text()();

  /// Set when the user exported/saved this calculation to a project. FK-free
  /// like every other reference here.
  TextColumn get projectId => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// A named preset for one calculator — inputs and selects, no results.
@TableIndex(name: 'idx_calc_presets_calculator', columns: {#calculatorId})
@DataClassName('CalcPresetRow')
class CalcPresets extends Table {
  TextColumn get id => text()();
  TextColumn get calculatorId => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();

  /// Same shape as [CalculationHistory.inputsJson].
  TextColumn get inputsJson => text()();
  TextColumn get selectsJson => text()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// A user-written custom formula — sandboxed arithmetic, never code.
///
/// `expression` is evaluated by the restricted parser in
/// `features/tools/domain/formula/`: numbers, declared variables, `+ - * / ^`,
/// parentheses and a fixed function whitelist. There is no statement
/// separator, no assignment, no property access and no way to name a function,
/// so nothing stored here can execute arbitrary code no matter what the user
/// (or a restored file) puts in the column.
@DataClassName('CustomFormulaRow')
class CustomFormulas extends Table {
  TextColumn get id => text()();

  /// User-created label — how the formula is listed and searched.
  TextColumn get name => text().withLength(min: 1, max: 80)();

  /// The arithmetic expression, bounded like the parser's own input limit.
  TextColumn get expression => text().withLength(min: 1, max: 500)();

  /// JSON array of variable declarations:
  /// `{ "key","label","unit","min","max" }` — the parser only ever sees
  /// numbers for these keys.
  TextColumn get variablesJson => text()();

  /// Label and display unit for the single numeric result.
  TextColumn get outputLabel => text().withLength(min: 1, max: 80)();
  TextColumn get outputUnit => text().withLength(min: 1, max: 20)();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// A material linked to a saved part ("stock") or to a project.
///
/// Composite primary key like [ProjectParts]: the link *is* the identity, so
/// a duplicate association cannot exist and the backup can detect one.
@TableIndex(name: 'idx_material_links_material', columns: {#materialId})
@DataClassName('MaterialLinkRow')
class MaterialLinks extends Table {
  /// Id from the shipped material registry (e.g. `astm-a36`) — shipped
  /// records are code, not rows, so this stays FK-free by design.
  TextColumn get materialId => text()();

  /// `part` (a saved reference = stock) or `project`.
  TextColumn get kind => text().customConstraint(
        "NOT NULL CHECK (kind IN ('part','project'))",
      )();

  /// `savedParts.id` when kind = `part`; `projects.id` when kind = `project`.
  TextColumn get refId => text()();

  /// Optional user note ("buy next batch", "check MTC").
  TextColumn get note => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey =>
      <Column<Object>>{materialId, kind, refId};
}

/// A saved fabrication design (Phase 04).
///
/// The row stores the editable form state (`inputsJson`) and the full
/// Pattern DTO as JSON (`patternJson`) — one source of truth for restore,
/// BOM and export, so a reloaded design reopens exactly what was saved.
/// `status` is denormalised for list queries; `patternJson` still carries
/// the complete validation block.
/// Phase 05 — reusable stock inventory: sheets, bars and offcuts.
/// Offcuts are rows with `isOffcut = true`, created only by the stock
/// service from actual consumed geometry (never from a candidate plan).
@DriftTable(name: 'stock_items')
class StockItems extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  /// 'sheet' | 'bar'
  TextColumn get kind => text()();
  TextColumn get materialId => text().withDefault(const Constant(''))();
  RealColumn get widthM => real().withDefault(const Constant(0))();
  RealColumn get heightM => real().withDefault(const Constant(0))();
  RealColumn get lengthM => real().withDefault(const Constant(0))();
  IntColumn get quantity => integer().withDefault(const Constant(1))();
  /// Reserved units — optimization never touches this; only explicit
  /// authorized actions via StockMovements do.
  IntColumn get reserved => integer().withDefault(const Constant(0))();
  RealColumn get unitCost => real().nullable()();
  TextColumn get currency => text().withDefault(const Constant(''))();
  BoolColumn get isOffcut => boolean().withDefault(const Constant(false))();
  TextColumn get sourceStockItemId => text().nullable()();
  TextColumn get sourceCutJobId => text().nullable()();
  TextColumn get projectId => text().nullable()();
  DateTimeColumn get createdAt => dateTime();

  @override
  Set<Column> get primaryKey => {id};
}

/// Operation log: every stock mutation carries a stable operation id —
/// the primary key — so a retry can never double-deduct (the insert
/// fails the unique constraint instead).
@DriftTable(name: 'stock_movements')
class StockMovements extends Table {
  /// Operation id (stable, generated once by the stock service).
  TextColumn get id => text()();
  TextColumn get stockItemId => text()();
  /// reserve | release | consume | reverse | receive
  TextColumn get kind => text()();
  IntColumn get deltaQty => integer()();
  TextColumn get cutJobId => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftTable(name: 'cut_jobs')
class CutJobs extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  /// CutMode.name: cut1d | cut2d
  TextColumn get mode => text()();
  /// mm | in (display preference captured at setup)
  TextColumn get units => text().withDefault(const Constant('mm'))();
  TextColumn get constraintsJson => text().withDefault(const Constant('{}'))();
  TextColumn get piecesJson => text().withDefault(const Constant('[]'))();
  TextColumn get stockSpecsJson => text().withDefault(const Constant('[]'))();
  /// Optional project handoff (Phase 06 grows this link; null = a job
  /// created outside any project).
  TextColumn get projectId => text().nullable()();
  DateTimeColumn get createdAt => dateTime();
  DateTimeColumn get updatedAt => dateTime();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftTable(name: 'cut_plans')
class CutPlans extends Table {
  TextColumn get id => text()();
  TextColumn get cutJobId => text()();
  IntColumn get revision => integer().withDefault(const Constant(1))();
  TextColumn get name => text().withDefault(const Constant(''))();
  TextColumn get strategy => text()();
  /// Full CutPlanResult JSON (validated before save).
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();
  /// validated | accepted | superseded
  TextColumn get status => text().withDefault(const Constant('validated'))();
  BoolColumn get stockTouched => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime();
  DateTimeColumn get updatedAt => dateTime();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_fabrication_designs_project', columns: {#projectId})
@TableIndex(name: 'idx_fabrication_designs_family', columns: {#familyId})
@DataClassName('FabricationDesignRow')
class FabricationDesigns extends Table {
  TextColumn get id => text()();

  /// Project the design belongs to; null = standalone (not yet linked).
  /// The backup layer rejects a *non-null* id that dangles after restore.
  TextColumn get projectId => text().nullable()();

  /// User label, 1–80 chars (the backup cap matches this).
  TextColumn get name => text().withLength(min: 1, max: 80)();

  TextColumn get familyId => text()();

  TextColumn get engineId => text()();

  IntColumn get engineVersion => integer()();

  IntColumn get revision => integer()();

  /// `valid`, `nonDevelopable`, `invalid` or `refusal` — the DTO status at
  /// save time.
  TextColumn get status => text()();

  IntColumn get quantity => integer()();

  /// Canonical metres.
  RealColumn get thicknessM => double()();

  /// JSON of the form: entered values, entered units, canonical dims,
  /// selects, allowances and material snapshot. Backup cap: 64 KB.
  TextColumn get inputsJson => text()();

  /// Full `PatternDesign.toJson()` — pieces, validation, approximation,
  /// references, notes, fingerprint. Backup cap: 4 MB.
  TextColumn get patternJson => text()();

  TextColumn get fingerprint => text()();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
