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
@TableIndex(name: 'idx_projects_job_number', columns: {#jobNumber}, unique: true)
@DataClassName('ProjectRow')
class Projects extends Table {
  /// UUID v4 generated at creation time, not an autoincrement int, so records
  /// remain stable if data is ever exported or synced in a later phase.
  TextColumn get id => text()();

  TextColumn get name => text().withLength(min: 1, max: 120)();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Soft-delete marker. Null means live. Phase 06 reuses it as the archive
  /// flag: archive = set, reopen = clear. No second flag that could disagree.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  // ---- Phase 06: workspace metadata (all nullable/defaulted, additive) ----

  /// User-visible job number (e.g. `JOB-2026-014`); unique when set —
  /// SQLite unique indexes allow multiple NULLs, so projects without a job
  /// number never collide. Enforced by `idx_projects_job_number`.
  TextColumn get jobNumber => text().nullable()();

  /// Customer at the time of writing; validated in Dart (no SQL FK, matching
  /// the rest of the schema). Issued quotations snapshot their customer, so
  /// changing this later never alters issued documents.
  TextColumn get customerId => text().nullable()();

  /// draft | active | on-hold | completed | cancelled.
  TextColumn get status => text().withDefault(const Constant('draft')).customConstraint(
            "NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','active','on-hold','completed','cancelled'))",
          )();

  /// low | normal | high | urgent — shown on the edit form and as the
  /// workspace chip, where the approved designs carry a priority affordance.
  TextColumn get priority => text().withDefault(const Constant('normal')).customConstraint(
            "NOT NULL DEFAULT 'normal' CHECK (priority IN ('low','normal','high','urgent'))",
          )();

  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Free-form job notes; empty string, never null, so the edit form and the
  /// workspace read one type.
  TextColumn get notes => text().withDefault(const Constant(''))();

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

  // ---- Phase 06: workshop profile (user-entered only; no invented
  // identity, no country tax assumptions. Empty string / null = not set —
  // the UI shows "Not set" rather than fabricating details.) ----

  TextColumn get workshopName => text().withDefault(const Constant(''))();
  /// Absolute path to an optional logo image the user picked; null = none.
  TextColumn get workshopLogoPath => text().nullable()();
  TextColumn get workshopAddress => text().nullable()();
  TextColumn get workshopPhone => text().nullable()();
  TextColumn get workshopEmail => text().nullable()();
  /// Registration / tax identifier the user enters themselves; the app makes
  /// no claim about what it means in any jurisdiction.
  TextColumn get workshopTaxId => text().nullable()();
  /// ISO currency code used as the default when creating quotations. Empty =
  /// unset; the quotation builder then requires an explicit choice. Never
  /// invented from locale.
  TextColumn get defaultCurrency => text().withDefault(const Constant(''))();
  TextColumn get quotationTerms => text().withDefault(const Constant(''))();
  IntColumn get quoteValidityDays => integer().withDefault(const Constant(30))();
  TextColumn get paymentInstructions => text().withDefault(const Constant(''))();
  TextColumn get docQuotePrefix => text().withDefault(const Constant('Q'))();
  TextColumn get docInvoicePrefix => text().withDefault(const Constant('INV'))();
  TextColumn get docReceiptPrefix => text().withDefault(const Constant('RC'))();
  /// Number issued so far; the next document is value + 1. Advanced inside a
  /// transaction at issue/creation time so two documents cannot claim one
  /// number even if two screens save at once.
  IntColumn get docQuoteSeq => integer().withDefault(const Constant(0))();
  IntColumn get docInvoiceSeq => integer().withDefault(const Constant(0))();
  IntColumn get docReceiptSeq => integer().withDefault(const Constant(0))();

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
@DataClassName('StockItemRow')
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
  DateTimeColumn get createdAt => dateTime()();

  // ---- Phase 06: inventory metadata (m55/m56). Balances stay exactly where
  // Phase 05 put them — `quantity` and `reserved` are the only numbers that
  // ever matter; these columns classify and locate the row. ----

  /// raw | spare | consumable | offcut | other (m55's sections). `offcut`
  /// mirrors `isOffcut` for rows created by the stock service; both are set
  /// together, never independently.
  TextColumn get category => text().withDefault(const Constant('raw')).customConstraint(
            "NOT NULL DEFAULT 'raw' CHECK (category IN ('raw','spare','consumable','offcut','other'))",
          )();
  TextColumn get supplier => text().nullable()();
  /// Bin / shelf location label, free text.
  TextColumn get binLocation => text().nullable()();
  /// Minimum-stock threshold in [quantity]'s unit. Null = not configured —
  /// the row never appears in "Low stock" until the user sets a real number.
  RealColumn get minStock => real().nullable()();
  /// Display unit for the quantity ("ea", "m", "kg", "sheet"...). `ea` keeps
  /// Phase 05 rows rendering exactly as before.
  TextColumn get unit => text().withDefault(const Constant('ea'))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Operation log: every stock mutation carries a stable operation id —
/// the primary key — so a retry can never double-deduct (the insert
/// fails the unique constraint instead).
@DataClassName('StockMovementRow')
class StockMovements extends Table {
  /// Operation id (stable, generated once by the stock service).
  TextColumn get id => text()();
  TextColumn get stockItemId => text()();
  /// reserve | release | consume | reverse | receive | return | adjust |
  /// transfer (Phase 06). A transfer is two movements sharing one op-id
  /// prefix so the ledger stays append-only and each row keeps its own id.
  TextColumn get kind => text()();
  IntColumn get deltaQty => integer()();
  TextColumn get cutJobId => text().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CutJobRow')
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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CutPlanRow')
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
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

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
  RealColumn get thicknessM => real()();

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

// ---------------------------------------------------------------------------
// Phase 06 — Advanced Project Workspace, Quotations & Inventory.
//
// All additive. Existing tables gain nullable/defaulted columns through the
// v6 -> v7 migration; every new link is validated in Dart (and by the backup
// checks) rather than by a SQL FK, matching the Phase 04/05 style.
// ---------------------------------------------------------------------------

/// Local customer records. Name required; everything else optional. No cloud
/// sync, no contact scraping — user-entered rows only. `archivedAt` keeps the
/// soft-delete pattern: archived customers stay attached to historical quotes
/// and projects, and only *unreferenced* customers can be hard-deleted.
@TableIndex(name: 'idx_customers_name', columns: {#name})
@DataClassName('CustomerRow')
class Customers extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get businessName => text().nullable()();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get address => text().nullable()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get archivedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Quotations. Draft rows are editable; issued/accepted/rejected/superseded
/// rows are content-frozen snapshots (the repository refuses content writes
/// unless status = 'draft'). Revisions are new rows sharing `groupId` with
/// `revision + 1`. `number` is assigned at issue from the settings sequence
/// and is unique across revisions of every quote.
///
/// Money columns are exact minor units; rates are ppm; `currency` is the
/// quote's single currency — lines in another currency are validation
/// errors, never converted.
@TableIndex(name: 'idx_quotations_project', columns: {#projectId})
@TableIndex(name: 'idx_quotations_customer', columns: {#customerId})
@DataClassName('QuotationRow')
class Quotations extends Table {
  TextColumn get id => text()();
  /// Null = standalone draft (no project yet).
  TextColumn get projectId => text().nullable()();
  /// Null = customer not chosen yet; issued quotes snapshot the customer
  /// JSON so later edits cannot alter an issued document.
  TextColumn get customerId => text().nullable()();
  /// All revisions of one quotation share this id; `supersedesId` points at
  /// the previous revision row.
  TextColumn get groupId => text()();
  TextColumn get supersedesId => text().nullable()();
  /// Assigned at issue (e.g. `Q-0001`); null while a draft.
  TextColumn get number => text().nullable()();
  IntColumn get revision => integer().withDefault(const Constant(1))();
  /// draft | issued | accepted | rejected | superseded
  TextColumn get status =>
      text().withDefault(const Constant('draft')).customConstraint(
            "NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','issued','accepted','rejected','superseded'))",
          )();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get currency => text().withDefault(const Constant(''))();
  IntColumn get taxRatePpm => integer().withDefault(const Constant(0))();
  IntColumn get discountRatePpm => integer().withDefault(const Constant(0))();
  IntColumn get overheadMinor => integer().withDefault(const Constant(0))();
  IntColumn get markupPpm => integer().withDefault(const Constant(0))();
  IntColumn get validityDays => integer().withDefault(const Constant(30))();
  TextColumn get terms => text().withDefault(const Constant(''))();
  // Totals snapshot (documented order in quotation_totals.dart) — recomputed
  // on every draft save, frozen at issue.
  IntColumn get subtotalMinor => integer().withDefault(const Constant(0))();
  IntColumn get discountMinor => integer().withDefault(const Constant(0))();
  IntColumn get taxMinor => integer().withDefault(const Constant(0))();
  IntColumn get totalMinor => integer().withDefault(const Constant(0))();
  IntColumn get costMinor => integer().withDefault(const Constant(0))();
  /// True when a linked design/cut plan changed since a draft's import —
  /// the builder offers an explicit snapshot refresh; issued rows never
  /// re-evaluate.
  BoolColumn get sourceOutdated =>
      boolean().withDefault(const Constant(false))();
  DateTimeColumn get issuedAt => dateTime().nullable()();
  /// Frozen JSON at issue: customer record, workshop profile, project name +
  /// job number. Present only on issued rows.
  TextColumn get customerSnapshotJson => text().nullable()();
  TextColumn get workshopSnapshotJson => text().nullable()();
  TextColumn get projectSnapshotJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Editable line items. `sourceKind` + `sourceRefId` + `sourceRevision`
/// record where an imported quantity came from (fabrication BOM, cut plan,
/// stock item) so the builder can detect staleness without re-entering
/// geometry. `unitPriceMinor` is the selling price; `unitCostMinor` is the
/// optional estimated cost feeding margin/markup analysis — never summed
/// into the selling total.
@TableIndex(name: 'idx_quote_lines_quote', columns: {#quoteId})
@DataClassName('QuoteLineRow')
class QuoteLines extends Table {
  TextColumn get id => text()();
  TextColumn get quoteId => text()();
  /// material | labour | machine | consumables | finishing | service |
  /// other | overhead
  TextColumn get kind => text().customConstraint(
        "NOT NULL CHECK (kind IN ('material','labour','machine','consumables','finishing','service','other','overhead'))",
      )();
  TextColumn get description => text().withLength(min: 1, max: 300)();
  IntColumn get quantityMicros => integer().withDefault(const Constant(0))();
  TextColumn get unit => text().withDefault(const Constant('ea'))();
  IntColumn get unitPriceMinor => integer().withDefault(const Constant(0))();
  IntColumn get unitCostMinor => integer().nullable()();
  IntColumn get discountRatePpm => integer().withDefault(const Constant(0))();
  /// Must equal the quote's currency; the builder enforces this so totals
  /// never mix currencies.
  TextColumn get currency => text().withDefault(const Constant(''))();
  /// manual | fabrication_bom | cut_plan | stock_item | saved_part
  TextColumn get sourceKind => text().nullable()();
  TextColumn get sourceRefId => text().nullable()();
  /// Source fingerprint at import time (design `inputFingerprint`, plan
  /// `fingerprint`, stock item `updatedAt`) — compared on reopen to set
  /// `quotations.sourceOutdated`.
  TextColumn get sourceRevision => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Invoice and receipt records created from accepted quotations or completed
/// jobs. A *record*, not a payment instrument: no banking, no tax filing, no
/// accounting. Monetary snapshot columns keep the numbers that were recorded
/// even if the source quote later gains a new revision (issued quotes never
/// change, but a snapshot makes the independence explicit).
@TableIndex(name: 'idx_invoices_quote', columns: {#quoteId})
@TableIndex(name: 'idx_invoices_project', columns: {#projectId})
@DataClassName('InvoiceRow')
class Invoices extends Table {
  TextColumn get id => text()();
  /// invoice | receipt
  TextColumn get kind => text().customConstraint(
        "NOT NULL CHECK (kind IN ('invoice','receipt'))",
      )();
  /// Assigned at creation (e.g. `INV-0001`, `RC-0001`).
  TextColumn get number => text()();
  TextColumn get quoteId => text().nullable()();
  TextColumn get projectId => text().nullable()();
  TextColumn get customerId => text().nullable()();
  /// recorded | partial | paid
  TextColumn get status => text().withDefault(const Constant('recorded')).customConstraint(
            "NOT NULL DEFAULT 'recorded' CHECK (status IN ('recorded','partial','paid'))",
          )();
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withDefault(const Constant(''))();
  /// Record dates as entered (day precision) — date-only strings kept as
  /// DateTime at midnight for storage.
  DateTimeColumn get issuedDate => dateTime()();
  DateTimeColumn get dueDate => dateTime().nullable()();
  DateTimeColumn get paidDate => dateTime().nullable()();
  TextColumn get reference => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();
  /// Snapshot of the source quote's totals at record time (JSON) so the
  /// printed document shows what was recorded, not what a later view says.
  TextColumn get sourceQuoteSnapshotJson => text().nullable()();
  TextColumn get customerSnapshotJson => text().nullable()();
  TextColumn get workshopSnapshotJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Files saved with a project, in the app-private attachments directory.
/// Deliberately NOT part of the backup payload: files are never copied into
/// a backup archive, so restore must not touch this table either (rows left
/// in place keep pointing at files that are still there). Disclosed in the
/// completion ledger.
@TableIndex(name: 'idx_attachments_project', columns: {#projectId})
@DataClassName('AttachmentRow')
class Attachments extends Table {
  TextColumn get id => text()();

  /// Owning project — nullable since the Phase 07 (schema 8) recreate:
  /// machine / investigation / inspection / service attachments have no
  /// project and set [subjectKind]/[subjectId] instead. Project-scoped rows
  /// keep behaving exactly as Phase 06 did.
  TextColumn get projectId => text().nullable()();

  /// 'project' | 'machine' | 'investigation' | 'inspection' | 'service'.
  TextColumn get subjectKind =>
      text().withDefault(const Constant('project'))();

  /// Record id inside [subjectKind] for non-project attachments.
  TextColumn get subjectId => text().nullable()();
  /// Original user file name, sanitised to a safe basename (<= 120 chars).
  TextColumn get fileName => text()();
  /// Path relative to the app's attachments directory; unique — a collision
  /// gets a generated stem rather than an overwrite.
  TextColumn get storedPath => text().unique()();
  TextColumn get mimeType => text().withDefault(const Constant(''))();
  IntColumn get sizeBytes => integer().withDefault(const Constant(0))();
  /// image | document | other (derived from extension; validation whitelist)
  TextColumn get kind => text().withDefault(const Constant('other'))();
  TextColumn get note => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

/// Links from a project to future Phase 07 services (machine records,
/// maintenance, fault history). Phase 06 renders the real list and the add
/// form; Phase 07 attaches its own records to `refId`. Rows survive archive.
@DataClassName('ProjectServiceLinkRow')
class ProjectServiceLinks extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text()();
  /// machine | maintenance | fault | other — the Phase 07 record family.
  TextColumn get kind => text().withDefault(const Constant('other'))();
  TextColumn get label => text().withLength(min: 1, max:120)();
  /// Phase 07 record id when linked; null = a link created before Phase 07
  /// has a record to point at (shown honestly as "not linked yet").
  TextColumn get refId => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

// ── Phase 07: Machine Doctor & service manager ───────────────────────────

/// A machine / equipment record. `assetId` is the stable local identity the
/// QR label encodes; specs are user-entered (nameplate-confirmed) data —
/// nothing here is ever inferred by the app.
@DataClassName('MachineRow')
class Machines extends Table {
  TextColumn get id => text()();

  /// Stable asset identifier (e.g. `M-0001`), unique — the QR payload key.
  TextColumn get assetId => text().unique()();

  TextColumn get name => text().withLength(min: 1, max: 120)();

  /// EquipmentFamily.name slug: pump | compressor | fan | gearbox |
  /// conveyor | hydraulic.
  TextColumn get family => text().customConstraint(
          "NOT NULL CHECK (family IN ('pump','compressor','fan','gearbox',"
          "'conveyor','hydraulic'))")();

  TextColumn get manufacturer => text().withDefault(const Constant(''))();
  TextColumn get model => text().withDefault(const Constant(''))();
  TextColumn get serialNumber => text().withDefault(const Constant(''))();
  TextColumn get location => text().withDefault(const Constant(''))();

  /// Installation date where known; null = not known, never guessed.
  DateTimeColumn get installDate => dateTime().nullable()();

  /// Rated RPM from the nameplate (user-confirmed). Null = not known.
  IntColumn get ratedRpm => integer().nullable()();

  /// Rated power as written on the nameplate (e.g. "11 kW") — free text
  /// because nameplates are not uniform; confirmed, not parsed.
  TextColumn get ratedPower => text().withDefault(const Constant(''))();

  /// Other confirmed nameplate fields as JSON object (string keys).
  TextColumn get nameplateJson => text().withDefault(const Constant(''))();

  /// Default maintenance interval in days (feeds schedule suggestions).
  IntColumn get defaultIntervalDays => integer().nullable()();

  TextColumn get notes => text().withDefault(const Constant(''))();

  DateTimeColumn get archivedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_investigations_machine', columns: {#machineId})
/// A saved fault investigation (m60/m61). Answers travel as JSON so a
/// historical run replays exactly as it happened.
@DataClassName('InvestigationRow')
class Investigations extends Table {
  TextColumn get id => text()();

  /// Null = a standalone investigation not yet associated with a machine.
  TextColumn get machineId => text().nullable()();

  /// EquipmentFamily slug.
  TextColumn get family => text()();
  TextColumn get symptom => text()();
  TextColumn get component => text().withDefault(const Constant(''))();
  TextColumn get title => text().withDefault(const Constant(''))();

  /// JSON array of Answer objects — the preserved investigation history.
  TextColumn get answersJson => text().withDefault(const Constant('[]'))();

  /// open | closed.
  TextColumn get status => text().withDefault(const Constant('open'))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_inspections_machine', columns: {#machineId})
/// One checklist run (m65).
@DataClassName('InspectionRow')
class Inspections extends Table {
  TextColumn get id => text()();
  TextColumn get machineId => text()();

  /// ChecklistDefinition key.
  TextColumn get checklistKey => text()();

  /// in_progress | complete — an unfinished run is never auto-completed.
  TextColumn get status => text().withDefault(const Constant('in_progress'))();

  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_inspection_items_inspection', columns: {#inspectionId})
/// One item's recorded outcome within a checklist run.
@DataClassName('InspectionItemRow')
class InspectionItems extends Table {
  TextColumn get id => text()();
  TextColumn get inspectionId => text()();

  /// ChecklistItem key.
  TextColumn get itemKey => text()();

  /// satisfactory | requires_attention | not_inspected | not_applicable.
  TextColumn get outcome =>
      text().withDefault(const Constant('not_inspected'))();

  TextColumn get note => text().withDefault(const Constant(''))();

  /// Phase 06 attachment id when the user attached evidence; nullable.
  TextColumn get attachmentId => text().nullable()();

  /// Mirrors `outcome == requires_attention` for report queries.
  BoolColumn get unresolved => boolean().withDefault(const Constant(false))();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_service_records_machine', columns: {#machineId})
/// A completed-work service log entry (m64). History rows are preserved;
/// edits are the user's explicit correction, timestamped via updated_at.
@DataClassName('ServiceRecordRow')
class ServiceRecords extends Table {
  TextColumn get id => text()();
  TextColumn get machineId => text()();
  DateTimeColumn get serviceDate => dateTime()();

  /// preventive | corrective | inspection | other.
  TextColumn get serviceType => text().withDefault(const Constant('other'))();

  TextColumn get reportedIssue => text().withDefault(const Constant(''))();
  TextColumn get workPerformed => text().withDefault(const Constant(''))();
  TextColumn get observations => text().withDefault(const Constant(''))();
  TextColumn get findings => text().withDefault(const Constant(''))();

  /// Unresolved issues carried forward — never silently closed.
  TextColumn get unresolved => text().withDefault(const Constant(''))();

  DateTimeColumn get nextServiceDate => dateTime().nullable()();

  /// Workshop project association (validated in Dart, no SQL FK).
  TextColumn get projectId => text().nullable()();

  /// User-entered technician / contractor name — never fabricated.
  TextColumn get technician => text().withDefault(const Constant(''))();
  TextColumn get notes => text().withDefault(const Constant(''))();

  /// Actual recorded expenses in minor units (money engine rules).
  IntColumn get labourMinor => integer().withDefault(const Constant(0))();
  IntColumn get partsMinor => integer().withDefault(const Constant(0))();
  IntColumn get otherMinor => integer().withDefault(const Constant(0))();

  /// Currency code for the expense fields ('' when all expenses are 0).
  TextColumn get currency => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_service_parts_service', columns: {#serviceId})
/// Parts consumed by a service record, referencing real stock items.
/// Consumption itself is a separate, explicit StockService action.
@DataClassName('ServicePartRow')
class ServiceParts extends Table {
  TextColumn get id => text()();
  TextColumn get serviceId => text()();
  TextColumn get stockItemId => text()();

  /// Quantity in whole stock units (matches StockItems.quantity being int).
  IntColumn get quantity => integer().withDefault(const Constant(1))();

  /// Optional per-unit cost snapshot at time of service (minor units).
  IntColumn get unitCostMinor => integer().nullable()();
  TextColumn get note => text().withDefault(const Constant(''))();

  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_maintenance_schedules_machine', columns: {#machineId})
/// A maintenance schedule (m66). Due status is always computed from these
/// persisted dates — never estimated, never a badge without a schedule.
@DataClassName('MaintenanceScheduleRow')
class MaintenanceSchedules extends Table {
  TextColumn get id => text()();
  TextColumn get machineId => text()();

  TextColumn get name => text().withLength(min: 1, max: 120)();

  /// once | recurring.
  TextColumn get kind => text().withDefault(const Constant('once'))();
  DateTimeColumn get dueDate => dateTime()();

  /// Required when kind = recurring; days between services.
  IntColumn get intervalDays => integer().nullable()();

  /// pending | completed | cancelled.
  TextColumn get status => text().withDefault(const Constant('pending'))();

  BoolColumn get notifyEnabled => boolean().withDefault(const Constant(true))();

  /// Last local calendar day a notification was shown — the dedup key.
  DateTimeColumn get lastNotifiedDate => dateTime().nullable()();

  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

// ── Phase 08 — 3D library, drawing annotations, nesting ─────────────────────

@TableIndex(name: 'idx_model_documents_project', columns: {#projectId})
/// A user-imported 3D model (mmodel-library "my models"): the GLB lives
/// in app storage and is never part of a backup archive — only this row
/// travels, so a restore can flag a missing file instead of pretending
/// the geometry survived.
@DataClassName('ModelDocumentRow')
class ModelDocuments extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get family => text().withDefault(const Constant(''))();

  /// `imported` — bundled manifest models are assets, never rows here.
  TextColumn get sourceKind => text().withDefault(const Constant('imported'))();

  /// Absolute path of the copied GLB in app documents storage.
  TextColumn get filePath => text().withDefault(const Constant(''))();
  TextColumn get originalFileName => text().nullable()();
  TextColumn get licence => text().withDefault(const Constant(''))();
  TextColumn get attribution => text().withDefault(const Constant(''))();
  TextColumn get geometryRevision => text().withDefault(const Constant(''))();
  IntColumn get triangleCount => integer().withDefault(const Constant(0))();
  IntColumn get byteSize => integer().withDefault(const Constant(0))();
  IntColumn get componentCount => integer().withDefault(const Constant(0))();

  /// `pending-technical-review` until an owner review is recorded.
  TextColumn get technicalReviewStatus =>
      text().withDefault(const Constant('pending-technical-review'))();
  TextColumn get lastExportPath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_drawing_documents_project', columns: {#projectId})
/// An imported drawing, photo or PDF page (m69). The ORIGINAL file is
/// copied to app storage untouched and never rewritten; annotations and
/// calibration live in their own tables keyed by [id].
@DataClassName('DrawingDocumentRow')
class DrawingDocuments extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get title => text().withLength(min: 1, max: 200)();

  /// `pdf` | `image` | `photo`.
  TextColumn get sourceKind => text().withDefault(const Constant('image'))();
  TextColumn get originalPath => text().withDefault(const Constant(''))();
  IntColumn get originalBytes => integer().withDefault(const Constant(0))();

  /// Rendered page index (0-based) for PDFs;0 for images.
  IntColumn get pageIndex => integer().withDefault(const Constant(0))();
  IntColumn get pageCount => integer().withDefault(const Constant(1))();

  /// Page/document size in PDF points — the coordinate space annotation
  /// coordinates are normalised against.
  RealColumn get widthPt => real().withDefault(const Constant(0))();
  RealColumn get heightPt => real().withDefault(const Constant(0))();

  /// Calibration record JSON (reference corners, homography, RMS
  /// residual, method) — null when the document was never calibrated.
  TextColumn get calibrationJson => text().nullable()();
  TextColumn get lastExportPath => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_drawing_annotations_document', columns: {#documentId})
/// One annotation on a drawing/photo. Coordinates inside `dataJson` are
/// NORMALISED (0..1 of page size) so zoom, rotation and screen
/// resolution can never move saved geometry.
@DataClassName('DrawingAnnotationRow')
class DrawingAnnotations extends Table {
  TextColumn get id => text()();
  TextColumn get documentId => text()();
  TextColumn get projectId => text().nullable()();

  /// `dimension` | `text` | `line` | `marker` | `point`.
  TextColumn get kind => text()();
  TextColumn get dataJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_nesting_jobs_project', columns: {#projectId})
/// One saved irregular-nesting job (m70): the exact input the solver
/// ran (including fabrication Pattern DTO provenance) plus its unit
/// system. Results live in [NestingPlans] so historical plans are never
/// overwritten.
@DataClassName('NestingJobRow')
class NestingJobs extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get units => text().withDefault(const Constant('mm'))();

  /// CutJobInput JSON (mode=polygon) exactly as solved.
  TextColumn get inputJson => text()();

  /// Pattern DTO provenance when the job came from Fabrication Studio
  /// (design id, revision, fingerprint, approximation tolerance) —
  /// null for hand-entered jobs.
  TextColumn get provenanceJson => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_nesting_plans_job', columns: {#jobId})
/// One saved plan result for a [NestingJobs] row. Every run appends a
/// new row — reopening a job shows its history, and an old plan is
/// never silently replaced.
@DataClassName('NestingPlanRow')
class NestingPlans extends Table {
  TextColumn get id => text()();
  TextColumn get jobId => text()();
  TextColumn get planJson => text()();
  TextColumn get strategy => text().withDefault(const Constant(''))();
  BoolColumn get complete => boolean().withDefault(const Constant(false))();
  IntColumn get unplacedCount => integer().withDefault(const Constant(0))();
  RealColumn get utilization => real().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}

@TableIndex(name: 'idx_mechanical_assemblies_project', columns: {#projectId})
/// One saved mechanical assembly (m71, Phase 09): the complete
/// versioned DTO — geometry, topology, ports-by-derivation,
/// constraints, drive configuration, entered units and engine version —
/// stored as one document so reopen restores the EXACT historical
/// configuration instead of regenerating components with drifted
/// dimensions. Project link is nullable: an assembly is valuable on
/// its own and a missing project on restore clears the link rather
/// than the record.
@DataClassName('MechanicalAssemblyRow')
class MechanicalAssemblies extends Table {
  TextColumn get id => text()();
  TextColumn get projectId => text().nullable()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  IntColumn get revision => integer().withDefault(const Constant(1))();

  /// The assembly document (JSON, format version 1).
  TextColumn get documentJson => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => <Column<Object>>{id};
}
