# Phase 04 completion ledger (cumulative)

Two sections: **Deferred** — operations whose data layer exists but whose
wiring or feature work is deliberately postponed; **Cumulative
limitations** — everything this build does not do, recorded once and kept
up to date. Nothing here is hidden elsewhere: the screens state these
limits to the user too.

## Deferred completion ledger — saved designs

Audit of `fabrication_repository.dart` + `app_providers.dart` against the
eight required operations (finalization review, 2026-12-12):

| Operation | Data layer | UI / controller wiring | Status |
|---|---|---|---|
| Create | `save()` with a fresh id (insert-or-replace) | **missing** — m41 has no "Save design" action | **deferred** |
| Save | `save()` upserts, bumps `updatedAt` | **missing** — nothing calls the repository from `features/fabrication/` | **deferred** |
| Reopen | `byId(id)` + `watchList()` (Stream) | **missing** — no designs-list route, no load-into-editor path | **deferred** |
| Edit | editor holds live form state; persisted edit = `save()` with the same id | **missing** — save-after-edit unwired (same gap as Save) | **deferred** |
| Duplicate | **not implemented** — no `duplicate()` (copy row with new id + " copy" name) | missing | **deferred** |
| Rename | `rename(id, name)` (trims, bumps `updatedAt`) | **missing** — no rename UI | **deferred** |
| Delete | `delete(id)` | **missing** — no delete UI | **deferred** |
| Project association | `setProject(id, projectId?)` (+ restore-time dangling link is nulled) | **missing** — no attach/detach UI; project detail still shows its placeholder line | **deferred** |

Consequence: after this commit the schema, repository, provider, backup
round-trip and migration tests are all in place, but **no user-visible
flow saves or reopens a design yet** — designs live in the editor session
only. Wiring these eight operations (plus the missing `duplicate()`) is
the first item of the next delivery pass. Nothing else in the Phase 04
scope depends on them.

## Cumulative limitations

1. **Square-to-round flat pattern generation — not in this build.**
   `SquareRoundEngine` validates the inputs then refuses with a capability
   reason; the 3-D mesh and exact surface area (`surfaceAreaM2`) remain
   available. Evidence for the refusal (do not retry without new math):
   fixed-square cap 0.16 m² < true surface 0.41144024561819104 m²; fan
   unfold shoelace 0.0801 vs Heron 0.4114 (overlap/curl); flexible-strip
   variants self-intersect at every height. The m40 tile carries a
   "Pattern pending" chip and m47 states the refusal on the pattern
   surface.
2. **Missing widget tests.** Written and never-run: engine tests ×8,
   editor-controller test, backup v4 format test, v4→v5 migration test.
   **Not written:** pump/widget tests for m40–m46, the canvas, the 3-D
   viewport and the export screen (stage S16).
3. **Share functionality — omitted.** m46 offers Save DXF / Save PDF
   through the platform save-file picker only; the screen says share-sheet
   export is omitted rather than showing a dead button.
