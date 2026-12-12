# QA — Phase 00

**Phase:** 00 — Research & Design Approval
**Date:** 12 December 2026
**Status:** Complete, awaiting owner approval

---

## Execution rules observed

| Rule | Status |
|---|---|
| No APK/AAB built | ✅ none built |
| No `flutter analyze` | ✅ not run |
| No `flutter test` | ✅ not run |
| No emulator / app launch | ✅ none |
| No testing inside the Arena workspace | ✅ none performed |
| No ZIP files created | ✅ none |
| No subsequent phase started | ✅ Phase 01 not begun |
| No test files executed | ✅ n/a — no test files written this phase |

---

## What was produced

| Deliverable | Location | Verified how |
|---|---|---|
| Master PRD (verbatim, source of truth) | `docs/product/PRD.md` | read back |
| Operating rules | `docs/product/operating-rules.md` | read back |
| Design review document (3 concepts, 7 screens, tokens, assets, architecture) | `docs/design/previews/phase-00-design-review.html` | rendered image and data URIs checked |
| Design tokens | `docs/design/tokens.md` | — |
| Design decisions log | `docs/design/design_decisions.md` | — |
| Screen inventory (62 screens, 5 archetypes) | `docs/design/screen_inventory.md` | — |
| Asset manifest | `docs/design/asset_manifest.csv` | — |
| Architecture contract | `docs/architecture/architecture.md` | — |
| Six render samples | `docs/design/renders/01–06.png` | visually inspected, consistent |
| Contact sheet | `docs/design/renders/_contact_sheet.png` | — |

---

## Verification actually performed

Honest list — this is everything, and it is only what could be done without building or running the app:

1. **Renders visually inspected.** All six opened and reviewed; consistent lighting, ground, camera and palette confirmed on a contact sheet.
2. **Render dimensions checked.** 1536×1024 each — meets the 1600px-master guidance after upscale, or should be re-rendered at master size before production. Logged as a limitation.
3. **Encoded asset weights measured.** 35–62 KB at review size, 8–15 KB thumbnails. Inside the 80–200 KB production budget at review resolution.
4. **HTML prototype data URIs verified.** Zero unreplaced placeholders; file size 533 KB; images resolve from inline base64, so the preview works with no network.
5. **Font and icon licences checked against published terms** (OFL 1.1 for IBM Plex, MIT for Phosphor).
6. **Play requirements checked for December 2026** — target API 36 mandatory since 31 Aug 2026; 16 KB page size required from 1 Feb 2027.

## Verification NOT performed

- No Flutter project exists, so nothing was compiled, analysed, linted, formatted or tested.
- No screen has been device-tested; no golden test, no 320dp render, no 200% text-scale check on a real engine.
- Contrast ratios were computed from hex values by hand, not measured with a colour-contrast tool.
- No APK, AAB, DXF, PDF or SQLite file was produced.

---

## Phase 00 acceptance gate

| Gate requirement (PRD) | Status |
|---|---|
| Reference board from Carbon, Phosphor, Onshape, premium industrial tools | ✅ §01 of review doc, principles-not-copies |
| Document borrowed principles, not copied UI | ✅ table with explicit "what we do not copy" column |
| Verify asset and font licences | ✅ OFL 1.1 + MIT verified; production imagery rights = blocker |
| Visual direction delivered | ✅ three concepts, one recommended |
| Exact colour tokens | ✅ `docs/design/tokens.md` §1 |
| Typography | ✅ ramp with sizes, weights, tracking, tnum rule |
| Icon family | ✅ Phosphor + 10 original pictograms specified |
| Six render samples | ✅ delivered as direction samples (not production-licensed) |
| Navigation defined | ✅ four destinations + settings-in-header |
| High-fidelity Home | ✅ |
| High-fidelity Tools | ✅ concept B render + archetype spec (A variant specified) |
| High-fidelity Bearing Finder | ✅ input + result |
| High-fidelity Fabrication | ✅ |
| High-fidelity Cut Plan | ✅ |
| High-fidelity Project | ✅ |
| Product ID defined | ⚠ proposed `com.mwp.workshop` — needs owner confirmation |
| Android support defined | ✅ minSdk 24 / target 36 / arm64-only recorded with consequence |
| Asset budget defined | ✅ per-bucket table, ≤45 MB base, ≤90 MB with 3D pack |
| Database sources defined | ❌ blocked — no licensed catalog source yet |
| Screen inventory | ✅ 62 screens |
| Technical validation matrix | ✅ 12-row matrix |
| Home ≤ 3 main task cards | ✅ hero + 2 secondaries |
| Accessibility + 320dp demonstrated | ⚠ design-time assertions documented, not demonstrated on a device |
| Unresolved licensing/formula sources listed as blockers | ✅ 9-item blocker table |

