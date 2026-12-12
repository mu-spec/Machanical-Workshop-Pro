# Screen Inventory — Mechanical Workshop Pro

> **STATUS UPDATE — 2026-12-12.** The owner approved a new visual direction
> (`docs/design/approved_visual_references.md`, 13 screens). The **screen inventory itself is
> unchanged and approved**; this header adds reference-coverage mapping.
>
> **Coverage: 13 of 62 screens have approved references.** The remaining 49 need a written
> layout proposal in the approved visual language, submitted for approval **before**
> implementation. See `docs/design/approved_visual_references.md` §4.

---

**Phase 00 deliverable.** 62 screens across Phases 01–09, mapped to five layout archetypes.
Six screens are rendered as high-fidelity prototypes in this phase; the rest are specified,
not designed, until their phase begins.

Legend: **A1** task home · **A2** grouped index · **A3** input + action · **A4** result ·
**A5** artefact workspace

---

## Phase 00 — High-fidelity prototypes (delivered)

| # | Screen | Archetype | Notes |
|---|---|---|---|
| 1 | Home | A1 | Hero = Find a part. Secondaries = Fabricate, Diagnose. One recent row. **Max 3 cards.** |
| 2 | Tools | A2 | Four groups: Identify · Fabricate · Diagnose · Engineer |
| 3 | Bearing Finder (input) | A3 | Diagram beside fields, unit inside field, tolerance chip |
| 4 | Bearing Matches (result) | A4 | Headline 6204, spec grid, suffix variants flagged |
| 5 | Fabrication (pattern select) | A3 | Visual family picker; only verified families render |
| 6 | Cut Plan (result) | A4/A5 | 3 headline numbers, layout, piece list, exports |
| 7 | Project (workspace) | A5 | Artefact list, greyed unbuilt rows, one next action |

---

## Phase 01 — Foundation (11)

| # | Screen | Archetype | Content |
|---|---|---|---|
| 8 | Welcome / benefit | — | Two screens total, skippable |
| 9 | Units choice | — | Metric / Imperial, changeable later |
| 10 | Home | A1 | Live version of prototype |
| 11 | Tools | A2 | Only approved groups populated |
| 12 | Projects list | A3-list | Drafts + jobs, sort, empty state |
| 13 | Project detail | A5 | Create/rename/archive/delete, attachments |
| 14 | Library | A2 | Empty-but-honest until Phase 02+ |
| 15 | Settings (header) | A2 | Units, decimals, backup, licences, about |
| 16 | Global search | A2 | Grouped results: parts / tools / projects |
| 17 | Backup & restore | A3 | Export file, import with preview |
| 18 | Empty / loading / error states | — | One useful next action each |

---

## Phase 02 — Parts identification (12)

| # | Screen | Archetype |
|---|---|---|
| 19 | Identify hub | A2 |
| 20 | Bearing Finder — by dimension | A3 |
| 21 | Bearing Finder — by designation | A3 |
| 22 | Bearing Matches | A4 |
| 23 | Part detail + provenance | A4 |
| 24 | Compare candidates | A4 (split) |
| 25 | Fastener & thread identifier | A3 |
| 26 | Seal finder | A3 |
| 27 | Belt finder | A3 |
| 28 | Fitting identifier (BSP/NPT/JIC) | A3 |
| 29 | OCR part-number confirm | A3 |
| 30 | No verified match | — |

---

## Phase 03 — Engineering tools & materials (9)

| # | Screen | Archetype |
|---|---|---|
| 31 | Calculators index (grouped, searchable) | A2 |
| 32 | Calculator — input (one template, 14 tools) | A3 |
| 33 | Calculator — result + details | A4 |
| 34 | Calculation history / presets | A2 |
| 35 | Material library | A2 |
| 36 | Material detail + caveats | A4 |
| 37 | Material compare | A4 |
| 38 | Custom formula editor (sandboxed parser) | A3 |
| 39 | Fits & tolerances tool | A3 |

---

## Phase 04 — Fabrication Studio (8)

