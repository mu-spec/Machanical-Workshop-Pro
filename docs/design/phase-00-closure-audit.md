# Phase 00 — Closure Audit

**Date:** 2026-12-12 · **Purpose:** audit every remaining Phase 00 requirement against the Master PRD,
record the supplied asset review, and list what is deferred.

---

## 1. PRD Phase 00 requirements — audited

Source: `docs/product/PRD.md` → `IMPLEMENTATION / PHASE 00`.

### Build requirements

| # | Requirement (PRD) | Status | Evidence |
|---|---|---|---|
| 1 | Reference board from Carbon, Phosphor, Onshape, premium industrial tools | ✅ | review doc §01; superseded in part by the owner's own reference |
| 2 | Document what is borrowed as a principle, not copied as UI | ✅ | review doc §01 table |
| 3 | Verify asset and font licences | ✅ | OFL 1.1 (Manrope), Apache 2.0 (Material Symbols). Production artwork rights now **stated by owner** as AI-generated / pending review |
| 4 | Deliver visual direction | ✅ | white-and-blue, approved D1 |
| 5 | Exact colour tokens | ✅ | `tokens.md` §1, 31 sampled · 9 derived · 1 approved |
| 6 | Typography | ✅ | `tokens.md` §2, corrected to owner ramp |
| 7 | Icon family | ✅ | Material Symbols Rounded (D4) + custom mechanical pictograms |
| 8 | Six render samples | ✅ **superseded** | owner supplied real Home artwork (3 heroes + 1 thumbnail); the AI samples are now `docs`-only relics |
| 9 | Navigation defined | ✅ | four destinations, corrected active/inactive specification |
| 10 | High-fidelity Home | ✅ | Home batch plan `home-batch-plan.md` |
| 11 | High-fidelity Tools | ⚠ **deferred** | Tools is a later batch |
| 12 | High-fidelity Bearing Finder | ⚠ **deferred** | Phase 02 |
| 13 | High-fidelity Fabrication | ⚠ **deferred** | Phase 04 |
| 14 | High-fidelity Cut Plan | ⚠ **deferred** | Phase 05 |
| 15 | High-fidelity Project | ⚠ **deferred** | Phase 06 |
| 16 | Product ID defined | ✅ | `com.mwp.workshop` (D9) |
| 17 | Android support defined | ✅ | minSdk 24, targetSdk 36, arm64-v8a only |
| 18 | Asset budget defined | ✅ | `tokens.md`/manifest; base ≤45 MB target |
| 19 | Database sources defined | ❌ **BLOCKED** | no licensed catalog source — blocker B1 |
| 20 | Screen inventory | ✅ | 62 screens, `screen_inventory.md` |
| 21 | Technical validation matrix | ✅ | review doc §13, `reconciliation` |
| 22 | Home ≤ 3 task cards | ✅ | exactly 3 |

### Acceptance gate

| Gate (PRD) | Status |
|---|---|
| Owner approves visual board and screen hierarchy | ✅ approved 2026-12-12 |
| No generic template design | ✅ |
| Home has no more than three main task cards | ✅ |
| Assets crisp, consistent, licence-tracked | ⚠ **qualified** — see §2 |
| Accessibility checks and 320dp layout demonstrated | ❌ **cannot demonstrate** — no rendering capability in this workspace; design-time assertions only |
| Unresolved data licensing and formula sources listed as blockers | ✅ |

### Phase 00 instruction

| Requirement | Status |
|---|---|
| Research and present design reference links, moodboard, original/licensed asset samples, tokens, screen prototypes | ✅ |
| Do not begin production feature coding | ✅ zero `.dart` files |
| Do not invent missing catalog data | ✅ |
| Record decisions in `docs/design/` and `docs/product/` | ✅ |
| Obtain owner approval before continuing | ✅ obtained; closure pending this audit |

---

## 2. Supplied asset review — technical verification performed

Four files received. Each was opened, decoded and measured. **This is what was actually checked.**

### 2.1 Alpha channel — the critical question

An asset that merely *looks* cut-out but carries an opaque black background would fail the moment it
sits on a blue gradient. Verified by alpha histogram:

