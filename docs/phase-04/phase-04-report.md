# Phase 04 — Fabrication Studio: consolidated report

Status: **authoring complete for the reviewed scope; never-run** (no
`analyze`, `test` or `build` was executed in this workspace — the owner
runs those). Every Dart file passes the session's syntax/import verifier
(`p4verify`); semantic gaps found along the way were fixed at the source
and are listed below.

## What shipped

### Domain — geometry and DTO
- `geometry/` — `vec`, `geom_types` (Contour2/GeomArc/BBox2/PatternPiece),
  `geom_ops`, `geom_tolerance` (kGeomLinearEps 1e-9 … kMaxUndoDepth 20).
- `pattern/pattern_dto.dart` — versioned Pattern DTO with JSON round-trip:
  `PatternDesign` (canonicalDims, material snapshot, allowances,
  validation, approximation, references, fingerprint),
  `GenerationOutcome` (design | refusalReason | issues),
  `ValidationIssue`, `AllowanceSet` (`kerfApplied` hard-false), piece
  metrics computed analytically in `buildPiece`.

### Domain — the eight engines (`domain/families/`)
| Id | Engine | Basis |
|---|---|---|
| cylinder | F01 | exact rectangle, W=π(D−t)+seam once |
| cone | F02 | exact concentric sector, δ=(t/2)·S/H neutral |
| elbow | F03 | congruent mitered pieces, s(θ)=tanδ(Rc+Rn·cosθ) |
| eccentric | F04 | analytic sector when concentric/equal; triangulated unfold otherwise (disclosed) |
| hopper | F05 | four exact trapezoids |
| squareRound | F06 | **validated inputs → honest refusal** (no flat pattern in this build; 3-D mesh + exact surface area remain) |
| tbranch | F07 | neutral-radius saddle development; refuses sinα≈0 and unreachable offsets |
| flange | F08 | exact circles (CIRCLE/ARC entities), bolt-circle ligament checks; thickness = mass only |

All engines: `implements FabricationEngine` (`familyId/engineId/
engineVersion`, `generate`, `buildMesh`), SI-only canonical, refusal via
`GenerationOutcome.refuse(reason, issues:[badField…])`.

**F06 evidence (why refusal):** a fixed square cap cannot bound a
developed surface (0.16 m² cap vs true 0.41144024561819104 m²); fan
unfold shoelace 0.0801 vs Heron 0.4114 (overlap/curl); flexible-strip
variants self-intersect at every height. No flat unfold is offered.

### Application
- `fabrication_editor_controller.dart` — live generation, raw-text fields,
  mm/in ↔ SI conversion (angles in degrees), F01 seam form field,
  **bounded undo/redo (20 committed snapshots, never per keystroke)**,
  stale tracking via `inputFingerprint` (parse failures keep the last
  pattern and mark it stale).
- `bom_builder.dart` — net areas from the same DTO as exports; theoretical
  mass; no bounding-box, nesting or quoting claims.
- `export_service.dart` — DXF/PDF bytes through `FilePicker.saveFile`.

