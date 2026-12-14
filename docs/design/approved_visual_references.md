# Approved Visual References — Mechanical Workshop Pro

**Approved by owner:** 12 December 2026
**Source file:** `uploads/Mechanical Workshop Pro UI Showcase.png` (1536×1024, 13 screens in one composite)
**Status:** This is the **primary visual source of truth** for the entire application.

> Concepts A, B and C are rejected and remain rejected. This document, and the reference image
> it describes, supersede all previous visual direction.

> ## ⚠️ PARTIALLY SUPERSEDED — 14 December 2026
>
> **This document is superseded where it conflicts with the Batch 4 reference audit**
> ([/docs/phase-01/batch-4-reference-audit.md](../phase-01/batch-4-reference-audit.md), accepted).
> Its historical content is preserved unaltered below; nothing in it has been deleted or rewritten.
>
> **Authority order, current:**
>
> 1. `docs/phase-01/batch-4-reference-audit.md` — decisions D1–D6, made against the owner's newer
>    and more specific material. **This wins wherever the two disagree.**
> 2. This document — still authoritative for the thirteen showcase screens it actually describes,
>    except where §3.13 is corrected below.
> 3. `Welcome_Units_V2.png` — the newer reference *for onboarding and units only*. It was not part
>    of the 13-screen composite this document describes, which is why §4.2 lists both screens as
>    "NOT covered"; that is now stale in one respect only: the screens exist in a newer reference
>    and were implemented from it in Batch 4.
>
> **Known conflicts, stated explicitly:**
>
> | This document says | Current authority says |
> |---|---|
> | §3.13 Settings has **five** rows including **Appearance (Light · Dark · System)** | **Four** rows. Appearance is absent: Phase 01 is light-theme only and no dark reference was ever supplied, so a theme control would be an affordance that does nothing. See `settings_screen.dart` and its test asserting `find.text('Appearance')` is absent. |
> | §3.13 Units row subtitle is `Metric (mm, kg)` | Subtitle is derived from the **stored** preference: `Metric (mm, kg)` / `Imperial (in, lb)`. |
> | §4.2 Onboarding (Welcome/benefit, Units choice) is **not covered** by any reference | Covered by `Welcome_Units_V2.png`; implemented in Batch 4 from that reference, with the three authorised adaptations recorded in the audit (D1–D3) and again in the Batch 4 report. |
> | §4.1 treats the composite as **exact** for Settings | Settings is exact for layout and type, **not** for row count — see the first row of this table. |
>
> **What did not change:** the palette, the type scale, the card and radius language, the icon-tile
> treatment, the ghosted blueprint accent, and the thirteen screens' compositions. Batch 4 changed
> no colour, no type token and no spacing scale.
>
> **Screens rendered in Batch 4:** `app/tool/preview/goldens/` (Welcome, Units in onboarding,
> Settings, Units from Settings) and mirrored in `/previews/`. These are **renderings produced by the
> widget tests, not owner approval**. Visual and physical-device sign-off remain outstanding and
> belong to the owner.

---

## 1. What the reference establishes

A composite of 13 high-fidelity phone screens. Split crops are kept at
`docs/design/references/crops/` for per-screen implementation work.

> **CROP CORRECTION — 2026-12-12.** The first crop pass used evenly spaced divisions, which
> clipped the right-hand screens' content (the phones are ~244px wide, not 256/219). All 13 crops
> were regenerated from **detected phone bounds** and are now at 2× for legibility. File
> `06-project.png` was also misnamed — it is the project **detail** screen, renamed
> `06-project-detail.png`. Crop dimensions are recorded in §9.

| # | Screen | Crop file |
|---|---|---|
| 1 | Home Dashboard | `01-home.png` |
| 2 | Tools & Utilities | `02-tools.png` |
| 3 | Bearing Finder | `03-bearing-finder.png` |
| 4 | Matches (results) | `04-matches.png` |
| 5 | Cut Plan | `05-cut-plan.png` |
| 6 | Project detail (Reducer R-204) | `06-project-detail.png` |
| 7 | Bolt & Thread Identifier | `07-bolt-thread.png` |
| 8 | Machine Doctor | `08-machine-doctor.png` |
| 9 | Projects list | `09-projects.png` |
| 10 | Calculators | `10-calculators.png` |
| 11 | 3D Viewer | `11-3d-viewer.png` |
| 12 | Material Library | `12-material-library.png` |
| 13 | Settings | `13-settings.png` |

