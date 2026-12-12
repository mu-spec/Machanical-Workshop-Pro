# Phase 01 — Prioritised Graphical Asset Request

**For the owner.** This supersedes the broad asset request. It asks **only** for the artwork that
Phase 01 physically needs. Everything else waits for its own phase.

**Phase 01 scope reminder:** app shell, theme, components, four-destination navigation, projects
with persistence, backup/restore, settings, search skeleton. **No parts catalog, no calculators, no
fabrication, no 3D.**

---

## A. MANDATORY — required before Phase 01 can begin (6 assets)

Phase 01's screens cannot be built to the approved standard without these six. Two are brand, four
are screen heroes.

| # | ID | Filename | Screen | Placement |
|---|---|---|---|---|
| 1 | `P1-A01` | `hero-find-a-part.webp` | **Home** | Task card 1, artwork slot right, 112×112dp |
| 2 | `P1-A02` | `hero-fabricate.webp` | **Home** | Task card 2, artwork slot right, 112×112dp |
| 3 | `P1-A03` | `hero-diagnose.webp` | **Home** | Task card 3, artwork slot right, 112×112dp |
| 4 | `P1-A04` | `project-thumb-reducer.webp` | **Home** (recent row) + **Projects** (card thumb) + **Project detail** (hero) | 64dp thumb / 120dp hero |
| 5 | `P1-B01` | `logo-mark.svg` (+ PNG @1x/2x/3x) | **Header** on every screen, splash, launcher | 32dp in header |
| 6 | `P1-B02` | launcher icon set | Android launcher | adaptive icon |

### Full specification per asset

---

#### 1 · `P1-A01` — `hero-find-a-part.webp`

| Field | Specification |
|---|---|
| **Asset ID** | P1-A01 |
| **Filename** | `hero-find-a-part.webp` |
| **Intended screen** | Home dashboard |
| **Intended placement** | Task card 1 ("Find a Part"). Right-hand artwork slot, vertically centred, permitted to bleed 8dp past the card's right edge and clipped by the 18dp radius. |
| **Mechanical object** | Single **sealed deep-groove ball bearing**, 6204 proportions (20 × 47 × 14 mm). |
| **Camera angle** | Three-quarter view, axis rotated ≈30° toward the viewer so both the sealed face and the outer diameter are visible. Lens ≈ 50 mm equivalent, minimal perspective distortion. |
| **Lighting** | Large soft key from upper-left ≈40° elevation; broad neutral fill from the right; subtle cool rim on the top edge. No hard specular hotspot, no visible light source. |
| **Composition** | Object centred in frame, occupying ≈70% of the square. Generous margin on all sides so the card crop never clips it. Contact shadow soft and elliptical, directly beneath, ≈15% opacity. |
| **Background** | **Fully transparent.** No backdrop, no floor, no gradient. The card's blue gradient shows through. |
| **Master resolution** | 2000 × 2000 px, 16-bit if available |
| **Production resolution** | 600 × 600 px @1×, plus @2× (1200) and @3× (1800) |
| **Aspect ratio** | 1:1 |
| **File format** | WebP with alpha (primary). PNG master retained separately. |
| **Required visual appearance** | Brushed steel outer race with fine turning marks; dark charcoal rubber seal on the visible face; brass or nickel cage glimpsed through the gap; visible ball track; machined inner bore. Clean alpha edges — no white halo, no fringing. **Designation area left blank** — no etched part numbers. |
| **Reference crop** | `docs/design/references/crops/01-home.png` — the bearing in card 1 |
| **Text/diagrams in artwork** | **Excluded.** No text, no dimension lines, no logos, no watermarks. All labelling is rendered by Flutter. |

---

#### 2 · `P1-A02` — `hero-fabricate.webp`

| Field | Specification |
|---|---|
| **Asset ID** | P1-A02 |
| **Filename** | `hero-fabricate.webp` |
| **Intended screen** | Home dashboard |
| **Intended placement** | Task card 2 ("Fabricate"), same artwork slot as P1-A01. |
| **Mechanical object** | **Fabricated concentric conical reducer** in 3 mm mild steel. |
| **Camera angle** | Three-quarter, large end down, seam rotated toward the camera so the weld bead is visible. ≈50 mm equivalent. |
| **Lighting** | Identical rig to P1-A01 — same key, same fill, same rim. Consistency across the three cards is mandatory. |
| **Composition** | Centred, ≈70% of frame, soft elliptical contact shadow beneath. |
| **Background** | **Fully transparent.** |
| **Master resolution** | 2000 × 2000 px |
| **Production resolution** | 600 × 600, plus @2× and @3× |
| **Aspect ratio** | 1:1 |
| **File format** | WebP with alpha |
| **Required visual appearance** | Brushed steel with visible TIG weld bead along the seam and light heat tint; slight mill scale on the outer face; clean laser-cut top edge. Must be a geometry a real fabricator would recognise — **no impossible welds**, no decorative seams. |
| **Reference crop** | `01-home.png` — the conical reducer in card 2 |
| **Text/diagrams in artwork** | **Excluded.** |