4. **Approved design fidelity.** The Asset Manifest's "8 accurate family
   renders pending" was never delivered; the m40 grid therefore draws
   data-bound technical glyphs (CustomPaint from each family's shape id)
   and m41/mfamily use live model geometry — no borrowed or invented
   artwork. All routes, screen specs (m40–m47), navigation order, theme
   tokens and the approved placeholder → real-screen transition for
   `/fabricate` follow the approved documents; the only visible addition
   is the F06 "Pattern pending" chip, which the refusal policy requires.
5. **Never-run status.** No `analyze`, `test`, `build_runner`, APK or CI
   was executed in this workspace. The owner must run
   `dart run build_runner build` once (the `@DriftDatabase` annotation now
   includes the four Phase 03 tables plus `FabricationDesigns`, so
   `app_database.g.dart` is stale by design) and then analyze/test. No
   compilation, print or CAD verification is claimed.
6. **PDF export bounds.** Scale is clamped to 1:100…100:1; a sheet set
   needing more than 1000 A4 tiles fails with an explicit message
   instead of emitting the file; tiles overlap 10 mm and repeat the
   ruler/scale. DXF arcs are emitted normalised to [0, 360) CCW.
7. **Allowance scope.** Kerf is metadata only (`kerfApplied` hard-false);
   bend/K-factor hidden as not applicable; seam folds in once and only
   for F01–F04 (F01 via form field, F02–F04 via m44). Joint allowance
   was dropped from the phase.
8. **Engine conventions carried forward:** F07 branch stub = saddle
   extent + one neutral main radius (spec has no length field); F08
   thickness affects mass only (flat plate, no mid-surface); F04
   triangulated unfold discloses its method and self-intersection results
   are nonDevelopable, never approximated.
9. **Cutting Optimizer handoff is data-only** — see
   `pattern-dto-handoff.md`. Phase 05 must not re-enter dimensions or
   apply kerf a second time; "Optimize cuts" stays disabled with the
   Phase 05 notice until that phase exists.

---

## Phase 05 addendum — Cutting Optimizer (2026-12-12)

Phase 05 delivered the Cutting Optimizer (m48–m52, mcut-pieces,
minfeasible) and closed the Phase 04 data-layer-only gap. This section
supersedes limitation 9 above ("Optimize cuts stays disabled"): the
handoff is live and gated as described below.

### Per-user-facing-operation wiring (every operation has real UI)

| Operation | Where it is wired |
|---|---|
| Cut job setup (m48) | `/tools/cutting-optimizer/setup` — mode, stock rows, kerf/trim/min-offcut, grain/rotation toggles, validation before Optimize |
| Piece rows (mcut-pieces) | Editable rows with stable ids inside setup; CSV import with documented template, line-numbered row errors and a preview that must be applied explicitly |
| 1D results (m49) | `/tools/cutting-optimizer/run` when mode=cut1d — stat bars from solver metrics, bar painter from placements, unplaced list, Save/Export/Accept |
| 2D results (m50) | Same route when mode=cut2d — approved composition (Used/Waste/Offcut cards, real-proportion layout panel, piece list, Export PDF + Save Plan), zoom/pan/fit |
| Compare (m52) | `/tools/cutting-optimizer/compare` — two strategies run off-thread, side-by-side Used/Waste/Unplaced/Offcuts, Choose plan installs the winner; infeasible candidates list missing pieces + constraints |
| Stock & offcuts (m51) | `/tools/cutting-optimizer/stock` — sheets/bars/offcuts with available vs reserved, explicit Reserve/Release/Consume/Reverse actions, movement log with operation ids |
| minfeasible | Inline refusal state in the results route — every requested piece listed + Edit setup; never claims pieces fit |
| Reopen saved plan | Cut home saved-jobs chips + project detail cut-plan rows → original payload restored and re-validated, never recomputed |
| Fabrication designs list/reopen/duplicate/rename/delete | Fabrication Studio "Saved designs" section (m40) through `FabricationRepository` (now has UI callers); reopen via `?design=` query on m41 |
| Editor Save | m41 Save action — inputs + stored pattern JSON + fingerprint; reopening a design bumps revision on the SAME id; historical geometry restored verbatim, staleness recomputed from fingerprints |
| m45 "Optimize cuts" | Export screen handoff — rectangular-blank test (gross area == bbox area per piece); irregular shapes and the square-to-round family are refused with the reason; accepted blanks preset the cut setup (nothing deducted) |
| Project detail cut plans | "Work" card: design count, per-job plan rows (tap = reopen original), em dashes when absent; quotes/estimates still honestly unavailable |
| Project/BOM handoff (Phase 06) | `CutJobs.projectId` column + `?project=` query on setup + `watchJobsForProject` — jobs stamp the project at save time |

### Phase 05 status and limitations

1. **Solver honesty.** Deterministic bounded heuristics only: 1D
   ffd/bfd/nf, 2D guillotine-BSSF/BAF corner-split allocator. Every
   layout is guillotine-feasible by construction; disabling the
   guillotine constraint relaxes validation only. No global-optimality
   claim anywhere in code or UI. Work caps (20 000 expanded pieces,
   4 000 opened stocks, 60 s isolate watchdog, stop-checks every 256
   units) bound every run; exceeding them is a refusal, not a guess.
2. **Independent validation.** `plan_validator.dart` shares no code
   with the solvers: containment, pairwise kerf separation, trim bands,
   rotation/grain rules, quantity conservation, guillotine sequence
   simulation, material conservation and metric denominators. Plans
   that fail are never shown as results.
3. **Off-main-thread execution.** One isolate per run with progress
   messages, cooperative cancel and run-id stale guards — a slow run
   can never overwrite a newer result; setup edits mark the shown
   result stale and block save/export-as-current.
4. **Stock discipline.** Optimization NEVER deducts stock: solving,
   comparing and even saving touch no stock row. Only accept (one
   transaction, deterministic `accept:<plan>:<spec>:<ordinal>` op ids,
   insert-first probe) consumes; reverse compensates with `reverse:`
   op ids; retries report `alreadyApplied`. Offcut rows exist only
   from inside the acceptance transaction (`offcut:<planId>:<n>` ids,
   deleted by reversal) — never from a candidate plan. Untouched
   stock never enters utilization/waste ratios; offcuts are inventory,
   never also waste.
5. **Conservation.** 1D: `bar = parts + kerf·k + 2·trim + (offcut|sliver)`
   per bar. 2D: `sheet = trim + Σ blocks + Σ remainders` with kerf
   bands consumed inside each part block (slivers narrower than kerf
   are absorbed, never left as strips). Both checked per plan with
   tolerance 1e-6; the reported `conservationError` is shown in the
   assumptions card.
6. **Units.** mm/in handled locally at parse time like Phase 04;
   solver internals are metres. The1D offcut credit is the remaining
   USABLE length — the trailing trim band is not credited (conservative).
7. **Database.** Schema 5 → 6, additive only: `stock_items`,
   `stock_movements`, `cut_jobs`, `cut_plans` (all four in the
   `@DriftDatabase` annotation). `app_database.g.dart` is stale by
   design — the owner runs `build_runner` once, then analyze/test.
8. **Backup v5.** Format 4 → 5 (schema 6): four new sections + counts,
   v1…v4 still parse with cutting sections null (keep-current),
   dangling links (plan→job, movement→stock/job, job/project→project),
   duplicate ids and lying manifests refused with new
   `invalidCutRecord`/`duplicateCutId` codes; v4 files carrying Phase
   05 sections are refused as hand-assembled.
9. **CSV.** Hand-rolled (no csv package): documented template with
   exact headers, unit declaration per file, ≤256 KB / ≤2000 rows,
   line-numbered errors, explicit preview→apply. Export CSV carries
   placements, offcuts, unplaced, metrics and the material list.
10. **Exports.** PDF built from the same coordinates the screen paints
    (ASCII-safe strings, single Letter page: stats, real-proportion
    layout, cut sequence, piece/unplaced lists, assumptions);
    CSV via `FilePicker.saveFile` — both reuse the Phase 04 file-picker
    path. Incomplete or stale plans cannot be exported.
11. **Layout images.** The m50 panel is a CustomPaint over solver
    geometry — never a decorative asset. Zoom/pan/fit are real
    transforms on that painter.
12. **Never-run status.** No analyze/test/build/Gradle/emulator/CI was
    executed. All tests in this phase are written, not run. No
    compilation, print or CAD verification is claimed.