---

## 2. Visual DNA — what must be preserved verbatim

These are the characteristics that make the reference premium. They are mandatory, not optional.

### 2.1 Structure
- **White and precision-blue identity.** Canvas is a very light cool grey (`#EFF3F9`), surfaces
  are pure white, the brand is a saturated precision blue (`#0057B8`).
- **Deep navy headings** (`#0A1930`), not black. Body text is a desaturated slate (`#25344D`).
- **Bold 800-weight headings**, tight tracking, one strong title per screen with a one-line subtitle
  beneath it in muted slate.
- **Generous screen margin: 16dp.** Wide gutters (12dp) between cards. Nothing is cramped.
- **Card radius 18dp**, soft wide shadows at very low opacity — depth without heaviness.

### 2.2 Photography and 3D
- **Photoreal 3D mechanical renders** with realistic metallic materials — brushed steel, machined
  aluminium, anodised blue, brass. Controlled studio reflections. Soft contact shadows.
- **Transparent cut-outs** placed on cards and inside white cards — never a photograph inside a
  visible photo frame.
- **Renders are the primary decoration.** There are no abstract shapes, no blobs, no illustrations
  of people.
- **Consistent light direction** across every render (key light upper-left, soft fill, cool bounce).
- Blue-painted machinery (the motor) is a deliberate accent against the neutral steel palette.

### 2.3 Depth and layering
- Dashboard cards use **blue gradients** (135°, `#0667C3 → #00306B`) with the render bleeding off
  the right edge and clipped by the card radius.
- White cards sit on the canvas with a 1px border plus a soft shadow. Both, always.
- Header areas on several screens carry a **faint ghosted mechanical render** at low opacity behind
  the title (Tools, Cut Plan, Material Library, Settings).
- A **blueprint / technical-drawing texture** appears behind photographic areas (Bolt & Thread,
  Machine Doctor) as a subtle ground, not a busy pattern.

### 2.4 Interaction cues
- **Blue pill behind the active bottom-nav icon**, label also blue; inactive items are grey.
- **Segmented control** for binary choices ("By Dimension / By Designation") — active segment solid
  blue, inactive white.
- **Full-width primary button** at the bottom of input screens, gradient blue, with a leading icon.
- **Tinted status chips** (blue / green / amber) — never saturated fills, never colour-only meaning.
- **Selected match card** gets a blue border and a light blue wash plus a "Best Match" pill.

### 2.5 What the reference deliberately does **not** contain
- No teal, purple, green-brand or orange-brand.
- No gradients other than the blue card and button gradients.
- No flat/Material-default cards, no FAB on data screens, no bottom sheet as a primary result.
- No emoji, no wireframe placeholder icons as final art.
- No dark theme. (Settings shows a Light/Dark/System row — see §7.)

---

## 3. Screen-by-screen specification

### 3.1 Home Dashboard (`01-home`)
```
Header     logo mark (blue gear with tools) + "Mechanical Workshop Pro" two-line, 19/800 navy
           subtitle "Design · Fabricate · Diagnose" 11/500 ink500
           right: notification bell with 1 red badge, settings gear
Search     pill, white, 52dp, placeholder "Find a part, tool or calculation"
Cards      exactly THREE, stacked, full width, ~132dp each, gradient blue, render right:
             1. "Find a Part"      — Bearings · Fasteners / Seals · Standard Parts  [bearing render]
             2. "Fabricate"        — Patterns · Developments / Reducers · Transitions [conical reducer]
             3. "Diagnose"         — System Checks / Faults · Maintenance           [blue motor]
Section    "Recent Projects" 17/700 + "View All" link right (blue)
Row        white card, doc icon, "Reducer R-204" 15/700, "Cut Plan · 3 Parts" 12/500 ink500, chevron
Nav        Home (active) · Tools · Projects · Library
```
**Enforced rules:** exactly three cards. No health percentages, no live readings, no fabricated
projects. Empty state replaces the recent row when no project exists.