---

#### 3 · `P1-A03` — `hero-diagnose.webp`

| Field | Specification |
|---|---|
| **Asset ID** | P1-A03 |
| **Filename** | `hero-diagnose.webp` |
| **Intended screen** | Home dashboard |
| **Intended placement** | Task card 3 ("Diagnose"), same artwork slot. |
| **Mechanical object** | **Industrial three-phase electric motor**, cut away through the stator housing. |
| **Camera angle** | Three-quarter, shaft pointing toward camera-left. ≈50 mm equivalent. |
| **Lighting** | Same rig as P1-A01/A02. |
| **Composition** | Centred, ≈70% of frame, contact shadow beneath. |
| **Background** | **Fully transparent.** |
| **Master resolution** | 2000 × 2000 px |
| **Production resolution** | 600 × 600, plus @2× and @3× |
| **Aspect ratio** | 1:1 |
| **File format** | WebP with alpha |
| **Required visual appearance** | Housing in a deep industrial blue consistent with the brand family; copper stator windings clearly visible in the cut-away; laminated stator stack; machined shaft with keyway; terminal box. |
| **Reference crop** | `01-home.png` — the blue motor in card 3 |
| **Text/diagrams in artwork** | **Excluded.** No nameplate data, no rating text. |

---

#### 4 · `P1-A04` — `project-thumb-reducer.webp`

| Field | Specification |
|---|---|
| **Asset ID** | P1-A04 |
| **Filename** | `project-thumb-reducer.webp` |
| **Intended screens** | Home (recent-project row, 40dp). Projects list (card thumbnail, 64dp). Project detail (hero, 160dp). |
| **Intended placement** | Left of the row text; above the detail metadata card. |
| **Mechanical object** | The same **conical reducer** as P1-A02. Reusing one object across Home → Projects → Detail is what makes the app feel coherent. |
| **Camera angle** | Three-quarter, large end down, slightly softer angle than the card version. |
| **Lighting** | Same rig, **lower contrast** than the card hero, because this sits on white and needs a gentler presence. |
| **Composition** | Centred, ≈65% of frame, soft contact shadow. |
| **Background** | **Fully transparent.** |
| **Master resolution** | 2000 × 1400 px |
| **Production resolution** | 400 × 280 (detail hero) and 160 × 160 (thumbnail), plus @2×/@3× |
| **Aspect ratio** | 10:7 |
| **File format** | WebP with alpha |
| **Required visual appearance** | Same object, same material and finish as P1-A02. Must read clearly at 40dp. |
| **Reference crop** | `06-project-detail.png` (hero) and `09-projects.png` (card thumb) |
| **Text/diagrams in artwork** | **Excluded.** |

> **Note on sample projects.** The reference shows three sample projects (Reducer R-204, Hopper
> H-110, Duct Elbow E-90). Phase 01 ships **no fabricated projects**. One thumbnail is requested so
> a *user-created* project can display an image; if the owner prefers, this can be deferred and
> Phase 01 shows a neutral document glyph instead. **This is the only mandatory asset that can be
> deferred without blocking the build** — see §C.

---

#### 5 · `P1-B01` — `logo-mark.svg`

| Field | Specification |
|---|---|
| **Asset ID** | P1-B01 |
| **Filename** | `logo-mark.svg` + `logo-mark@1x.png`, `@2x.png`, `@3x.png` |
| **Intended screen** | App header on all four destinations; splash screen; launcher icon source |
| **Intended placement** | Left of the wordmark in the header, 32 × 32dp. |
| **Mechanical object** | The mark in the reference: a **gear ring enclosing a wrench/spanner**, in brand blue. |
| **Camera angle** | Flat vector — 2D, no perspective. |
| **Lighting** | Flat two-colour vector. Subtle two-tone allowed (blue + lighter blue) but no gradients beyond that, no bevels. |
| **Composition** | Square, optically centred, with padding so it reads at 24dp. |
| **Background** | **Transparent.** |
| **Master resolution** | Vector (SVG). Raster exports at 512, 1024 px. |
| **Production resolution** | 32dp header, 96dp splash, 512dp store |
| **Aspect ratio** | 1:1 |
| **File format** | SVG (primary), PNG (fallback) |
| **Required visual appearance** | Must be **legible at 24dp** — the gears in the reference are tiny; the production mark should simplify tooth count if necessary rather than turn to mush at small size. Two colours maximum. |
| **Reference crop** | `01-home.png` — top-left header mark |
| **Text/diagrams in artwork** | **Excluded.** Wordmark is Flutter text, not part of the image. |

