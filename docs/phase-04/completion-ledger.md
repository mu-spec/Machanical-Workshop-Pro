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