### 3.2 Tools & Utilities (`02-tools`)
Ghosted gear render top-right behind the header. Title + 2-line subtitle. 2×3 grid of white tiles,
each 116dp, icon 44dp centered, label 15/700 navy centered, 8dp gap. Labels: Calculators, Part
Identifier, Fabrication Tools, Cutting Optimizer, Materials Library, 3D Viewer.

### 3.3 Bearing Finder (`03-bearing-finder`)
Back chevron + title + info icon. Segmented control (By Dimension | By Designation).
Large hero render (~200dp) of a sealed bearing with **overlaid dimension guides**: `B` above,
`D` on the left vertical, `d` on the right inner, drawn as thin blue lines with arrowheads and
navy labels. Then four input rows: d Inner Diameter / D Outer Diameter / B Width / Tolerance,
each with a unit dropdown inside the field. Full-width primary "Find Matches" with search icon.

**Engineering requirement:** the illustration's dimension arrows must be a real, data-bound
overlay (`CustomPainter` or positioned widgets) so they remain correct when values change — not a
static picture with numbers burned in.

### 3.4 Matches (`04-matches`)
Header with ghosted gear render. Summary line "20 × 47 × 14 mm · 3 results". Three match cards:
72dp render left, code 17/800, description 12.5/500, then a `d / D / B` three-column spec row.
First card: blue border + blue wash + "Best Match" pill above the card, title, and no chevron.
Others carry a chevron. Sticky bottom row: secondary "Compare" + primary "Save to Project".

**Engineering requirement:** every value on this screen comes from the catalog. The sample values
in the mockup are illustrative and **must not** be hardcoded.

### 3.5 Cut Plan (`05-cut-plan`)
Title + subtitle. Three stat cards (Used 87% / Waste 4.2% / Offcut 2). A white panel containing the
**2D layout drawn to real proportions** — placed pieces in `#BCDBFD` with blue borders, an amber
piece, a dashed "Offcut" placeholder. Then a piece list (A1 Cylinder Ø300 ×2, A2 ×1, B1 ×4) with
small blue letter chips. Two buttons: primary "Export PDF", secondary "Save Plan".

**Engineering requirement:** the layout must be generated from the optimiser's real output
geometry, drawn via `CustomPainter`. It is not a decorative image.

### 3.6 Project detail (`06-project`)
Back + title "Reducer R-204" + overflow menu. Two chips: DRAFT (amber), MILD STEEL (3 mm) (neutral).
Large hero render of the fabricated conical reducer (~180dp) centred with a soft shadow. Then a
white card of artefact rows: Parts 2, Designs 1, Cut Plan ✓Ready (green chip), Quote —. Then a
Material Estimate panel: 18.4 kg | 4.6 m² with a divider. Primary "Create Quote".

**Not-yet-produced artefacts show an em dash, never a fake zero.**

### 3.7 Bolt & Thread Identifier (`07-bolt-thread`)
Back + title. Full-bleed hero photograph of a bolt and nut on a blueprint ground, edge-to-edge under
the header. Two white action rows with outline icons: "Identify Bolt / Measure & find thread
standard" and "Thread Reference / Metric · UNC · UNF · BSP". Section "Common Standards" with four
small tiles, each showing a thread-profile illustration plus label (Metric M / UNC Coarse / UNF
Fine / BSP Pipe).

**Asset need:** the four thread-profile illustrations are custom SVG — a real gap, see manifest.

### 3.8 Machine Doctor (`08-machine-doctor`)
Back + title + 1-line subtitle. Hero render of a cut-away blue industrial motor on a blueprint
ground. Three white action rows with blue outline icons: Symptom Check / Component Inspection /
Maintenance Guide.

**Safety:** no diagnostic verdict, no confidence percentage, no health score. Decision support only.

### 3.9 Projects (`09-projects`)
Back + title + subtitle "Manage your workshop jobs". Segmented filter: All (active) · Active ·
Draft · Completed. Project cards: render thumbnail 64dp left, title 15/700, tinted status chip,
date below in ink500. Blue circular **+** FAB bottom-right.

The FAB is the one place a floating button is acceptable — it is how the reference does it.

### 3.10 Calculators (`10-calculators`)
Back + title + subtitle. Ghosted gear render top-right. 2-column grid of white tiles, each with a
custom engineering illustration (gear, belt+pulley, shaft, pressure vessel, welding torch, weight)
and a 13/700 label. Then a full-width white "More Calculators" row with a chevron.