| # | Screen | Archetype |
|---|---|---|
| 40 | Pattern family select | A3 |
| 41 | Pattern editor (shared shell × 8 families) | A3 + canvas |
| 42 | 2D pattern preview | A4 |
| 43 | 3D orbit preview | A4 |
| 44 | Pattern details (seam, K-factor, bend) | A3 |
| 45 | BOM generation | A5 |
| 46 | Export sheet (DXF / PDF / share) | A3 |
| 47 | Non-developable warning | — |

---

## Phase 05 — Cutting optimizer & stock (5)

| # | Screen | Archetype |
|---|---|---|
| 48 | Cut job setup (1D / 2D) | A3 |
| 49 | 1D layout result | A4 |
| 50 | 2D layout result | A4 |
| 51 | Stock & offcut library | A2 |
| 52 | Plan compare / infeasible report | A4 |

---

## Phase 06 — Projects, quotes & inventory (7)

| # | Screen | Archetype |
|---|---|---|
| 53 | Quote builder | A3 |
| 54 | Quote preview / PDF | A4 |
| 55 | Inventory list | A2 |
| 56 | Inventory item + movement ledger | A5 |
| 57 | Customer records | A2 |
| 58 | Reports (CSV / PDF) | A2 |
| 59 | Project workspace (full) | A5 |

---

## Phase 07 — Machine Doctor & service (7)

| # | Screen | Archetype |
|---|---|---|
| 60 | Fault tree runner | A3 |
| 61 | Possible cause + differentiating questions | A4 |
| 62 | Machine list | A2 |
| 63 | Machine record | A5 |
| 64 | Service log entry | A3 |
| 65 | Inspection checklist | A3 |
| 66 | Reminders settings | A3 |

*(Phase 07 screens are hidden from navigation until content is reviewed — see blocker B6.)*

---

## Phase 08–09 — 3D library & Design Studio (7)

| # | Screen | Archetype |
|---|---|---|
| 67 | 3D viewer (orbit/pan/zoom, explode, section) | — |
| 68 | Model detail + labels | A4 |
| 69 | Drawing annotation / calibration | — |
| 70 | Polygon nesting setup | A3 |
| 71 | Design Studio canvas | — |
| 72 | Component palette + properties | A3 |
| 73 | Motion readout / export | A4 |

*(Counted at 62 shipped screens plus 11 Phase-08/09 screens, several of which share one shell.)*

---

## Archetype summary

| Archetype | Count | Rule |
|---|---|---|
| A1 task home | 1 | Exactly one in the app |
| A2 grouped index | 20 | Mono group label + hairline rows |
| A3 input + action | 26 | Diagram + labelled fields + one primary button |
| A4 result | 17 | Headline value + spec grid + details + save/export |
| A5 artefact workspace | 5 | Produced artefacts + one next action |
| Canvas / viewer | 4 | Full-bleed geometry, inspector overlay |

62 screens, 6 distinct design patterns. That ratio is the reason the app stays coherent.


---

## Approved reference coverage map

Reference set: `uploads/Mechanical Workshop Pro UI Showcase.png` → crops in
`docs/design/references/crops/`.

