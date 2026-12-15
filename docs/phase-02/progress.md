# Phase 02 — durable progress document

Session-resume artifact for Phase 02 ("Complete Mechanical Part Identification System").
Read this first after any session interruption. Update at each stage completion.

## Ground rules (from owner; never violate)

- Implementation-only: no `flutter analyze` / `flutter test` / `build_runner` / APK-AAB /
  emulators / screenshot pipelines / CI monitoring. Tests are WRITTEN, never executed here.
- No invented catalogue records, specs or citations. No arbitrary record-count targets.
  Test fixtures live under `test/fixtures/`, never in production data.
  Unavailable families stay unavailable with a documented blocker.
- No fake OCR. If no safely integrable offline OCR exists, report the specific blocker.
- Preserve everything Phase 01 shipped (data, designs, tests, backup compatibility,
  minSdk 24 / targetSdk 36, R8, file_picker 13.6.3, no INTERNET permission).
- Push only by explicit sha; never force-push; no token in URLs.
- One consolidated completion report at the end; do not start Phase 03.

## Stage status

| # | Stage | Status |
|---|---|---|
| 1 | Repository inspection & reference review | DONE (this doc) |
| 2 | Engineering units foundation (TD-007) | DONE — 8 lib files + 6 test files |
| 3 | Catalogue schema + import/validation + data | DONE — 114 records / 12 sources, validated |
| 4 | Bearing identification | DONE — m20/m21/m22 + fixture 6204 gate |
| 5 | Fastener + fitting identification | DONE — m25 hub, m28, thread reference |
| 6 | Seal + belt identification | DONE — m26, m27 (length honest-no-match) |
| 7 | Offline OCR (honest availability) | DONE as blocker — port + unavailable adapter + m29 manual confirm (B-OCR-1) |
| 8 | Results, comparison, favorites, notes | DONE — m22/m23/m24, compare cap 3, snapshots |
| 9 | Project / Global Search / Library / backup | DONE — m59 parts section, parts search, library rows, backup format v2 |
| 10 | Comprehensive tests + source review + push + report | DONE — 480 tests written (never run), source-inspected, pushed (see report) |
| 11 | Phase 02 corrections (backup parser, tap drills, belt geometry/lengths, scan family-awareness, catalogue sources) | DONE — reports pending owner run (see correction list below) |

## Key decisions (recorded so they are not re-derived)

- **Reference review done**: `docs/product/PRD.md` (456), `docs/architecture/architecture.md`
  (392), `docs/final-design/Screen_Specifications.md` (556), `Screen_Inventory.md` (148),
  `Navigation_Flows.md`, `Implementation_Roadmap.md`; crops
  `docs/design/references/crops/03-bearing-finder.png`, `04-matches.png`, `07-bolt-thread.png`
  viewed (m20 segmented By-Dimension/By-Designation shell; m22 candidate cards with
  Best-Match badge + Compare + Save-to-Project; m25 hub with Identify-Bolt /
  Thread-Reference rows + common-standards chips).
- **DB**: schemaVersion 2 → 3, additive only: `catalog_sources`, `part_specs`,
  `saved_parts`, `project_parts`. `app_database.g.dart` is tracked but NOT regenerable
  in this workspace (build_runner forbidden) — owner must run
  `dart run build_runner build` after pulling; documented in report.
- **Units**: `lib/core/units/` pure Dart (no Flutter imports). Canonical SI storage:
  length → metre (mm = 0.001 m, inch = 0.0254 m exactly), mass → kg, force → N,
  pressure → Pa, angle → degree (engineering convention, documented exception).
  Display units chosen by the UI from the persisted `UnitSystem`; core stays system-agnostic.
  Rounding only at the display boundary; full double precision internally.
- **Catalogue data**: bundled JSON assets under `assets/catalogue/`, imported
  transactionally at startup, version-stamped; catalogue tables are NOT part of user
  backup (reproducible from assets). `saved_parts` snapshots designation + dims +
  catalogue_version so later catalogue updates never alter a saved reference.
- **OCR**: `OcrReader` port with an honest unavailable adapter (architecture §8 no-op
  pattern). No new dependency adopted without build verification — capture/recognise
  reported as a specific blocker; manual confirm/correction flow (m29) fully implemented.
