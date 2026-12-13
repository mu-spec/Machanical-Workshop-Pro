# Operating Rules — Mechanical Workshop Pro

Locked owner instructions for this project. These override the PRD's default
"required work sequence" wherever they conflict (notably: no builds, no analyze,
no test runs, no emulators inside the Arena workspace).

Status: recorded 2026-12-12, awaiting Phase 00 approval to begin.

---

## 1. Project shape
- App: Mechanical Workshop Pro — Flutter + Dart, Android.
- Delivery: one phase at a time, phase order 00 → 10 as defined in `docs/product/PRD.md`.
- Owner performs all building, running and testing on a local Windows PC.

## 2. Current task
Phase 00 — Premium Design Research and Approval **only**.
Presented for approval. No implementation started.

## 3. Non-negotiable technical constraints
- Minimum Android: **7.0 (API 24)** → `minSdk 24`.
- **ARM64-only** (`arm64-v8a`) — no ARMv7/armeabi build.
- **Offline-first**: no mandatory login, no cloud, no remote calculation.
- Super-premium UI/UX with researched design; **no generic Flutter/Material template look**.
- Consistent icon family (Phosphor per PRD), high-quality mechanical imagery, strong typography.
- Clean, spacious, organized screens; minimal text; no unnecessary complexity.
- All functional and technical requirements of the attached PRD apply.

## 4. Execution rules — every phase, without exception
Do NOT:
1. Build APK or AAB files.
2. Run `flutter analyze`.
3. Run `flutter test`.
4. Launch emulators or run the application.
5. Perform testing inside the Arena workspace.
6. Create ZIP files.
7. Start a subsequent phase without explicit owner approval.
8. Implement anything outside the assigned phase.
9. Invent catalog data, formulas, standards, model numbers or assets.

Allowed:
- Writing test files and fixtures (never executing them).
- Writing docs, tokens, specs, prototypes, assets.
- `dart format` — only if the owner asks.

## 5. Reporting requirement (end of every phase)
A detailed report containing:
- Work completed.
- Files created or modified.
- Implementation decisions.
- Pending requirements.
- Known limitations.

Never state or imply that untested functionality has been verified.
Then stop and wait for approval.

## 6. Phase 00 specific deliverables (from PRD + owner)
- Design research / reference board (Carbon, Phosphor, Onshape, premium industrial tools),
  documenting borrowed *principles*, not copied UI; licenses verified.
- **Three genuinely different premium design concepts.**
- Proposed design system: exact color tokens, typography scale, spacing, iconography,
  imagery/art direction, elevation.
- High-fidelity screens for: **Home, Tools, Bearing Finder, Fabrication, Cut Plan, Project**
  (plus Result and 3D editor per PRD screen standards).
- **6 original render samples** (mechanical hero imagery).
- Product ID, Android support, asset budget, database sources.
- Screen inventory + technical validation matrix.
- Technical architecture per PRD §06.
- Blockers list: unresolved data licensing and formula sources.
- Decisions recorded under `docs/design/` and `docs/product/`.

Phase 00 acceptance gate reminders:
- Home shows **no more than three** main task cards.
- Diagnostics card hidden until approved; Cut Optimizer may take the third card in early builds.
- 320dp layout and accessibility demonstrated.

## 7. Deferred decisions needing owner input
- Package ID / brand name.
- Arch/ABI signed off as ARM64-only (owner instruction) — recorded; PRD asked to confirm.
- Pricing model, supported countries, launch languages.
- Catalog licensing sources; external engineering reviewer.
- Initial 3D model count; export engine; optional cloud.

---

## 8. AMENDMENT — 2026-12-12 (Phase 00 finalisation)

These rules supersede any conflicting earlier statement in this file or in the PRD.

### 8.1 Visual authority
- The **only** approved visual source of truth is the owner-supplied reference set
  `uploads/Mechanical Workshop Pro UI Showcase.png`, documented in
  `docs/design/approved_visual_references.md`.
- Concepts A, B and C remain **rejected**. Their tokens, palette, typography and layouts must not
  be implemented. They are archived research only.
- The design system is **white and precision blue**, deep-navy headings, Manrope, Material Symbols
  Rounded. Nothing outside `docs/design/tokens.md` may appear in a screen.
- No redesign, simplification or "improvement" of the reference is permitted. Visual approval is
  the owner's alone.

### 8.2 Asset authority
- A graphical asset may be used in a screen only if it appears in
  `docs/design/asset_manifest.csv` with a licence recorded.
- An asset missing from that file, or marked `production_ready = NO`, may be used **only** as a
  labelled temporary asset, flagged in code and in the phase report.
- Never substitute an inferior graphic to complete a screen. Report the gap.

### 8.3 Documentation duty, every phase
Every completion report must state, per screen: reference used, screen implemented, visual
differences, reasons, missing assets, temporary assets, responsive decisions, remaining limits.

### 8.4 Prohibited claims
- No claim of pixel-perfect fidelity — the Arena workspace cannot render Flutter.
- No claim that an asset is production-ready without documented rights and owner review.
- No claim that untested code has passed verification.

### 8.5 Phase discipline (unchanged, restated)
No APK/AAB · no `flutter build` · no `flutter run` · no emulator · no `flutter analyze` ·
no `flutter test` · no automated/golden/integration/device tests · no runtime verification ·
no ZIP files · no starting a phase without explicit approval · manual source review permitted.

## 9. Phase 00 finalisation scope (this assignment)
Research · asset sourcing · licence verification · reference mapping · token extraction ·
component specs · asset inventory · engineering-illustration requirements · responsive rules ·
architecture preservation · documentation update · blockers · Phase 01 plan.
**No production Flutter code.**

---

## Asset rule — always inspect the existing library first

**Standing instruction from the owner (Phase 01, Batch 2):**

> Always inspect our entire existing design and asset library before proposing or
> generating replacement artwork. Do not redesign assets unnecessarily.

This follows a concrete failure: six rounds of hand-drawn SVG tiles were produced while
the repository already contained suitable photorealistic renders in
`docs/final-design/asset-production/`. The library was never enumerated first.

**Required order of work for any visual asset:**

1. Enumerate **every** image under `docs/final-design/` — all of `assets/`,
   `asset-production/`, `asset-preparation/`, `asset-completion/`, including
   `native-crops/` and `tile-256/`. A `find` for `*.png *.webp *.svg`, not a glance at
   filenames.
2. Read the register (`Asset_Production_Register.csv`, `Candidate_Manifest.csv`,
   `Asset_Audit.md`) for status, provenance and duplicates.
3. Confirm from the pixels what each file actually is. Filenames lie: `tool-fabrication
   .webp` is three stacked steel sheets, not a bracket.
4. Reuse if anything fits. Only if nothing does, propose new artwork — and say so
   explicitly, with what was checked and rejected.

The full inventory from the Batch 2 review is in `docs/final-design/tools-tiles/
selected-artwork.csv` and `docs/phase-01/batch-2-report.md`.