**Asset need:** six custom 2.5D engineering tile illustrations. Real gap — see manifest.

### 3.11 3D Viewer (`11-3d-viewer`)
Back + title + subtitle. A large dark-navy rounded panel containing a close-up bearing render with
a gold/brass cage. A cube icon top-right. Below: four tool buttons — Rotate (outline), **Explode
(active, solid blue)**, Measure, Layers.

**Implementation:** the dark panel is the actual GL surface in Phase 08; the render shown is a
placeholder for the live model. Tool buttons must be functional states, not decoration.

### 3.12 Material Library (`12-material-library`)
Back + title + subtitle. Ghosted blueprint render top-right. Four rows: render 72dp left (steel
sections, aluminium extrusions, copper pipe, PVC pipe) + name 16/800 + spec line 12/500
("MS · SS · Alloy", "Profiles · Sheets", "Pipe · Sheet · Bar", "PVC · HDPE · PP").

**Asset need:** four material renders on transparent ground.

### 3.13 Settings (`13-settings`)
Back + title. Ghosted gear render top-right. Five rows in one white card, each: rounded square
icon tile (light blue bg, blue icon) + title 15/700 + subtitle 12/500 + chevron. Rows: Appearance
(Light · Dark · System), Units (Metric (mm, kg)), Data & Storage, Export & Reports, About.

---

## 4. Reference coverage against the 62-screen inventory

### 4.1 Covered by the reference (13)

| Inventory screen | Covered | Fidelity |
|---|---|---|
| Home | ✅ | Exact |
| Tools | ✅ | Exact |
| Bearing Finder — by dimension | ✅ | Exact |
| Bearing Matches | ✅ | Exact |
| Cut Plan result | ✅ | Exact |
| Project detail | ✅ | Exact |
| Fastener identifier (entry) | ✅ partial | Entry screen only; the measurement form is not shown |
| Machine Doctor (entry) | ✅ partial | Entry screen only; symptom tree not shown |
| Projects list | ✅ | Exact |
| Calculators index | ✅ | Exact |
| 3D Viewer | ✅ | Visual only; interaction states not specified |
| Material Library list | ✅ | Exact |
| Settings | ✅ | Exact |

### 4.2 NOT covered — 49 screens requiring a proposed design

Grouped by archetype. Each will be proposed in the approved visual language and **submitted for
approval before implementation**, per instruction.

| Group | Screens not covered |
|---|---|
| **Onboarding** | Welcome/benefit, Units choice |
| **Identify** | Bearing Finder — by designation; part detail & provenance; compare candidates; thread measurement form; seal finder; belt finder; fitting identifier (BSP/NPT/JIC); OCR part-number confirm; "No verified match" state |
| **Engineer** | Individual calculator input; calculator result + details; calculation history/presets; material detail + caveats; material compare; custom formula editor; fits & tolerances |
| **Fabricate** | Pattern family select; pattern editor (×8 families); 2D pattern preview; 3D orbit preview; pattern details (seam/K-factor/bend); BOM; export sheet; non-developable warning |
| **Optimise** | Cut job setup (1D/2D); 1D layout result; stock & offcut library; plan compare / infeasible report |
| **Projects** | Project workspace full; quote builder; quote preview/PDF; customer records; reports |
| **Inventory** | Inventory list; item + movement ledger |
| **Diagnose** | Fault tree runner; possible-cause detail; machine list; machine record; service log entry; inspection checklist; reminder settings |
| **3D / Studio** | Model detail + labels; drawing annotation/calibration; polygon nesting setup; Design Studio canvas; component palette/properties; motion readout |
| **System** | Global search results; backup & restore; empty/loading/error states; licences page; about |

### 4.3 Proposed approach for uncovered screens

Uncovered screens will not be invented silently. The process:

1. I produce a **written layout proposal** per screen (structure, components used, hierarchy),
   reusing only components already in `component_specifications.md`.
2. Where a *new* component would be required, it is listed separately for approval.
3. Owner approves or corrects the proposal.
4. Only then is the screen implemented.