- **Artwork**: no approved bearing/bolt/seal/belt artwork exists beyond
  `assets/images/tools/part-identifier.webp` (open ball bearing) and the tool tiles;
  finder screens reuse existing artwork with data-bound overlays. No artwork generated.

## Phase 02 corrections (stage 11) — honest ledger

- **Backup v2 parser** — restores favourites/associations: the parser now fills `savedParts`/`projectParts` from v2 files and validates the manifest counts, so a v2 round-trip is a real match (v1 files still leave both null → restore leaves favourites untouched; no regression).
- **Tap drills** — every compiled fastener (metric coarse, metric fine, inch UNC/UNF) now carries its `tappingDrillM` except `fast-m6x075`: the published drill charts for M6×0.75 disagree (5.2 vs 5.3 mm), so the record is deliberately honest-absent (`tappingDrillM` null, source locator states the absence, reviewNote names the exact disagreement). No drill is invented at the cost of honesty.
- **Belt geometry + lengths** — classical A height 0.010 → **0.008 m** (profile A as compiled is 13×8, not 13×10); SPZ top width 9.7 mm + height 8 mm; all narrow profiles (SPZ/SPA/SPB/SPC) now carry `profileHeightM`; classical B/C carry 0.011/0.014; D/E absent (honest); classical A/B/C and narrow profiles each carry the published ISO 4184 length-conversion constants (classical: Ld = Li + 30/43/56 mm; Lo = Li + 50/69/88 mm; narrow: Lw = Li + 38/45/60/83 mm; Lo = Li + 51/63/82/113 mm) implemented in `belt_lengths.dart`. The belt reviewNotes in the bundle carry these constants; the iso-4184 source notes now match the implemented constants.
- **Scan screen family-aware** — `scan_screen.dart` now has a family selector (Bearing/Fastener/Seal/Belt/Fitting). Routing: bearing → BearingMatcher; belt → BeltMatcher; the other families → new `DesignationMatcher` (exact designation key + suffix variants inside the picked family, honest cross-family refusal, honest no-match). The scanner never searches a family the user did not pick and never returns cross-family or partial matches as exact.
- **Catalogue provenance/titles/sources** — source titles/purpose dates and notes corrected: iso-261 = ISO general purpose metric screw threads (general plan), iso-724 = basic dimensions (2023), iso-2306 = drills for use prior to tapping (1972); iso-4183 = classical/narrow V-belt pulley grooves, iso-4184 = classical/narrow V-belt lengths in datum system (2025); iso-273 = clearance holes for bolts and screws; iso-6194 = radial lip seals; iso-4183's review notes updated. iso-4183 title/purpose and iso-261/iso-724 purpose are kept distinct (both metric screw threads but different stages); iso-2306 is cited for tap-drill geometry.
- **Tests** — `belt_lengths_test.dart` (8 tests, published constants, exact inversion, honest refusal) and `designation_matcher_test.dart` (5 tests: exact/suffix/cross-family/prefix/empty) added. `catalog_bundle_test.dart` now expects 0.008 for A/B/C heights; `matchers_test.dart` and the bundle JSON agree (SPZ top width 9.7 mm). Static expectation: 494 declarations / 1232 expects across 45 files (owner run pending — never executed here).
- **Final consolidation (partial-designation terminology)** — a designation-prefix match was labelled `MatchQuality.dimensional` even though no dimensions were compared; a new `MatchQuality.partialDesignation` tier now labels it honestly (never presented as dimensional/exact), in the bearing and designation matchers, with test coverage. The enum sorts weakest-first-last (after exact/dimensional/related).
- **Final consolidation (belt length honesty)** — the conversion factors in `belt_lengths.dart` and the UI are framed as the documented ISO 4184:2025 / DIN 7753 / cited-manufacturer-table convention factors for the compiled profiles — not universal law and not a guarantee of any particular belt's construction. No approximate manufacturer-dependent relationships are presented as universally exact.
- No flutter/dart/test/build_runner run here — all corrections are code-read-level verified only; see the report.

## Test counts