| File | Size | Format | Corner alpha | Transparent px | Verdict |
|---|---|---|---|---|---|
| `hero-find-a-part.webp` | 600×600 | WebP RGBA | 0,0,0,0 | **50.1 %** | ✅ true cut-out |
| `hero-fabricate.webp` | 600×600 | WebP RGBA | 0,0,0,0 | **50.8 %** | ✅ true cut-out |
| `hero-diagnose.webp` | 600×600 | WebP RGBA | 0,0,0,0 | **51.7 %** | ✅ true cut-out |
| `project-thumb-reducer.webp` | 400×280 | WebP RGBA | 0,0,0,0 | **57.7 %** | ✅ true cut-out |

### 2.2 Composite test on the real card gradient

Each hero was composited onto the approved 135° card gradient at 180×132dp @2× and inspected.
**Result: all three sit correctly.** No black box, no white halo, clean silhouettes. Evidence:
`docs/design/references/_hero-on-gradient-check.png`.

Edge-fringe measurement: semi-transparent boundary pixels average RGB ≈ (33,34,34) for the steel
parts and (14,24,42) for the motor — i.e. a dark fringe, not a white one. Against the dark blue card
this is invisible. **It would be visible on a white surface**, which matters for the Projects list
thumbnail and Project detail hero (see §2.4).

### 2.3 Framing and resolution

| File | Subject bbox | Frame fill | Edge contact | Centring |
|---|---|---|---|---|
| find-a-part | 445×526 | 74 % W, 88 % H | none | centred |
| fabricate | 524×454 | 87 % W, 76 % H | none | centred |
| diagnose | 528×460 | 88 % W, 77 % H | none | centred |
| project-thumb | 271×234 | 68 % W, 84 % H | none | centred (in a 400×280 frame) |

No clipping. Consistent internal padding of ≈6–12 % on the long axis.

**Effective resolution at the 112dp card slot:**

| Density | Pixels needed | Available | Headroom |
|---|---|---|---|
| @2× | 224 px | 600 px | 2.68× ✅ |
| @3× | 336 px | 600 px | 1.79× ✅ |

Sufficient. Note the 600×600 export is **not** a 2×/3× asset set — it is a single @3×-capable size.
Flutter will downscale; acceptably, because the images are already sharp.

### 2.4 Visual-weight consistency

Rendered inside an identical 112dp square with `BoxFit.contain`, the three subjects occupy:

| Hero | Rendered footprint | Subject area |
|---|---|---|
| find-a-part | 95×112 dp | 10 612 dp² |
| fabricate | 112×97 dp | 10 868 dp² |
| diagnose | 112×98 dp | 10 928 dp² |

Spread is **3 %** — visually consistent. The differing aspect ratios (the bearing is taller than it is
wide; the reducer and motor are wider than tall) mean the *footprints* differ even though the
*areas* match. That is correct behaviour for `contain` and will read as deliberate.

### 2.5 Colour harmony with the brand

| Asset | Dominant colour | Distance to brand `#0057B8` | Verdict |
|---|---|---|---|
| motor housing | `#1059BD` | 17 (very close) | ✅ harmonious |
| bearing steel | `#8E8D8D` neutral | — | ✅ no clash |
| reducer steel | `#878381` neutral | — | ✅ no clash |

The motor's painted blue sits almost on the brand blue. Against the blue card gradient it will
partially merge at the silhouette edge — **acceptable and consistent with the owner's reference**,
where the motor is also blue on blue.

### 2.6 Reference parity

`Mechanical Workshop Pro UI Showcase.webp` vs the original `.png`: mean absolute pixel difference
**2.23**, max 86 — same content, recompressed. No visual change. Both retained; the PNG stays the
authoritative reference.

### 2.7 Asset verdicts

| Asset | Verdict |
|---|---|
| `hero-find-a-part.webp` | ✅ **accepted** for Home. Open (non-sealed) bearing with brass cage — matches the reference's bearing more closely than the sealed spec it supersedes. |
| `hero-fabricate.webp` | ✅ **accepted**. Welded concentric reducer, realistic TIG bead with heat tint, correct fabrication geometry. |
| `hero-diagnose.webp` | ✅ **accepted**. Complete industrial motor (not the cut-away previously specified — superseded per owner instruction). |
| `project-thumb-reducer.webp` | ⚠ **accepted with a limitation** — see below. |

