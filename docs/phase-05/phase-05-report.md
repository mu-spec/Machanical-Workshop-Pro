# Phase 05 report — Cutting Optimizer

Date: 2026-12-12 · Branch: `main` · Never-run: no analyze/test/build/CI
was executed in this workspace; all tests are written, not run.

## What shipped

### Domain (`app/lib/features/cutting/domain/`)
- `cut_types.dart` — job input, specs, placements, offcuts, cut steps,
  unplaced entries, `PlanMetrics`, `CutPlanResult` with JSON round-trip;
  conservation tolerance 1e-6; solver caps (20 000 expanded pieces,
  4 000 opened stocks); `CutStep` orientation `'x'` (1D) / `'v'|'h'` (2D).
- `solver1d.dart` — genuine deterministic solver: multi stock/piece
  lengths + quantities, kerf after every cut, end trim, min-offcut
  split (reusable offcut vs sliver waste), strategies `ffd`/`bfd`/`nf`,
  smallest-stock-first opening, stop-checks, refusal on caps.
  Offcut credit = remaining USABLE length (trailing trim band not
  credited — conservative, documented).
- `solver2d.dart` — multi sheets, rotation, grain rule (grain-marked
  stock never rotates a grain-sensitive part), trim, guillotine
  corner-split allocator with recorded `v` then `h` cuts (a valid
  physical sequence), strategies `guillotine-bssf`/`guillotine-baf`,
  kerf bands consumed inside part blocks, remainders → offcut or waste.
- `plan_validator.dart` — independent checks: quantities, containment,
  pairwise kerf separation, rotation/grain, offcut sanity, guillotine
  sequence simulation (panel splitting), conservation, denominators.
- `csv_io.dart` — hand-rolled CSV (no package): documented templates,
  exact headers, mm/in declaration, row errors with line numbers,
  bounded (256 KB / 2000 rows), preview-then-apply; export writer.
- `cut_pdf_writer.dart` — single Letter page from real coordinates:
  stats, real-proportion layout, cut sequence, piece/unplaced lists,
  assumptions; ASCII-safe literal strings, hand-assembled xref.

### Application (`app/lib/features/cutting/application/`)
- `cut_setup_controller.dart` — m48 state, stable piece/stock row ids,
  field validation, CSV preview/apply, `presetBlankJob` handoff.
- `cut_runner.dart` — one isolate per run: progress port, cooperative
  cancel, run-id stale guard, 60 s watchdog, in-isolate validation.
- `cut_session.dart` — session state, stale flag after setup edits,
  reopen (original payload + re-validation), `adopt` for compare.
- `stock_service.dart` — atomic op-id mutations (receive/reserve/
  release/consume/reverse), unique `stock_movements.id` insert-first
  probe, offcut creation only from consumed geometry.
- `plan_service.dart` — save/list/reopen (exact stored result), accept
  (one transaction, deterministic `accept:` ids, offcuts, status flip),
  reverse (compensating `reverse:` ids + offcut cleanup), refusal of
  cross-plan double acceptance.

### Presentation (`app/lib/features/cutting/presentation/`)
- `cut_home_screen.dart` — module landing + saved jobs with reopen.
- `cut_setup_screen.dart` — m48 + mcut-pieces + CSV panel + Optimize.
- `cut_plan_screen.dart` — **m50 exact composition**: title/subtitle
  ("Optimize material usage and reduce waste"), three stat cards,
  real-proportion layout panel (parts `#BCDBFD` + blue border + bold
  labels, amber selection, dashed offcuts, kerf marks), piece list with
  letter chips, Export PDF + Save Plan, honest incomplete banner.
- `one_dimensional_screen.dart` — m49 (same honesty rules).
- `compare_plans_screen.dart` — m52 A/B with Choose plan.
- `cut_stock_screen.dart` — m51 with available/reserved and explicit
  actions + movement log.
- `widgets/solver_layout_painter.dart` — zoom/pan/fit painters over
  solver coordinates only; `widgets/minfeasible_view.dart` — every
  piece listed + Edit setup, never claims pieces fit.
- `cut_results_router.dart` — one `run` route picks m49/m50 by mode.

### Integration
- Router: module switch case `cutting-optimizer` → `CutHomeScreen`;
  four child routes (setup/run/compare/stock) + `AppRoutes` constants.
- `tool_module.dart` availability text rewritten (the stale "no
  solver exists" claim is gone).
- Project detail: "Not in this version" card replaced by the Work card
  (designs count, per-job cut-plan rows with reopen, em dashes when
  absent; quotes/estimates honestly still unavailable).
- Fabrication gap closed: Saved designs list with open/duplicate/
  rename/delete through `FabricationRepository` (which now has UI
  callers), editor Save + `?design=` reopen (historical geometry
  restored verbatim, revision bumps on the same id), m45 "Optimize
  cuts" handoff with rectangular-blank gating (irregular and
  square-to-round refused with reasons).
- `CutJobs.projectId` + `?project=` setup query + `watchJobsForProject`
  = the Phase 06 project/BOM handoff.

### Data / backup
- Schema 5 → 6: `stock_items`, `stock_movements`, `cut_jobs`,
  `cut_plans` (additive; all four in the annotation; `if (from < 6)`
  creates them). `.g.dart` stale — owner regenerates.
- Backup format 4 → 5 (schema 6): four sections + manifest counts,
  keep-current for v1…v4, dangling-link/id/manifest refusals,
  `invalidCutRecord` + `duplicateCutId` codes; repository export/restore
  wired both directions; `replaceAllForRestore` gained the four lists.

## Tests (written, never run)
- `solver1d_test.dart` — hand-computed conservation fixtures, trim,
  oversized refusal, untouched-stock ratios, currency gating,
  strategy determinism, cancel.
- `solver2d_test.dart` — known 2D balance with kerf, quantity
  conservation, untouched sheets, grain/rotation refusals, validator
  independence (overlap + trim corruption rejected), guillotine cut
  sequence, strategy determinism, cancel.
- `csv_io_test.dart` — template parsing, unit conversion, column/row
  errors with line numbers, size cap, export contents.
- `backup_v5_format_test.dart` — round trip, checksum tamper,
  dangling/duplicate/count refusals, v4 keep-current and v4 refusals.
- `cutting_migration_test.dart` — real 5→6 upgrade, row survival,
  op-id uniqueness, restore null→keep-current vs wholesale replace.
- `stock_service_test.dart` — idempotent ops, no double deduction,
  accept consumes once + offcuts only on accept, reversal restores,
  incomplete plans never accepted.
- Updated: `backup_v4_format_test.dart` (pins the v4 read path by
  downgrading the current build), `fabrication_migration_test.dart`
  (4→6, version assertions).

## Verification performed
- `p4verify.py` (syntax/import scan) after every Dart write — all
  clean.
- Focused source-consistency greps (routes, annotation, availability
  text, never-stage set) and `git diff --check` before commit.

## Known limitations (also in the cumulative ledger)
See `docs/phase-04/completion-ledger.md` → "Phase 05 addendum" for the
full per-operation wiring table and the 12 numbered limitations
(solver honesty, validation independence, stale guards, stock
discipline, conservation formulas, units, g.dart, backup v5, CSV,
exports, painter-only layouts, never-run status).