**Templates available for reuse** — these cover the majority of the 49:
- **Detail-list screen** (like Project detail) → machine record, BOM, quote, customer records
- **Input-form screen** (like Bearing Finder) → all calculators, thread measurement, seal/belt finders
- **Result screen** (like Matches) → calculator results, comparison screens, cut-plan 1D
- **Grid index screen** (like Tools/Calculators) → pattern family select, stock library, inventory
- **Hero + action rows** (like Machine Doctor) → fault tree runner, service hub, design studio entry
- **Filtered list + FAB** (like Projects) → machine list, inventory list, customer list

---

## 5. Reference sample values — explicit warning

The mockup contains illustrative values: `6204`, `20 × 47 × 14 mm`, `87%`, `4.2%`, `18.4 kg`,
`4.6 m²`, `Reducer R-204`, `Hopper H-110`, `Duct Elbow E-90`, dates, and three invented projects.

**None of these may enter production logic, seed data or localisation.** They are visual
placeholders. Phase 02+ must populate these surfaces from licensed catalog data or the user's own
saved projects. A fabricated project must never appear in a fresh install.

Where an empty state is required (Home recent, Projects list, Material Library), a designed empty
state replaces the sample content — not a clone of it.

---

## 6. Reference does not define these — decisions needed

| Gap | Why it matters | Proposal |
|---|---|---|
| **Error state visual** | No error shown anywhere | Red chip pair proposed in `tokens.md` §1.3; confirm |
| **Empty state visual** | All screens show content | Ghosted line-art of the relevant object + one action. Needs an illustration source |
| **Loading state** | Not shown | Skeleton placeholders in `surface100` with the card's exact geometry — no spinners on cards |
| **Dark theme** | Settings offers Light/Dark/System, but no dark screen is shown | **Do not implement until a dark reference is supplied.** Ship light-only, and either hide the Appearance row or show it disabled in Phase 01 |
| **Toolbar/overflow menus** | Project screen shows a ⋮ | Standard bottom sheet with 4 items max |
| **Keyboard-open states** | Not shown | Primary button docks above the keyboard; fields scroll |
| **Tablet / large window** | Not shown | Content column capped 600dp, centred |
| **3D viewer interaction states** | Only one state shown | Propose: idle / orbiting / exploded / measuring, each with the active tool button in solid blue |
| **Disabled button** | Not shown | Canvas fill, ink400 label, no shadow |

---

## 7. Dark theme — explicit position

The Settings reference lists "Appearance — Light · Dark · System". **No dark screens were supplied.**

Options:
- **(a)** Ship light-only in Phase 01; keep the row visible but disabled, labelled "Light".
- **(b)** Hide the row entirely until a dark reference exists.
- **(c)** Owner supplies dark-mode references; we implement both.

**Recommendation: (a)** — visible and honest, no dead toggle, no invented dark palette.
This needs an owner decision.

---

## 8. Reference integrity rules for all future phases

1. The reference is the **minimum** acceptable quality. No screen may look cheaper than it.
2. No deviation from the palette, type ramp, radii or spacing without written approval.
3. Every completion report must state: reference used, screen implemented, visual differences,
   reasons, missing assets, temporary assets, responsive decisions, remaining limitations.
4. No claim of pixel-fidelity without local rendering and device review by the owner.
5. Temporary assets must be labelled in code (`// TEMPORARY ASSET — pending production`) and
   listed in the report. They must never be presented as production art.


---

## 9. Crop manifest — verification record

Crops regenerated from **detected phone boundaries** (connected-component analysis on bright
screen regions), not from even division of the composite. Source composite 1536×1024.

| Crop file | Screen | Source bounds (x0,y0,x1,y1) | Output px |
|---|---|---|---|
| `01-home.png` | Home | 7,8 → 251,505 | 488×994 |
| `02-tools.png` | Tools & Utilities | 263,8 → 507,505 | 488×994 |
| `03-bearing-finder.png` | Bearing Finder | 519,8 → 762,505 | 486×994 |
| `04-matches.png` | Matches | 775,8 → 1018,505 | 486×994 |
| `05-cut-plan.png` | Cut Plan | 1031,8 → 1274,505 | 486×994 |
| `06-project-detail.png` | Project detail | 1287,8 → 1529,505 | 484×994 |
| `07-bolt-thread.png` | Bolt & Thread Identifier | 6,525 → 228,1013 | 444×976 |
| `08-machine-doctor.png` | Machine Doctor | 238,525 → 458,1013 | 440×976 |
| `09-projects.png` | Projects | 468,525 → 690,1013 | 444×976 |
| `10-calculators.png` | Calculators | 699,525 → 925,1013 | 452×976 |
| `11-3d-viewer.png` | 3D Viewer | 935,526 → 1139,1013 | 408×974 |
| `12-material-library.png` | Material Library | 1149,526 → 1335,1013 | 372×974 |
| `13-settings.png` | Settings | 1344,526 → 1531,1013 | 374×974 |