---

#### 6 · `P1-B02` — Android launcher icon

| Field | Specification |
|---|---|
| **Asset ID** | P1-B02 |
| **Derived from** | P1-B01 |
| **Intended screen** | Android launcher / app drawer |
| **Placement** | System-managed |
| **Required layers** | Adaptive icon: **foreground** 108 × 108dp (artwork inside the 66dp safe zone), **background** 432 × 432dp (solid `#0057B8` or a very subtle radial). Optional **monochrome** layer for themed icons. |
| **Background** | Background layer is the blue field; foreground transparent. |
| **File format** | Android vector drawable (XML) preferred; PNG fallback at mdpi→xxxhdpi |
| **Required visual appearance** | The gear/wrench mark centred, sized so it survives the launcher's circular, squircle and rounded-square masks. |
| **Text in artwork** | **Excluded.** |

---

## B. DEFERRED — needed in later phases, NOT for Phase 01

Requesting these now would be wasted effort; each belongs to the phase that renders it.

| Defer to | Assets | Why not now |
|---|---|---|
| **Phase 02** — Identify | Bearing face-on hero with clean silhouette for annotation (A-04); match thumbnails for bearing/fastener/seal variants; bolt hero (A-05) | No finder screens exist in Phase 01 |
| **Phase 03** — Calculators | 11 calculator tile pictograms (P-07…P-17) | Calculator screens not built |
| **Phase 04** — Fabrication | Pattern type illustrations, flat-pattern artwork | Not built |
| **Phase 05** — Optimiser | Stock/pipe/tube renders | Not built |
| **Phase 06** — Projects & quotes | Customer/machine thumbnails | Not built |
| **Phase 07** — Doctor | Motor cut-away hero on blueprint ground (A-06) | No diagnostics in Phase 01 |
| **Phase 08** — 3D library | All GLB models; material macro swatches | No 3D in Phase 01 |
| **Phase 10** — Release | Feature graphic, store screenshots | Pre-release |

### The four Tools-screen pictograms — deliberate judgement call

The Tools screen in Phase 01 shows **only groups that actually work**, which is four items:
**Part Identifier, Fabrication, Calculators, Library/3D**. Per the PRD, unbuilt tools are hidden.

Two options, and this needs your decision:

| Option | Consequence |
|---|---|
| **B-opt-1 (recommended)** | Phase 01 Tools screen renders the four groups using **Material Symbols Rounded glyphs in `blue600` inside the standard `IconTile`** — consistent, obviously system icons, no pretence of being bespoke art. When custom pictograms arrive in Phase 02+, tiles are swapped with no layout change. |
| **B-opt-2** | You supply **four** pictograms now (P-01 Calculators, P-02 Part Identifier, P-03 Fabrication Tools, P-05 Materials). Phase 01 Tools screen is visually final. |

Both are honest. Option 1 defers four assets; Option 2 makes one screen perfect now.

---

## C. Summary of what Phase 01 truly needs

| Priority | Count | Assets |
|---|---|---|
| **Blocking** | **4** | P1-A01, P1-A02, P1-A03 (home heroes) + P1-B01 (logo mark) |
| **Strongly preferred** | 1 | P1-A04 (project thumbnail) |
| **Needed for publishing** | 1 | P1-B02 (launcher icon) — can be derived later, not build-blocking |
| **Your choice** | 4 | Optional Tools pictograms (§B) |

**Four assets** unblock Phase 01. That is the entire request.

---

## D. Delivery format

For each asset, please supply:

| Field | Example |
|---|---|
| File | `hero-find-a-part.webp` (+ PNG master separately) |
| Source file | `hero-bearing.blend` — masters stay outside the app bundle |
| Author | studio / artist |
| Licence | "Project-owned" |
| Date | 2026-12-12 |
| Notes | e.g. "cage is nylon, not brass" |

Drop them in `assets/img/` (production sizes) and `masters/` (originals). I will record each in
`asset_manifest.csv` with its provenance before it is used in a screen.

---

## E. If an asset is delayed

Phase 01 can be **built** against the interface without it, but not **finished**. Rules I will
follow:

- A missing asset becomes a labelled neutral block (`surface100` rectangle with a centred
  Material Symbol), flagged in code as `// PENDING ASSET — P1-A01` and listed in the report.
- **No AI-generated render, stock photo or inferior graphic is ever substituted.**
- The phase is reported as incomplete on visual grounds, regardless of whether the code builds.

**Quality is not traded for schedule.**