---

## 3. Defects and limitations found

### 3.1 `project-thumb-reducer.webp` — resolution shortfall at 3×

400×280 px. Fine for the 64dp Projects-list thumbnail (@3× needs 192 px) and fine at 160dp @2×
(needs 320 px). **Insufficient for a 160dp hero at @3×**, which needs 480 px. Maximum hero width at
@3× is **133 dp**.

**Recommendation:** use it at ≤128dp in Phase 01/06, or request a larger export. Not a Phase 01
blocker — the Home recent-row thumbnail is 40dp and needs only 120 px @3×.

### 3.2 All four assets are declared **AI-generated source, usage review pending**

This is the owner's own manifest, and it is the single most important item in this document.

Every hero on the Home screen is AI-generated artwork whose provenance and rights are **not yet
reviewed**. That is not a technical defect and I cannot resolve it. It is recorded as blocker **B8**
and must be cleared before any store submission. Until cleared, the assets are usable for
development and visual approval, and **not** releasable.

### 3.3 `logo-mark.svg` was listed in the manifest but **not attached**

The manifest row exists (`logo-mark.svg`, vector, 1182 bytes, "Original programmatic vector draft",
usage review pending). The file is **not present** in the uploads directory or anywhere on the
filesystem — verified by a full-filesystem search.

The only logo available for reference is the small mark inside the UI Showcase image, examined at
8× and 10× magnification.

### 3.4 Logo assessment — the reference mark vs the reference requirement

From `logo-review@8x.png` / `@10x.png`, the mark in the approved UI reference is a **blue gear ring
with a crescent/hook form inside**, roughly 32×32 px in the composite.

Assessment against the Phase 01 asset request (`P1-B01`):

| Requirement | Observed | Verdict |
|---|---|---|
| Legible at 24dp | At 24dp the composite mark is ≈24 physical px. Its inner crescent and gear teeth are at the limit of legibility | ⚠ borderline |
| Two colours maximum | Gear in mid-blue, inner form lighter; heavy dark outline | ⚠ outline dominates at small size |
| No gradient/bevel | Appears flat, with a hard dark stroke | ✅ |
| Recognisably mechanical | Reads as a gear | ✅ |
| Communicates the product | A gear alone is a very common motif; the reference's crescent is ambiguous at small size | ⚠ weak differentiation |

**My assessment: the mark in the reference is serviceable but not strong.** At 24dp the interior
detail collapses into a blob, and a plain gear has poor distinctiveness against other engineering
apps. This is a *visual quality* observation, offered as requested — the decision is yours.

**I have not approved it, and cannot** — the SVG was not supplied, so I have only examined a
downscaled raster inside a screenshot. No vector file was inspected.

### 3.5 Framing compared with the owner's reference

In the reference, the card artwork occupies roughly the **right 45–50 %** of the card and bleeds off
the right edge. The supplied assets are full-square compositions with the subject centred and
6–12 % padding. Used as-is in a 112dp slot anchored right, they will read **slightly smaller and
more inset** than the reference.

**Options for the Home batch:**

| Option | Effect |
|---|---|
| **A (recommended)** | Use `BoxFit.contain` in a 112dp slot, anchored right with an 8dp right inset. Subject appears marginally smaller than the reference. Zero asset work. |
| B | `BoxFit.cover` in a taller slot so the artwork bleeds past the right edge as in the reference. Risks clipping the motor's shaft or the bearing's rim. |
| C | Request re-crops from the 1254×1254 natives with the subject shifted left and scaled up ~12 %, so the bleed matches the reference exactly. |

C is the only option that matches the reference precisely. It requires the owner to re-export.

---

## 4. Manifest reconciliation

The owner's `home-asset-manifest.csv` (5 rows) and my project manifest (58 rows) are now merged.
Reconciliation rules applied:

1. Owner-supplied rows **replace** my speculative rows for the same asset ID, retaining my technical
   specification columns and adopting the owner's provenance fields.