| Inventory # | Screen | Reference coverage | Notes |
|---|---|---|---|
| 1 | Home | ✅ `01-home` | Exact — 3 task cards, recent projects, 4-tab nav |
| 2 | Tools | ✅ `02-tools` | Exact — 2×3 grid |
| 3 | Bearing Finder (input) | ✅ `03-bearing-finder` | Exact — dimension overlay + 4 fields |
| 4 | Bearing Matches | ✅ `04-matches` | Exact — 3 match cards, best-match state |
| 5 | Fabrication (family select) | ⬜ Not covered | Propose grid of pipeline/pattern tiles |
| 6 | Cut Plan (result) | ✅ `05-cut-plan` | Exact — stat cards, layout panel, piece list |
| 7 | Project workspace | ✅ `06-project` | Exact — artefacts, chips, estimate |
| 8–9 | Onboarding (2) | ⬜ Not covered | Propose 2 screens, benefit + units |
| 10 | Home (live) | ✅ `01-home` | Same as #1 |
| 11 | Tools (live) | ✅ `02-tools` | Same as #2 |
| 12 | Projects list | ✅ `09-projects` | Exact — filter segments, cards, FAB |
| 13 | Project detail (create/edit) | ✅ partial `06-project` | Detail shown; create/edit sheet not |
| 14 | Library | ⬜ Not covered | Propose grouped index (materials / models / references) |
| 15 | Settings | ✅ `13-settings` | Exact — 5 rows, icon tiles |
| 16 | Global search | ⬜ Not covered | Propose grouped results with segment filters |
| 17 | Backup & restore | ⬜ Not covered | Propose detail-list + file action |
| 18 | Empty/loading/error | ⬜ Not covered | Propose per archetype |
| 19 | Identify hub | ⬜ Not covered | Propose hero + action rows (Machine Doctor style) |
| 20 | Bearing Finder — designation | ⬜ Not covered | Propose as segmented alternative of #3 |
| 21 | Part detail + provenance | ⬜ Not covered | Propose result-card template |
| 22 | Compare candidates | ⬜ Not covered | Propose 2–3 column spec table |
| 23 | Fastener & thread | ✅ partial `07-bolt-thread` | Entry screen only; measurement form not shown |
| 24 | Seal finder | ⬜ Not covered | Propose MeasureField template (#3) |
| 25 | Belt finder | ⬜ Not covered | Propose MeasureField template |
| 26 | Fitting identifier | ⬜ Not covered | Propose MeasureField template |
| 27 | OCR confirm | ⬜ Not covered | Propose capture + confirm row |
| 28 | No verified match | ⬜ Not covered | Propose empty-state variant |
| 29 | Calculators index | ✅ `10-calculators` | Exact |
| 30 | Calculator input | ⬜ Not covered | Propose MeasureField template |
| 31 | Calculator result | ⬜ Not covered | Propose ResultPanel template |
| 32 | History / presets | ⬜ Not covered | Propose list with date groups |
| 33 | Material library | ✅ `12-material-library` | Exact |
| 34 | Material detail | ⬜ Not covered | Propose detail-list + macro swatch |
| 35 | Material compare | ⬜ Not covered | Propose spec table |
| 36 | Custom formula editor | ⬜ Not covered | Propose editor + sandbox notice |
| 37 | Fits & tolerances | ⬜ Not covered | Propose MeasureField + diagram |
| 38 | Pattern editor | ⬜ Not covered | **Detailed proposal needed** — canvas + inspector |
| 39 | 2D pattern preview | ⬜ Not covered | Propose canvas full-bleed |
| 40 | 3D orbit preview | ✅ partial `11-3d-viewer` | Viewer shown; pattern 3D not |
| 41 | Pattern details | ⬜ Not covered | Propose MeasureField template |
| 42 | BOM | ⬜ Not covered | Propose table template |
| 43 | Export sheet | ⬜ Not covered | Propose bottom sheet |
| 44 | Non-developable warning | ⬜ Not covered | Propose inline error banner |
| 45 | Cut job setup | ⬜ Not covered | Propose MeasureField + rows |
| 46 | 1D layout result | ⬜ Not covered | Propose bar layout painter |
| 47 | Stock & offcuts | ⬜ Not covered | Propose list with chips |
| 48 | Plan compare | ⬜ Not covered | Propose side-by-side stats |
| 49 | Quote builder | ⬜ Not covered | **Detailed proposal needed** |
| 50 | Quote preview / PDF | ⬜ Not covered | Propose document preview |
| 51 | Inventory list | ⬜ Not covered | Propose list + FAB |
| 52 | Inventory item ledger | ⬜ Not covered | Propose append-only ledger list |
| 53 | Customers | ⬜ Not covered | Propose list + detail |
| 54 | Reports | ⬜ Not covered | Propose list of export cards |
| 55 | Fault tree runner | ⬜ Not covered | **Detailed proposal needed** |
| 56 | Possible cause | ⬜ Not covered | Propose result template |
| 57 | Machine list | ⬜ Not covered | Propose project-card template |
| 58 | Machine record | ⬜ Not covered | Propose artefact workspace |
| 59 | Service log entry | ⬜ Not covered | Propose form template |
| 60 | Inspection checklist | ⬜ Not covered | Propose checkbox list |
| 61 | Reminder settings | ⬜ Not covered | Propose settings rows |
| 62 | Design Studio canvas | ⬜ Not covered | **Detailed proposal needed** |

**Totals: 13 covered · 4 partial · 45 not covered.**