### Presentation (m40–m47 + mfamily-drawing)
- m40 family grid (real routes; square-to-round tile flagged "Pattern
  pending"), m41 shared editor (fields, stock, material, Generate,
  honest state banners, step chips), m42 2D canvas (pan/zoom/fit +
  honest footer), m43 3D orbit (painter's algorithm over `buildMesh`),
  m44 allowance sheet (family-applicable only; kerf metadata; bend
  hidden with note), m45 BOM (Optimize cuts disabled with Phase 05
  notice), m46 export (blocked when stale/invalid; share omitted),
  m47/nonDevelopable/refusal/stale banners, mfamily-drawing.
- Routes under `/tools/fabrication-studio` (`f/:familyId` +
  preview/preview3d/details/bom/export/drawing); `/fabricate` now
  redirects to the studio (placeholder screen removed).

### Export writers (no packages)
- `dxf_writer.dart` — ASCII AC1015, `$INSUNITS=4` (mm), layers CUT/BEND/
  SEAM/CONSTRUCTION/DIMENSIONS; full circles as CIRCLE, partial arcs as
  ARC, polylines closed; dimensions as lines+TEXT.
- `pdf_writer.dart` — PDF 1.4, Helvetica, vector paths, explicit scale,
  100 mm calibration ruler per page, A4 tiling with 10 mm overlap and
  tile labels, title block with design id/engine/material/theoretical mass.

### Persistence
- DB **schema v4 → v5**: `fabrication_designs` (+2 indexes), additive
  migration, `replaceAllForRestore` section (null = keep-current),
  `readAllFabricationDesignsForBackup`, repository
  (`fabrication_repository.dart`, provider wired).
- **Fixed at the same time:** the `@DriftDatabase` annotation was missing
  the four Phase 03 tables (the migration referenced getters the
  annotation never declared) — they are now listed alongside
  `FabricationDesigns`. Owner must run `build_runner` once to regenerate
  `app_database.g.dart` (never committed by this workspace).
- Backup **format v4 / schema 5**: `fabricationDesigns` section,
  manifest count, caps (inputsJson ≤64 KB, patternJson ≤4 MB validated as
  JSON object with matching `familyId`, name ≤80), duplicate ids refused,
  **dangling projectId refused**, v≤3 files parse with the section null
  (restore leaves current designs untouched); re-sign path unchanged
  (strip → sha256 → reinsert).
- Search: `phase04SearchEntries()` (studio + 8 families) merged into
  global search `extraEntries`.

## Tests written (all never-run)
- Engines: `cylinder/cone/elbow/eccentric/hopper/square_round/tbranch/
  flange_engine_test.dart` — hard-coded python-verified fixtures,
  refusals, seam/kerf rules, mesh bounds.
- `fabrication_editor_controller_test.dart` — live generation, stale
  tracking, bounded undo (20), unit switching, F01 seam.
- `fabrication_migration_test.dart` — raw SQL v4 fixture → real upgrade:
  rows byte-identical, user_version 5, new table CRUD, idempotent reopen.
- `backup_v4_format_test.dart` — round trip, checksum tamper, caps,
  duplicate id, dangling project, familyId mismatch, count mismatch,
  v3-downgrade keeps section null.
- Existing backup tests updated where they hard-coded the *current*
  version (3/4 → 4/5, future-version refusal 4 → 5).

## Verification honesty
- `p4verify` (syntax + `package:mwp_workshop/` import resolution) passes
  on every file written this session; it does **not** check named
  parameters or semantics — parameter mismatches found by reading the
  sources (AllowanceSet, AppTypography/AppColors names, Contour2.sample,
  DropdownButtonFormField.value, etc.) were corrected individually.
- No compilation, no widget render, no CAD/print verification is claimed.
- Standing never-run and never-stage sets unchanged; no commit was made.

## Finalization addendum (delivery pass)

- **DXF arcs** are now normalised: clockwise (negative-sweep) arcs emit
  swapped endpoints and both angles are reduced into [0, 360), so every
  reader draws the CCW arc the DTO describes.
- **PDF tiling edges**: scale clamped to a printable band (1:100…100:1,
  non-finite → 1:1), non-finite/degenerate extents become an empty
  drawing area, last-tile remainders clamped ≥ 0, and a sheet set over
  1000 tiles fails with an explicit "choose a smaller scale" message
  surfaced by the export service instead of an uncaught error.
- **Phase 05 handoff** written: `pattern-dto-handoff.md` (DTO shape,
  identity/fidelity/honesty rules, what is deliberately not handed over).
- **Saved-design operations audited** and **cumulative limitations
  recorded** in `completion-ledger.md` (deferred: all eight UI wirings +
  the missing `duplicate()`; data layer confirmed for seven of eight).
- Ledgers and this addendum ship in the Phase 04 delivery commit.

## Known gaps / next steps (S16, S17, S18)
- Owner: `dart run build_runner build` (regenerate `app_database.g.dart`),
  then `flutter analyze` + `flutter test`; fix anything the compiler
  reports that this workspace could not see.
- Widget/pump tests for m40–m46 not written (controller/engine/format
  coverage only) — S16.
- Phase 05 handoff: the DTO contract (fingerprint, canonicalDims,
  validation, material snapshot) is the handoff; the disabled
  "Optimize cuts" notice is the user-facing statement — the written
  handoff note (S14) is still due.
- DXF `ARC` end-angle >360° normalization and PDF edge-case tiling
  (single-tile patterns) are candidates for the S17 source review.
