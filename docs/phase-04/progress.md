# Phase 04 — Fabrication Studio · progress ledger

**Authorization:** entire Phase 04, implementation-only, accelerated strategy.
**Checkpoint at start:** origin/main `de02fa9cbab966c04ce8f43f3226cec1493251ae` (verified).

## Ground rules (never violate)

- No `flutter analyze` / `dart analyze` / `flutter test` / `dart test` /
  `build_runner` / APK-AAB / `flutter run` / Gradle / emulators / screenshots /
  CI. Tests are WRITTEN, never executed.
- No fabricated generated Drift source; `app_database.g.dart` stays owner-run.
- No new dependencies without need; vector math is hand-rolled (zero deps).
- Preserve Phase 00–03 work, tokens, Manrope, approved artwork, minSdk 24,
  R8, file_picker 13.6.3, offline-first, no INTERNET permission.
- Stage only authorized files; never `.git-credentials`, `.ci_home/`, `.sdkx/`,
  `uploads/`, `phase-0*-report.md`, caches. Push by explicit sha, no force-push.
- One consolidated completion report at the end. Do not start Phase 05.

## Stage ledger (append as stages complete)

- [x] S1 Inspection: PRD/design docs, screen specs m40–m47 + F01–F08,
      assets (fabrication-tools.webp, hero-fabricate, reducer thumbs,
      11-3d-viewer.webp reference), export architecture (file_picker saveFile),
      Home 'fabricate' route (placeholder → will open studio), pubspec (no pdf
      or share deps → hand-rolled DXF/PDF writers).
- [x] S2 Geometry primitives + tolerances + validation ops
- [x] S3 Pattern DTO (versioned, JSON round-trip)
- [x] S4 Cylinder + concentric cone engines (fixtures python-verified)
- [x] S5 Segmented elbow + eccentric reducer engines (F03 decision line below corrected — see superseded note)
- [x] S6 Hopper + square-to-round engines (square-to-round ships as an honest refusal engine — see decisions)
- [x] S7 T-branch + flange engines
- [x] F08 tests + family registry (family_spec.dart) + editor controller (undo/redo ≤20, stale tracking) + m41 shell + m47 state widgets
- [x] S9 m40 grid + m42 2D canvas (pan/zoom/fit) + m43 3D orbit
- [x] S10 Allowance architecture (m44 sheet: family-applicable only, kerf metadata, bend hidden)
- [x] S11 Materials + BOM (m45 from Pattern DTO; Optimize cuts disabled with Phase 05 notice)
- [x] S12 DXF (AC1015, mm, layers) + PDF 1.4 (ruler, tiling) + m46 export screen + mfamily-drawing
- [x] S13 Saved designs repository (CRUD, project link) + editor undo/redo
- [x] S14 Search entries + Phase 05 handoff contract (`pattern-dto-handoff.md`; "Optimize cuts" disabled notice in m45)
- [x] S15 DB schema v5 (+ @DriftDatabase annotation repaired to include the Phase 03 tables) + migration test + backup format v4 (fabricationDesigns, caps, dangling-project reject) + v4 format tests
- [ ] S16 Comprehensive regression tests
- [ ] S17 Source-consistency review (imports/constructors/tokens)
- [ ] S18 Commit + push + consolidated report + ledger update

## Completion ledgers

- Deferred operations (saved-design create/save/reopen/edit/duplicate/
  rename/delete/project-association UI wiring): see
  `completion-ledger.md` → Deferred completion ledger.
- Cumulative limitations (F06 refusal, widget tests, share, approved
  design fidelity, never-run status, export bounds): see
  `completion-ledger.md` → Cumulative limitations.

## Key decisions (record as made)

- `/fabricate` (Home card) builds the same `FabricationStudioScreen` as
  `/tools/fabrication-studio`; sub-routes live under the tools path.
- F04 eccentric: concentric → analytic cone sector; offset → triangulated
  unfolding (closure error + self-intersection disclosed as approximation).
- F06 square-to-round (superseded at S6/S7 — do not retry): the fixed-square
  cap and both fan and flexible-strip unfolds were rejected on evidence
  (fan Heron 0.41144024561819104 vs outline shoelace 0.0801; strips
  self-intersect at every height). The shipped engine validates inputs then
  REFUSES with a capability reason; the3-D mesh and exact surface area remain.
  No flat pattern is fabricated for this family in this build (PRD: no
  unsupported geometry).
- F03 elbow (corrected at S5 — the earlier 'three distinct profiles'
  wording was superseded): one congruent mitered piece repeated N times about
  the bend centre; s(θ)=tanδ(Rc+Rn·cosθ), γ=β/N; end faces are planes normal
  to each segment axis; refusals Rc≤Rn and γ≥90°.
- Kerf: stored as DTO metadata only, never applied to Phase 04 contours
  (`kerfApplied=false`) so Phase 05 cannot double-compensate.
- Bend radius / K-factor: not applicable to any of the eight cut-and-weld
  families → hidden with an explicit "not applicable" note (family-aware).
- Missing per-family decorative artwork (Asset Manifest: "8 accurate family
  renders pending") → data-bound technical diagrams; documented in report.
- Family ids = allowance_rules keys: cylinder/cone/elbow/eccentric/hopper/
  squareRound/tbranch/flange (F06 was 'square-round', corrected).
- Thickness + quantity + material are ONE shared input set in the m41 shell
  for all eight families (canonical['t']=thicknessM); F01 seam stays a form
  field, F02–F04 seam comes from m44.
- F07 stub convention: height = saddle extent + one neutral main radius
  (the spec has no branch-length field; documented in engine dartdoc).
- F08 thickness affects mass only — the flange is a flat plate at full size
  (no mid-surface development).
- Backup v4: fabricationDesigns section, inputsJson ≤64 KB, patternJson
  ≤4 MB, name ≤80, dangling projectId → reject; v≤3 files leave current
  designs untouched (null section).