2. Owner's `readiness` and `provenance_rights` values are carried **verbatim** — I do not upgrade an
   asset's status.
3. My `production_ready` column now reflects the owner's status: `Candidate — owner approval pending`
   becomes **`NO`** in my schema, because pending ≠ ready.
4. Two spec changes recorded: the bearing is **open, not sealed**; the motor is **complete, not
   cut-away**. Both supersede my earlier written spec, per owner instruction.

Updated rows: `A-01`, `A-02`, `A-03`, `A-08`, `B-01`. Full detail in `asset_manifest.csv`.

---

## 5. Remaining blockers

| ID | Blocker | Severity | Blocks |
|---|---|---|---|
| **B1** | No licensed bearing/fastener/seal/belt catalog | Critical | Phase 02 |
| **B2** | No named technical reviewer | Critical | Every engineering module sign-off |
| **B3** | No bespoke mechanical pictograms (P-01…P-18) | High | Visual finality of every tool tile |
| **B4** | No licensed GLB models | High | Phase 08 |
| **B5** | `logo-mark.svg` not supplied; mark at 24dp unverified | High | Header, splash, launcher |
| **B6** | Formula sources with edition/date | High | Phase 03 |
| **B7** | Fault-tree content | High | Phase 07 |
| **B8** | **All Home artwork is AI-generated, usage review pending** | **Critical for release** | Store submission |
| **B9** | `project-thumb-reducer` insufficient at @3× for a hero | Low | Phase 06 hero only |
| **B10** | 16 KB page-size alignment unverified | Medium (Feb 2027) | Play submission |
| **B11** | No dark-theme reference (Appearance row hidden, D6) | Low | Dark mode |

---

## 6. Requirements proposed for deferral

Explicitly listed, per instruction, with the phase that picks each up.

| Deferred item | Deferred to | Reason |
|---|---|---|
| Tools screen high-fidelity implementation | Batch 2 of Phase 01 | Home-only first batch |
| Bespoke tool pictograms (P-01…P-06) | Batch 2 | Not needed by Home |
| Calculator pictograms (P-07…P-17) | Phase 03 | Calculator screens don't exist |
| Battery of material swatches (A-10…A-17) | Phase 03 | Library screens don't exist |
| Bearing/fastener/seal match thumbnails (A-18…A-20) | Phase 02 | Finder screens don't exist |
| Bolt hero, motor cut-away hero (A-05, A-06) | Phases 02, 07 | Those screens don't exist |
| Blueprint tile (P-19) | Batch 2 or later | Only used behind photographic heroes |
| Empty-state illustrations (P-20) | Batch 2 | Home needs one only; specified separately |
| Ghost header art (A-09) | Later | Enhancement, not structural |
| All GLB models (M-01…M-04) | Phase 08 | No 3D surface until then |
| Launcher icon + splash (B-02, B-03) | Pre-release | Derived from logo once approved |
| Dark theme | Later phase | No approved reference |
| 45 screens without references | Their own phases | Owner decision D7 |
| 320dp / 200% rendering evidence | Owner's device | Cannot render here |

**Nothing deferred is removed from scope.** Each item retains its phase assignment in the manifest.

---

## 7. Statements I am not making

To be explicit about what this audit does **not** establish:

- The assets have **not** been rendered by Flutter. They were composited with Python/PIL to test
  alpha and layout behaviour. Flutter's WebP decode path, `cacheWidth` behaviour and GPU compositing
  are **unverified**.
- The logo has **not** been inspected as a vector — only as a downscaled raster inside a screenshot.
- 24dp legibility of anything has **not** been verified on a physical device.
- No contrast ratio was tool-measured.
- No build, analyze, test, emulator or device run was performed at any point.

---

## 8. Closure recommendation

Phase 00's **design and documentation obligations are met**. The gate item that cannot be met here is
demonstrated accessibility/320dp rendering, which requires a build — outside this workspace by rule.

**Recommendation: close Phase 00** and authorise the Home batch, with B5 (logo) resolved first or
explicitly accepted as pending. B8 must be cleared before release, not before development.