- Baseline (Phase 01, do not weaken): 404 passing / 0 failing at batch-5 baseline;
  338 `test(`/`testWidgets(` call sites counted in `app/test` at Phase 02 start.
- Phase 02 additions (written, NEVER executed in this workspace):
  - `test/core/units/` — 6 files, 80 tests, 138 expects.
  - `test/features/catalog/catalog_bundle_test.dart` — 14 tests, 49 expects
    (production bundle parse, provenance, fixture gate, designationKey, rejections).
  - `test/features/identify/matchers_test.dart` — 18 tests, 56 expects
    (fixture 20×47×14 → 6204 set, suffix semantics, TPI conversion, hard
    standard boundaries, seal profiles, belt no-conversion, ranking).
  - `test/features/identify/identify_flow_test.dart` — 5 widget tests, 30 expects
    (dashboard counts, fixture → matches, honest no-match, validation gating).
  - `test/features/backup/backup_v2_format_test.dart` — 14 tests, 27 expects
    (round-trip, v1 compatibility, section validation).
  - `test/data/catalog_repository_test.dart` — 6 tests, 26 expects (idempotent
    import, keyed lookup, tolerance bands, bounded search, parts entries).
  - `test/data/backup_restore_sections_test.dart` — 4 tests, 26 expects
    (favourites round-trip, v1 keeps favourites, recovery, malformed refusal).
  - Migrations: `backup_format_test` (2 version assertions moved to v2),
    `library_screen_test` (Phase 02 strings + in-memory DB harness, +1 test).
- Worktree totals after Phase 02: **43 test files, 480 `test(`/`testWidgets(`
  declarations (338 baseline + 142 new), 1203 `expect(` call sites.**
  Expected total for the owner's run: 480 — not verified here (tests never executed).

## Milestones / lineage

- Phase 01 accepted at `890de093b734bf254d877a192d78204ac6b8a5dd`.
- Phase 02 starts from local main `320f375` (== origin/main `890de09` task files).

## Stage 5–9 completion notes (for resume)

- **Router**: identify routes inside the ShellRoute (`/identify` + bearings/
  fasteners(+reference)/seals/belts/fittings/scan/results/compare/part/:id);
  `/find-part` is an in-shell alias of `/identify`; Tools `part-identifier`
  opens IdentifyScreen.
- **Backup v2**: formatVersion 2 / schema 3 written; v1 (schema 2) still accepted
  with NULL sections → restore leaves favourites untouched; sections validated
  (duplicate ids/associations, family CHECK, snapshot JSON object, manifest
  counts). `BackupSavedPart.manufacturer` is optional and unused on export —
  `saved_parts` has no manufacturer column; the manufacturer lives inside
  `specSnapshotJson`.
- **Search**: `partsSearchProvider` → bounded SQL LIKE (designation/description/
  family/subtype words, 30 rows) → SearchEntry(routeName `identifyPart`).
- **Library**: parts row → Identify (real counts from bundle), saved row →
  live list with note/delete/snapshot; materials/models remain honest-empty.
- **Project detail**: m59 Parts section (view/open/remove association; detach
  never deletes the saved reference).
- **Fixes made during source inspection (do not regress)**: `Length` arithmetic
  constructors are `const` (factory → const) so tolerance presets/range bounds
  compile as const; `formatTolerance` already includes ± (no double sign);
  `SavedParts` column is `specSnapshotJson` (not `snapshotJson`) and has no
  manufacturer column; `savedPartsListProvider` is NOT a family provider;
  `CandidateCard.onChanged` lambda closure; identify_types if-case list
  elements use `if (expr case pattern) element`; bearing action label is
  "Find Matches"; dashboard family labels are the PartFamily.label strings
  ('Fasteners & threads', 'Seals & O-rings').

## Open blockers to report (Phase 10)

- B-CAT-1: no named technical reviewer — release blocker for catalogue sign-off (§18).
- B-CAT-2: catalogue families beyond the validated set (angular-contact, spherical,
  needle, thrust initially) stay unavailable until standards-verified records exist.
- B-OCR-1: on-device OCR not integrated — dependency/model/permission impact cannot be
  established in an implementation-only environment; manual flow provided.
