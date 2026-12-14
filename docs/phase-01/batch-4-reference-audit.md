# Phase 01, Batch 4 — Reference Audit

**Scope under audit:** Onboarding, Welcome, Units, Settings
**Prepared:** 2026-12-14
**Status:** Audit only. **No screen designed. No production code written.**
**Authority for implementation:** `docs/final-design/` — this document proposes nothing visual.

---

## 0. How to read this

The audit answers four questions and then stops: what exists, what the approved
references actually show, what is missing, and what technically must be decided
before a line of Batch 4 code is written.

Where a reference is unambiguous I say so. Where the documents contradict each
other I say so and name which one I believe is current, with the evidence. Where
I would be guessing, I mark it **decision required** rather than choose on the
owner's behalf.

---

## 1. Executive summary

| Question | Answer |
|---|---|
| Does a visual reference exist for Welcome? | **Yes** — `Welcome_Units_V2.png`, and it is **owner-accepted** |
| Does one exist for Units? | **Yes** — same file, screen 02 of 2 |
| Does one exist for Settings? | **Yes** — `13-settings.webp`, exact fidelity, but **stale in two respects** (§3.3) |
| Do "Onboarding" and "Welcome" differ? | **No** — same screen. Collapse them (§2.1) |
| Is any of the four implemented? | **No.** `/settings` renders a placeholder; onboarding does not exist |
| Does the app persist any preference at all? | **No.** One table exists: `Projects` |
| Does `core/units` exist? | **No.** Zero unit conversion code anywhere |
| Is a Welcome hero asset available? | **No.** This is the one genuine blocker (§4.1) |
| Is a ruler illustration available? | **No** — but it appears drawable from tokens (§4.2) |

Four of the five questions a reader would ask first are answered "yes, and it is
already approved". Batch 4 is much less design-blocked than the Phase 01 plan
assumed.

---

## 2. Scope resolution — three naming corrections needed first

### 2.1 "Onboarding" and "Welcome" are one screen, not two

The owner's brief lists **Onboarding, Welcome, Units and Settings** — four items.
The design package has **three**:

| Brief item | Design package | Reality |
|---|---|---|
| Onboarding | `onboarding` review view | = Welcome + Units, two screens in one review view |
| Welcome | screen 01 of `Welcome_Units_V2` | the same thing |
| Units | screen 02 of `Welcome_Units_V2` | the same thing |

`Screen_Inventory.md` line 43 states it exactly: *"Approved onboarding V2 (two
screens in one review view)"*. Onboarding is not a third screen with its own
content; it is the name of the two-screen flow.

**Proposal:** Batch 4 is **three screens** — Welcome, Units, Settings — not four.
This is a naming correction, not a scope reduction, and needs owner confirmation
because the brief counted four.

### 2.2 Settings is one screen with four sub-destinations, not five screens

Batch 4 as briefed might be read as including the Settings *children*: Appearance,
Data & Storage, Export & Reports, About. That would be five more screens. They are
**not** in this batch's reference coverage and two are actively excluded by prior
decisions:

- **Appearance** — `approved_visual_references.md` §7 decision: light theme only,
  no dark reference supplied, *"hide the Appearance row or show it disabled in
  Phase 01"*. Already resolved: row hidden.