Detail crops at higher magnification, for component work:

| File | Content | Magnification |
|---|---|---|
| `card-gradient@2x.png` | Task card gradient + artwork bleed | 2× |
| `nav-and-search@2x.png` | Header, search pill, card stack | 2× |
| `match-cards@2x.png` | Match card + selected state | 2× |
| `cut-plan-panel@2x.png` | Cut layout panel | 2× |
| `project-artefacts@2x.png` | Artefact rows + material estimate | 2× |
| `settings-rows@2x.png` | Settings icon tiles | 2× |
| `nav-active-state@4x.png` | **Bottom navigation active/inactive states** | 4× |

**Reference-to-screen mapping is 1:1 and verified** — each crop contains exactly one screen; no
crop spans two phones and none is truncated mid-content.

---

## 10. Owner decisions applied (2026-12-12)

| ID | Decision | Applied to |
|---|---|---|
| D1 | White-and-blue palette approved | `tokens.md` §1 |
| D2 | Manrope approved | `tokens.md` §2.1 |
| D3 | Option A — Manrope tabular numerals, no mono face | `tokens.md` §2.1 |
| D4 | Material Symbols Rounded + custom mechanical pictograms | `tokens.md` §5 |
| D5 | Error pair approved | `tokens.md` §1.3 |
| D6 | Light theme only; **hide** the Appearance row | `tokens.md` §9 |
| D7 | Uncovered screens designed per phase | this file §4.3, `phase-01-plan.md` |
| D8 | Owner supplies artwork; no inferior placeholders as final | `asset_production_requirements.md` |
| D9 | Package ID `com.mwp.workshop` | `architecture.md` §9, `phase-01-plan.md` |

Superseded: **D7 in the previous report** proposed implementing uncovered screens from written
proposals in Phase 01. That is replaced — uncovered screens are designed and approved during their
own implementation phase, not up front.


---

## 11. Home artwork — RECEIVED and verified (2026-12-12)

Four assets supplied and technically verified. **Specs superseded:**

| Asset | Superseded spec | Actual artwork |
|---|---|---|
| `hero-find-a-part.webp` | Sealed deep-groove bearing, dark rubber seal | **Open** ball bearing, chrome balls, **brass cage** |
| `hero-diagnose.webp` | Motor cut away through the stator | **Complete** motor, cast ribbed housing, terminal box, fan cowl, lifting eye |
| `hero-fabricate.webp` | (unchanged) | Welded concentric reducer, TIG bead with heat tint — as specified |
| `project-thumb-reducer.webp` | (unchanged) | Derived composition from the reducer native |

**Verification performed** (full detail in `phase-00-closure-audit.md` §2):

| Check | Result |
|---|---|
| True alpha channel | ✅ all four, 50–58 % transparent |
| Composite on card gradient | ✅ clean, no halo, no black box |
| Clipping at edges | ✅ none; 6–12 % internal padding |
| Resolution at 112dp @3× | ✅ 600 px vs 336 px needed (1.79× headroom) |
| Visual weight consistency | ✅ subject areas within 3 % (10 612 / 10 868 / 10 928 dp²) |
| Colour harmony | ✅ motor blue #1059BD vs brand #0057B8 = 17 RGB units |
| Reference parity (webp vs png) | ✅ mean abs diff 2.23 |

**Framing note:** the supplied exports are centred squares with padding, whereas the reference
bleeds the artwork off the card's right edge. Phase 01 will use `contain` in a 112dp slot, which
reads slightly more inset than the reference. Re-cropping the 1254×1254 natives would close the gap.

**Provenance:** all four are declared *AI-generated source, usage review pending* by the owner's own
manifest. Recorded as blocker **B8** — usable for development, not releasable until rights are cleared.