**Gate result: design deliverables complete; three items remain owner decisions (B1, B2/B5) before Phase 02 data work can be scheduled.**

---

## Known limitations

1. Prototypes are HTML/SVG, not Flutter widgets. Phase 01 re-implements against the token file; pixel parity is not guaranteed until golden tests exist.
2. The six renders are AI-generated direction samples, not owner-created or licensed production assets.
3. Master renders are 1536px, marginally under the 1600px guidance in the PRD; re-render at master size before production use.
4. Contrast values are computed arithmetically, not tool-measured.
5. Nothing was run on Android 7.0-class hardware. API 24-specific behaviour (notification channels, permission prompts, file access) is unvalidated.
6. 16 KB page-size alignment is unverified — no dependency set is locked yet.
7. Tools screen is fully specified but rendered in Concept B only; the Concept A version exists as an archetype spec, to be drawn in Phase 01.
8. No formula registry exists — Phase 03 cannot start on formulas alone.
9. Screen count (62) is an estimate; canvas/viewer screens in Phases 08–09 may split further.


---

# PHASE 00 FINALISATION — 2026-12-12

**Trigger:** owner supplied and approved the high-fidelity visual reference
(`uploads/Mechanical Workshop Pro UI Showcase.png`) and instructed Phase 00 to be finalised.
**Assignment:** visual preparation and technical implementation plan only. No Phase 01.

## Completed in this assignment

| # | Task (per owner instruction §17) | Status | Evidence |
|---|---|---|---|
| 1 | Review attached approved visual references | ✅ | 13 screens cropped at 2×: `docs/design/references/crops/` |
| 2 | Deep visual design and asset research | ✅ | `tokens.md`, `asset_manifest.md`, licence searches (Poly Haven, ambientCG, Free Parts Library, GrabCAD, Sketchfab, CGTrader) |
| 3 | Identify licensed fonts and icon resources | ✅ | Manrope (OFL 1.1), Material Symbols Rounded (Apache 2.0), `material_symbols_icons` |
| 4 | Map references to the screen inventory | ✅ | `approved_visual_references.md` §4, `screen_inventory.md` coverage map |
| 5 | Identify missing screen references | ✅ | 13 covered · 4 partial · 45 not covered |
| 6 | Extract proposed visual design tokens | ✅ | `tokens.md` — sampled from the PNG |
| 7 | Define reusable premium Flutter components | ✅ | 24 components in `component_specifications.md` |
| 8 | Complete graphical asset inventory | ✅ | 58 rows in `asset_manifest.csv` |
| 9 | Identify assets needing external production | ✅ | `asset_production_requirements.md` |
| 10 | Engineering illustration requirements | ✅ | `approved_visual_references.md` §3, component C017/C018/C019 |
| 11 | Define responsive layout behaviour | ✅ | `component_specifications.md` §4, `tokens.md` §8 |
| 12 | Preserve approved architecture | ✅ | `architecture.md` unchanged; §13 additions only |
| 13 | Update Phase 00 documentation | ✅ | 9 files created, 5 updated, 1 archived |
| 14 | Identify blockers and approval decisions | ✅ | §"Decisions required" below |
| 15 | Prepare Phase 01 implementation plan | ✅ | `docs/planning/phase-01-plan.md` |

## Verification actually performed in this assignment

Only what is possible without building or running anything:

1. Reference image opened, measured (1536×1024), and split into 13 readable crops.
2. Colours **sampled pixel-by-pixel** from the reference; medians taken over regions to reduce
   antialias noise. Gradient stops read by scanning across a card at fixed y.
3. Font and icon licence terms **read from published licence pages** (OFL 1.1, Apache 2.0).
4. `material_symbols_icons` package **verified as actively maintained** on pub.dev (2026).
5. `asset_manifest.csv` parsed programmatically — 58 rows, 17 columns, no malformed entries.
6. HTML token sheet **rendered with inline base64 images** and checked for unreplaced placeholders.
7. Crop images visually reviewed at 2× to confirm the extracted behaviours.

## Verification NOT performed

- No Flutter project exists. Nothing compiled, analysed, linted or tested.
- No component built; no screen rendered on a device.
- Contrast ratios computed arithmetically, not tool-measured.
- 320dp / 200% text behaviour is a design assertion, not an observation.
- No asset downloaded, so no licence file is actually held on disk yet.
- 16 KB page-size alignment untested (no dependency set locked).

## Decisions required from the owner

| # | Decision | Default if silent |
|---|---|---|
| D1 | Approve exact hex values (sampled from a compressed PNG) | Values stay "proposed" |
| D2 | Manrope as typeface | Manrope adopted |
| D3 | Numerics: Option A (Manrope tabular) or B (+ JetBrains Mono) | A |
| D4 | Material Symbols Rounded as icon family | Adopted |
| D5 | Error-state colour pair (not in reference) | Proposed red pair |
| D6 | Light-only for Phase 01 (no dark reference) | Light only, Appearance row disabled |
| D7 | 45 screens without references — approve written proposals | Screens not implemented |
| D8 | Hero renders: supply now, or approve flagged placeholders | Placeholders, quality bar unmet |
| D9 | Package ID `com.mwp.workshop` | Not started |

## Remaining blockers

| ID | Blocker | Impact |
|---|---|---|
| B1 | No licensed bearing/fastener/seal/belt catalog | Phase 02 cannot ship |
| B2 | No named technical reviewer | No engineering module can be signed off |
| B3 | No production mechanical renders | Every premium screen falls short |
| B4 | No licensed GLB models | Phase 08 library unavailable |
| B5 | No logo mark / launcher icon | Cannot publish |
| B6 | 45 screens undrawn | Those screens cannot be implemented |
| B7 | Dark theme referenced in Settings but not designed | Feature must ship disabled |


---

# CORRECTIONS APPLIED — 2026-12-12 (owner review round 2)

| # | Correction requested | Status | Where |
|---|---|---|---|
| 1 | Reconcile 58 vs 62 asset count | ✅ | `reconciliation_2026-12-12.md` §1 — they were screen count vs manifest rows; prose was wrong |
| 2 | Correct mislabelled reference crops | ✅ | All 13 regenerated from detected phone bounds; `06-project.png` → `06-project-detail.png` |
| 3 | Map every reference to the correct screen | ✅ | `approved_visual_references.md` §1, §9; 1:1 verified |
| 4 | Distinguish sampled from derived colours | ✅ | `tokens.md` §0 provenance tags: 31 S · 9 D · 1 P/A |
| 5 | Typography corrections | ✅ | `tokens.md` §2.2 with before/after |
| 6 | Navigation corrections | ✅ | `tokens.md` §6, C013 replaced |
| 7 | Record all decisions | ✅ | `design_decisions.md` D1–D9 |
| 8 | Prioritised Phase 01 asset request | ✅ | `phase-01-asset-request.md` — 4 blocking assets |

## Verification claims — corrected
The earlier report said "2 assets production-ready". With F-01 (Manrope) approved it is **3**.
It also implied more verification than occurred. The precise position:

- Font files **not** downloaded, opened or rendered. Manrope approved by name and licence only.
- Icon font **not** installed. Rendering unverified.
- No screen rendered at any width.
- Contrast arithmetic only, not tool-measured.
- No build, analyse, test, emulator or device run.

## Still true
No APK · no AAB · no `flutter analyze` · no `flutter test` · no emulator · no runtime testing ·
no ZIP · Phase 01 not started · zero `.dart` files.