- **Data & Storage** (backup/restore) — a Phase 01 deliverable, but its own screen
  with no reference, and the restore policy is explicitly still *proposed*
  (`Screen_Specifications.md`: *"no automatic destructive replace without owner
  approval and backup verification"*).
- **Export & Reports** — no reference, no engine until Phase 06.
- **About** — no reference.

**Proposal:** Batch 4 delivers the **Settings screen itself** — the five rows,
their order, icons and copy — with the rows that have no destination handled
honestly (see §5.3). The sub-screens are separate batches. Confirm.

### 2.3 "Units" appears twice in the brief and means two different things

This is the most important ambiguity in the batch and it must be settled before
implementation, because the two meanings have very different cost.

| Where | What it is | Needs |
|---|---|---|
| Onboarding screen 02 | A **one-time choice** of default measurement system | A stored preference, two radio cards |
| Settings row "Units" | The **same preference**, revisitable and changeable later | Same state, second surface |

Neither requires engineering conversion. But the PRD (`§ measurement storage`,
line 160) additionally requires that *"1 in = 25.4 mm"* exactly and that values be
stored canonically, and `architecture.md` §5.3 specifies a `core/units` layer with
`Quantity`, `UnitSystem`, conversion and formatting. **That layer does not exist.**

So: changing the default unit system is cheap. Making the app *actually honour* the
chosen system in displayed measurements is the `core/units` work, and in Batch 4
there is almost nothing to display it on — projects have a name and timestamps, no
dimensions. Decision required: does Batch 4 build `core/units` now, or only the
preference? See §5.1.

---

## 3. Existing functionality — what Batch 4 inherits

### 3.1 Application shell

| Thing | State | File |
|---|---|---|
| Router, 4-tab shell, nested routes | working | `core/router/app_router.dart` |
| Home (approved composition) | working, preserved | `features/home/` |
| Tools dashboard + 6 module screens | working | `features/tools/` |
| Projects dashboard, create/edit/delete, search, sort, date bands | working, 201 tests green | `features/projects/` |
| `/settings` route | **placeholder** — "Settings, units and theme arrive in a later batch" | `app_router.dart:136` |
| Settings icon in Home header | present, wired, `AppRoutes.settings` | `home_header.dart:90` |
| Notifications | honest placeholder | `app_router.dart:146` |
| Library | honest placeholder | `app_router.dart:123` |

**Nothing in Batch 4 requires a router redesign.** `/settings` already exists as a
pushed route (not a fifth tab — matching the PRD: *"Settings accessed through
header, not a fifth main tab"*). Replacing its placeholder body with the real screen
is additive.

The one new routing question is **where onboarding sits relative to the shell** —
see §6.2.

### 3.2 Design tokens and components already available

The reference screens use almost nothing the app does not already have.

| Reference element | Available | Notes |
|---|---|---|
| Brand blue `#0057B8` | ✅ `AppColors.blue600` | exact |
| Canvas `#EFF3F9` | ✅ `AppColors.canvas` | exact |
| Border `#DCE4EE` | ✅ `AppColors.border` | exact |
| Navy text `#0A1930` | ✅ `AppColors.navy900` | exact |
| Primary action gradient | ✅ `AppColors.actionTop/Bottom` | exact pair |
| Card radius 18dp | ✅ `AppRadius.card` | exact |
| 48dp touch target | ✅ `AppSpacing.minTouchTarget` | enforced by existing tests |
| Gutter 18 / compact 14 | ✅ `AppSpacing.gutter` | exact |
| Blueprint grid ground | ✅ `BlueprintOverlay`, `BlueprintBackdrop` | reusable painter |
| Logo mark | ✅ `assets/images/logo-mark.svg` | used in Home header |
| Page title / subtitle ramp | ✅ `AppTypography.pageTitle` (21.5/800), `pageSubtitle` (13/600) | matches Settings |
| Row title / value ramp | ✅ `cardHeading` (13/800), `fieldValue` (15/600) | matches Settings rows |
| Stepper `1/2` eyebrow | ✅ `AppTypography.eyebrow` (11.5/800, +0.72 tracking) | matches |
| Manrope 400–800 | ✅ bundled, 5 weights | never fetched at runtime |

**Absent and needed:**

| Element | Status |
|---|---|
| `IconTile` (rounded square, light-blue bg, blue glyph) | **does not exist as a component.** Currently each screen builds its own surfaces. Settings rows need it; so will later phases |
| Radio-style selectable card | does not exist |
| `unit-option` chip row (`mm kg N` / `in lb lbf`) | does not exist |
| Ruler / scale illustration | **no asset** (§4.2) |
| Welcome hero composite | **no asset** (§4.1) |

### 3.3 Persistence — the real gap

This is the substantive technical finding of the audit.

| Reality | Consequence for Batch 4 |
|---|---|
| The database has **exactly one table**: `Projects` (`id, name, createdAt, updatedAt, deletedAt`) | There is nowhere to store a unit preference |
| `architecture.md` §5 specifies an `app_settings` table (`unit_system`, `decimals`, `theme_mode`, `locale`) | Not implemented |
| `schemaVersion` is **1** | Adding a table requires the project's first migration |
| `shared_preferences` is **not** a dependency | No non-DB option either |
| `drift_flutter` **is** present | Setup persistence needs no new dependency |

So Batch 4 cannot persist anything without touching the database. That is fine —
but it must be done deliberately, and it collides head-on with two standing
instructions from the owner, both of which I am treating as binding:

> *"Preserve schema `id, name, createdAt, updatedAt, deletedAt`; no migrations..."*
> — Batch 3 standing constraint

> *"Preserve this baseline, ... database schema..."* — Batch 3 approval, this message

Read literally, **Batch 4 cannot store the units choice at all**: persisting it
requires a migration, and migrations are currently forbidden. That is not a
technical problem I can resolve by choosing an approach; it is a scope decision
only the owner can make. It is raised as **D1** in §7 and it is the single item
that blocks implementation outright.

---

## 4. Approved visual references — what they actually specify

### 4.1 Welcome (screen 01 of 2) — `Welcome_Units_V2.png`

**Approval status: accepted.** Three independent documents say so:
`Design_System.md` precedence rule 2 ("Accepted Welcome & Units V2"),
`Screen_Specifications.md` ("Onboarding V2 is preserved"), `Screen_Inventory.md`
line 43 ("Preserved approved visual"). **This is not a proposal awaiting approval.**

Layout, top to bottom:

| Element | Spec from the reference |
|---|---|
| Header left | Logo mark + two-line wordmark "Mechanical / Workshop Pro", 2 lines |
| Header right | "Skip" text button, brand blue |
| Step indicator | `1 / 2` with the left bar filled blue, right bar light |
| Headline | "Your workshop, / in your pocket." — two lines, heavy weight, ~28–30sp |
| Subhead | "One place to identify, design, fabricate and maintain." |
| Hero card | Full-width, rounded, deep-blue gradient, blueprint grid ground, three photographic objects: **bearing, conical reducer, blue motor shaft**. Label overlay bottom-left: "MECHANICAL WORKSPACE" in tracked caps |
| Benefit row 1 | Icon tile (search) · "Find the right part" · "Mechanical parts and references" |
| Benefit row 2 | Icon tile (wrench) · "Plan your fabrication" · "Patterns, calculations and cutting" |
| Benefit row 3 | Icon tile (folder) · "Manage your workshop" · "Projects and technical records" |
| Primary action | Full-width filled button, gradient, "Get started" + arrow |
| Footer | Shield icon + "No account required · Offline-first" |

Copy is final and matches the PRD requirement: *"First launch: optional two-screen
welcome (benefit + units); skip; no mandatory profile or tutorial."* The benefit
rows are the PRD's three pillars (identify / design-fabricate / maintain) without
tutorials, which the PRD also demands ("Avoid ... unnecessary onboarding").

**The asset blocker.** The hero is a **composite**: three distinct renders on one
blueprint gradient, with an overlay label. The repository contains three separate
1:1 transparent renders (`hero-find-a-part`, `hero-fabricate`, `hero-diagnose`) —
the right physical subjects, but not composited, not on a ground, not with the
label. **No manifest anywhere lists a Welcome hero.** `asset_manifest.csv` covers
Home task cards (A-01/02/03) and later-phase heroes; nothing for onboarding.

This is exactly the class of blocker the Phase 01 plan flagged as **P1** and
proposed resolving with *"flagged placeholder blocks"*. It needs an explicit
owner decision (**D2**), because the alternatives have different honesty costs —
see §6.4.

### 4.2 Units (screen 02 of 2) — same file

| Element | Spec from the reference |
|---|---|
| App bar | Back chevron + "Back"; right side step `2 / 2` (both bars filled) |
| Title | "Choose your units" |
| Subhead | "Select the measurement system you prefer to work with." |
| Illustration card | White, hairline border, rounded. Blueprint grid. A **vernier/ruler** drawn horizontally with a dimension bar above reading `25.4 mm` and below reading `1 in`, dual arrows. Milled-metal scale body with `EQUIVALENT LENGTH` engraved |
| Section label | "DEFAULT MEASUREMENT SYSTEM" — tracked caps, grey |
| Option card A (selected) | "Metric (SI)" / "Millimeters, kilograms and newtons." / chips `mm` `kg` `N` / blue filled radio |
| Option card B (unselected) | "Imperial" / "Inches, pounds and pound-force." / chips `in` `lb` `lbf` / hollow radio |
| Selection treatment | Selected: brand-blue border, pale blue tint, filled radio. Unselected: hairline border, white |
| Info line | ⓘ "You can change this anytime in Settings. Measurements always show their units." |
| Primary action | "Continue" + arrow, full-width gradient |

The illustration is the **pedagogical core** of the screen — it is what makes
25.4 mm ↔ 1 in legible without prose. `approved_visual_references.md` names the
dimension-overlay requirement elsewhere (*"Draw measurement overlays ... from the
verified data model, not numbers embedded in images"*, `Design_System.md`). No
ruler asset exists in any manifest.

**Assessment:** this is a **CustomPainter over tokens** — grid from
`BlueprintOverlay`, hairlines from `AppColors.border`, two dimension lines with
arrow caps, two labels. It is drawable in pure Flutter with no new asset and no
new dependency. I flag it as a *proposal* rather than a settled plan because the
reference shows a photographic metal body with a specular highlight that a painter
would not reproduce; the owner must accept a schematic rendering or supply the
artwork (**D3**).

### 4.3 Settings — `13-settings.webp`

**Approval status: exact fidelity**, per `approved_visual_references.md` §3.13 and
the coverage table. Stale in two respects, both already decided elsewhere:

| Reference row | Reference says | Current decision | Resolution |
|---|---|---|---|
| Appearance | "Light · Dark · System" | Light only; no dark reference ever supplied; D6 decided *hide the row* | **Row omitted.** Reference cannot be followed literally |
| Units | "Metric (mm, kg)" | — | Implement; subtitle must reflect the stored choice |
| Data & Storage | "Projects, Library, Backups" | Backup not built | Honest destination required (§5.3) |
| Export & Reports | "PDF, Drawings, Cut Plans" | Nothing exists until Phase 06 | Honest destination required |
| About | "App version, Licences" | No licences page | Honest destination required |

Layout from the reference:

- Back chevron + "Settings", no subtitle.
- **Ghosted gear render top-right**, clipped by the header. The specs call this out
  specifically: *"Foundation V3 layout approval carries four refinements: ...
  constrain Settings ghost art to header"*. Note this is a **gear render**, not the
  blueprint grid — and `13-settings.webp` is a 374×974 crop, the lowest-resolution
  reference in the set.
- One white card containing all rows, ~18dp radius.
- Each row: rounded-square icon tile, light-blue tint, blue outline glyph · title
  15/700 · subtitle 12/500 · trailing chevron.
- Nothing else on screen: no version string, no separate groups, no dividers.
- Bottom nav visible with **Tools** active in the reference (an artefact of how the
  screenshot was taken; Settings is pushed from Home, not a tab).

**Asset gap:** the ghosted gear render. `asset_manifest.csv` has no entry for it.
It may be derivable from the existing reducer/motor renders, or replaceable with
the `BlueprintOverlay` already used on Home — but that is a visual substitution and
needs owner approval (**D3**).

---

## 5. Technical requirements

### 5.1 Unit model — decide the depth now

Three options, in ascending cost:

| Option | What it means | Cost | Risk |
|---|---|---|---|
| **A. Preference only** | Store `metric`/`imperial`. Nothing consumes it yet | small | the app can claim a unit system it does not use anywhere — an honesty problem |
| **B. Preference + `core/units` foundation** | Add `UnitSystem` enum, `Quantity`, exact `1 in = 25.4 mm`, formatting with explicit decimals. No screen consumes it yet | medium | builds a layer with no consumer in this batch; violates "add no extra features unless in scope" unless approved |
| **C. Full conversion everywhere** | Requires dimensional fields to exist | large | **not possible** — projects have no dimensions until Phase 02+ |

`architecture.md` §5.3 is unambiguous that measurements must never be stored as
bare doubles in entered units, and that `1 in = 25.4 mm` is defined exactly once in
`core/units`. That layer is a stated architectural requirement, not an invention.
But nothing in Batch 4 measures anything.

**Recommendation: A**, with the `UnitSystem` enum defined in the domain layer so the
stored value is typed rather than a bare string — and `core/units` deferred to the
first batch that displays a measurement. Rationale: option B would be the only
production code in the repo with no caller and no test of real behaviour, which is
exactly the kind of unexercised code that produced Batch 3's defects. **Decision
required (D4).**

### 5.2 Persistence mechanism — blocked on D1

If D1 permits a migration, the shape is prescribed by the architecture doc:
single-row `app_settings` with `unit_system`, `decimals`, `theme_mode`, `locale`,
read through a `NotifierProvider`, never a global singleton
(`architecture.md` line 129). `drift_flutter` is already a dependency, so no new
package is needed.

Note the schema table in the plan (`phase-01-plan.md` §3.5) proposes `app_settings`
with those four columns. That is the doc's intent; adopting it is the owner's call,
not mine, because it contradicts the current freeze.

### 5.3 Honest handling of rows with no destination

Standing rules are explicit: **no dead buttons, controls must never be represented
as working unless implemented.** Three of the five Settings rows have no screen
behind them. The repository already has an established, tested pattern for this:
`NotAvailableScreen`, used by Library, Notifications and all six Tools modules, with
copy that states plainly what does not exist.

So the rows are not a design problem — they are a consistency question:
route them to `NotAvailableScreen` with honest copy (matching every existing
precedent), or omit them. Omitting would contradict the approved reference more than
routing honestly would. **Recommendation: keep all five rows, route the three
unbuilt ones to `NotAvailableScreen`.** Decision required (D5) because it means the
Settings screen shows three destinations that lead to "not yet".

### 5.4 First-launch gating

Onboarding must appear once, on first launch, and never again. That is a persisted
fact — so it depends on D1 as well. Without persistence, the only options are
"show every launch" (unacceptable) or "never show" (defeats the batch).

Router implication: onboarding must sit **above** the `ShellRoute` — it is not a
tab, and the user must not be able to reach Home without passing or skipping it.
That is a structural change to `app_router.dart`, but additive: the shell routes
stay untouched, a redirect or a top-level route is added. **No redesign.**

### 5.5 Test obligations

The baseline is 201 tests, all passing, and they must stay passing. Batch 4 must
add coverage for: first-launch gate (shown once, not shown after completion, Skip
and Get started and Continue all resolve), units selection persisting across a
restart, Settings rows navigating to their real destinations, text scale 200% and
320dp on all three screens without overflow, 48dp touch targets, and honest copy on
the three unbuilt rows. Estimated **+30 to +40 tests**, matching the density of
Batch 3 (47 new for three screens).

---

## 6. Missing functionality

### 6.1 Nothing implemented

| Screen | Implemented? |
|---|---|
| Welcome | no — does not exist |
| Units | no — does not exist |
| Settings | no — placeholder text only |

### 6.2 Missing infrastructure

- No `app_settings` table, no settings repository, no migration.
- No `core/units` layer (see §5.1).
- No `IconTile` shared component (§3.2).
- No radio-card or segmented-choice component.
- No first-run flag.

### 6.3 Missing assets

| Asset | Verdict |
|---|---|
| Welcome hero composite (bearing + reducer + motor on blueprint) | **genuine blocker.** Must be supplied, or a flagged substitute approved |
| Settings ghost gear render | missing; possibly derivable or substitutable |
| Units ruler illustration | no asset; **drawable** as a painter |

### 6.4 What I will not do

I will not regenerate artwork. Standing instruction is explicit that rights review
is outstanding on the six Tools files and that no artwork may be regenerated
without approval. `technical-debt.md` **TD-004** records that the mechanical assets
are owner-supplied with *"provenance and licence not cleared for commercial
release"* and are AI-generated. Fabricating a fourth image in that style would
compound an unresolved rights question with a new one.

There is also a documented precedent for the alternative: `asset_manifest.csv`
marker **P-19** (`blueprint-tile.webp`) was to be owner-supplied and never arrived,
and the project proceeded with a painter (`BlueprintOverlay`) instead — which now
serves Home and is reusable. The same approach applied to the Welcome hero would be
consistent with how this codebase has already handled a missing texture.

---

## 7. Decisions required before implementation

| # | Decision | Why it blocks | My recommendation |
|---|---|---|---|
| **D1** | **Permit the first database migration** to add `app_settings`, or choose an alternative store | Nothing can persist — units choice, first-run flag — without it. Directly contradicts the current schema freeze | Permit a minimal additive `app_settings` table; `schemaVersion` 1 → 2, no change to `Projects` |
| **D2** | Welcome hero: supply the composite, or approve a substitute | The reference cannot be matched without it | Approve a composed Flutter treatment built from the three existing renders on `BlueprintOverlay`, flagged as a substitute in the report |
| **D3** | Units ruler and Settings ghost gear: supply artwork, or approve schematic rendering | Both appear photographic in the references | Approve painters built from tokens for both; visually different from the reference, honestly reported |
| **D4** | Units depth: preference only, or preference + `core/units` | Determines whether Batch 4 builds a conversion layer with no consumer | Preference only, with a typed `UnitSystem` enum |
| **D5** | Settings rows without destinations: route to `NotAvailableScreen`, or omit | Affects whether the approved five-row reference is followed literally | Keep all five rows, route three to `NotAvailableScreen` |
| **D6** | Confirm Batch 4 is three screens (Welcome, Units, Settings), not four | The brief counted Onboarding and Welcome separately | Confirm the collapse |

**D1 is the hard blocker.** D2 and D3 change what can honestly be claimed visually.
D4 and D5 shape scope. D6 is bookkeeping.

---

## 8. Reference integrity note

`docs/design/approved_visual_references.md` is **stale and should not be used as the
authority for this batch**. It is dated 2026-12-12; the codebase moved on
2026-12-13. Specifically it:

- lists **Onboarding as "NOT covered"** in its §4.2 table, while `Welcome_Units_V2`
  exists in the same repository and three later documents call it accepted;
- describes Settings with an Appearance row that the project has since decided to
  hide;
- counts a **62-screen inventory** where `Screen_Inventory.md` now documents **93
  review views**.

Authority for this audit, in order: `docs/final-design/` (Design_System,
Screen_Specifications, Screen_Inventory, and the reference images themselves) →
`docs/product/PRD.md` → `docs/architecture/architecture.md` → this document. The
older register is superseded. **Recommendation:** have `approved_visual_references.md`
marked superseded or updated, so the next batch does not re-litigate this.

---

## 9. Preserved baseline

Recorded so Batch 4 cannot silently regress it:

| Item | Value |
|---|---|
| Verified commit | `b9f0d9905204640b5ad3734e3cc77196d88353f1` |
| Actions run | `49236546537` — success |
| Analyzer | zero issues |
| Tests | 201 passed, 0 failed |
| Schema | `Projects(id, name, createdAt, updatedAt, deletedAt)`, `schemaVersion` 1 |
| Approved screens | Home, Tools — must not change |
| Verification authority | GitHub Actions, pinned Flutter 3.50.3 |

---

## 10. What happens next

This document stops here. On the six decisions in §7 — D1 critically — implementation
scope can be written and approved. **No screen will be designed, no production file
touched, and no Batch 4 work begun until that approval is given.**

Device verification of Batch 3 remains consolidated into the Phase 01 milestone, as
directed.
