# Asset Manifest — Mechanical Workshop Pro

**Status:** Phase 00 finalisation. No asset below is production-ready unless `production_ready = YES`
**Reference:** `docs/design/approved_visual_references.md`
**Rule:** an asset without a documented source and licence cannot ship. A missing asset is
reported, never substituted with something inferior.

---

## A. Read this first — the honest summary

The approved reference contains **high-quality 3D mechanical renders** that are the single largest
visual dependency in the entire product. Every dashboard card, every finder hero, every material
row and every match thumbnail needs one.

| Category | Count needed | Available to us now | Gap |
|---|---|---|---|
| Hero 3D renders (transparent cut-out) | 28 | 6 (Phase 00 AI samples, **direction only**) | 22 + rights for the 6 |
| Custom UI pictograms (2.5D tile icons) | 20 | 0 | 20 (owner or P3 plan) |
| Thread profile illustrations | 4 | 0 | 4 |
| Material swatch renders | 8–12 | 0 | all |
| Engine illustrations (motor, pump, gearbox) | 6 | 0 | all |
| App icon / logo mark | 1 | 0 | 1 (owner) |
| Blueprint texture, empty-state art | 4 | 0 | 4 |
| Interactive GLB models | 10–20 | 0 | licensed source needed |
| Fonts | 1–2 | identified, licence clear | 0 | 
| Icon font | 1 | identified, licence clear | 0 |

**Bottom line: the typography and icon *systems* are solved. The mechanical artwork is not, and it
is the thing that makes the reference look premium.** Without it, no screen can honestly claim to
match the approved standard.

---

## B. Resolved — typography & icons

| ID | Asset | Format | Licence | Status |
|---|---|---|---|---|
| F-01 | **Manrope** 400/500/600/700/800 | TTF | SIL OFL 1.1 — commercial bundling permitted, ship licence text | ✅ Cleared, to vendor |
| F-02 | **JetBrains Mono** 400/600 (only if Option B chosen for numerics) | TTF | SIL OFL 1.1 | ⏸ Pending owner choice |
| I-01 | **Material Symbols Rounded** variable font | TTF | Apache 2.0 — no attribution required | ✅ Cleared |
| I-02 | `material_symbols_icons` Flutter package | Dart | Apache 2.0 / package BSD | ✅ Cleared, verified maintained |

---

## C. Asset inventory — required production assets

Columns: intended screen · purpose · required appearance · master px · production px · aspect ·
background · format · est. size · source · readiness.

### C1. Dashboard task-card renders (3) — highest priority

| ID | Screen | Purpose | Required appearance | Master | Prod | Aspect | BG | Format | Est. | Readiness |
|---|---|---|---|---|---|---|---|---|---|---|
| A-01 | Home / Find a Part | hero cut-out | Sealed deep-groove ball bearing, ¾, brushed steel + dark seal, brass cage visible | 2000×2000 | 600×600 @2x/3x | 1:1 | transparent | WebP α | 60–90 KB | ❌ Need production |
| A-02 | Home / Fabricate | hero cut-out | Fabricated conical reducer, TIG seam visible, brushed steel, ¾ | 2000×2000 | 600×600 | 1:1 | transparent | WebP α | 70–100 KB | ❌ |
| A-03 | Home / Diagnose | hero cut-out | Cut-away blue industrial motor, copper windings, machined shaft, ¾ | 2000×2000 | 600×600 | 1:1 | transparent | WebP α | 70–100 KB | ❌ |

### C2. Finder / feature heroes (6)

| ID | Screen | Purpose | Appearance | Master | Prod | Format | Readiness |
|---|---|---|---|---|---|---|---|
| A-04 | Bearing Finder | dimension hero | Sealed bearing, face-on ¾, clean edges for annotation overlay | 2000×2000 | 800×800 | WebP α | ❌ |
| A-05 | Bolt & Thread | full-bleed hero | Galvanised bolt + nut on blueprint ground, top-down ¾ | 2400×1600 | 1200×800 | WebP | ❌ |
| A-06 | Machine Doctor | full-bleed hero | Electric motor cut-away on blueprint ground | 2400×1600 | 1200×800 | WebP | ❌ |
| A-07 | 3D Viewer | panel art (interim) | Bearing close-up with gold cage — replaced by live GL in Phase 08 | 1600×1600 | 800×800 | WebP | ❌ interim ok |
| A-08 | Project detail | hero | Conical reducer, softer lighting, contact shadow | 2000×1400 | 900×630 | WebP α | ❌ |
| A-09 | Material Library header | ghost art | Gear train at 8% opacity | 1600×1200 | 800×600 | WebP | ❌ |

### C3. Material swatch renders (8)

| ID | Screen | Purpose | Appearance | Master | Prod | Format | Readiness |
|---|---|---|---|---|---|---|---|
| A-10 | Material Library | row thumb | Steel sections (square tube + I-beam) | 800×800 | 240×240 | WebP α | ❌ |
| A-11 | Material Library | row thumb | Aluminium extrusions | 800×800 | 240×240 | WebP α | ❌ |
| A-12 | Material Library | row thumb | Copper pipes | 800×800 | 240×240 | WebP α | ❌ |
| A-13 | Material Library | row thumb | PVC/HDPE pipes | 800×800 | 240×240 | WebP α | ❌ |
| A-14–17 | Material detail | macro swatch | Brushed / anodised / patina / matte surfaces | 800×800 | 320×320 | WebP | ❌ |

### C4. Match thumbnails (5)

| ID | Screen | Appearance | Prod | Format | Readiness |
|---|---|---|---|---|---|
| A-18 | Matches | Bearing family variants (open, 2RS, ZZ, tapered, thrust) | 200×200 ×5 | WebP α | ❌ |
| A-19 | Matches (fasteners) | Bolt/screw profile thumbs | 200×200 | WebP α | ❌ |
| A-20 | Matches (seals) | O-ring, oil seal | 200×200 | WebP α | ❌ |

### C5. UI pictograms (20) — the second-biggest gap

These are the coloured 2.5D tiles in Tools and Calculators. **No icon font on earth provides them.**

| ID | Label | Description | Format | Readiness |
|---|---|---|---|---|
| P-01 | Calculators | Calculator with blue display | SVG | ❌ |
| P-02 | Part Identifier | Bearing ring with balls, stylised | SVG | ❌ |
| P-03 | Fabrication Tools | Stacked sheet plates, shaded | SVG | ❌ |
| P-04 | Cutting Optimizer | Spur gear with saw cut | SVG | ❌ |
| P-05 | Materials Library | Isometric profile stack | SVG | ❌ |
| P-06 | 3D Viewer | Isometric cube, blue top face | SVG | ❌ |
| P-07 | Power & Torque | Gear with torque arrows | SVG | ❌ |
| P-08 | Belt & Pulley | Two pulleys + belt | SVG | ❌ |
| P-09 | Shaft Design | Stepped shaft with keyway | SVG | ❌ |
| P-10 | Pressure Vessel | Horizontal vessel with caps | SVG | ❌ |
| P-11 | Welding | Torch with arc + sparks | SVG | ❌ |
| P-12 | Material Weight | Weight with kg tag | SVG | ❌ |
| P-13 | Gear & Ratio | Two meshing gears | SVG | ❌ |
| P-14 | Flow & Volume | Pipe with flow arrows | SVG | ❌ |
| P-15 | Thermal | Expanding bar with arrows | SVG | ❌ |
| P-16 | Spring | Compression spring | SVG | ❌ |
| P-17 | Fits & Tolerances | Shaft-in-hole with tolerance band | SVG | ❌ |
| P-18 | Thread profile row | Metric / UNC / UNF / BSP profiles (4) | SVG | ❌ |
| P-19 | Blueprint texture | Tileable technical grid | WebP tile | ❌ |
| P-20 | Empty-state set | Ghosted bearing / project / search | SVG | ❌ |

### C6. Brand

| ID | Asset | Spec | Readiness |
|---|---|---|---|
| B-01 | Logo mark | Blue gear + wrench/spanner, works at 24dp and 512dp | ❌ Owner to supply or commission |
| B-02 | Launcher icon | Adaptive: 108dp foreground, 432dp background layer, safe zone 66% | ❌ derive from B-01 |
| B-03 | Splash | Light canvas + logo mark | ❌ derive |
| B-04 | Feature graphic | 1024×500 Play Store | ❌ Phase 10 |

### C7. Interactive 3D models (Phase 08)

| ID | Model | Poly budget | Format | Licence status |
|---|---|---|---|---|
| M-01–M-20 | Bearing variants, gear, shaft, pulley, coupling, pump, valve, cylinder, gearbox | ≤ 60k tris each | GLB, Draco compressed | ❌ **No licensed source secured** |

**Candidate licensed sources researched** (verified December 2026):

| Source | Licence | Fit | Note |
|---|---|---|---|
| **Poly Haven** (polyhaven.com) | CC0 | Textures/HDRIs excellent; mechanical models limited | Best licence story; no attribution needed |
| **ambientCG** | CC0 | Materials/textures | For metal PBR maps |
| **Free Parts Library / Innerscene** | Mostly CC0, some MIT | **Ball bearings 6000–6205, spur gears, UCP/UCF housings already in library** | Strong candidate for M-01 bearing set |
| **GrabCAD** | Per-model, often redistribution-restricted | Huge coverage | ⚠ Usually **cannot ship the file inside an app** |
| **Sketchfab** | Per-model CC | Mixed quality | ⚠ Filter for CC-BY/CC0, avoid NC and editorial |
| **CGTrader / TurboSquid** | Royalty-free for renders, **redistribution often prohibited** | High quality | ⚠ Unsuitable for bundled app content unless extended licence purchased |

**Conclusion: no asset library currently offers a coherent, licence-clean, premium set of the
mechanical renders in the reference.** The renders are the product's visual signature; they will
almost certainly need to be **produced**, not downloaded.

---

## D. What only the owner can provide

Per instruction — *"If suitable graphical assets cannot be found, request them from me instead of
lowering the quality."*

| Priority | Asset set | Why it cannot be sourced |
|---|---|---|
| **1** | 3 dashboard heroes (A-01..03) | Defines the entire first impression. Must match the reference exactly. |
| **2** | 4 finder/feature heroes (A-04..08) | Same studio lighting as above |
| **3** | 20 UI pictograms (P-01..20) | Bespoke style; no library match |
| **4** | Logo mark + launcher (B-01..02) | Brand asset |
| **5** | Material swatches (A-10..17) | Photographic consistency |
| **6** | GLB models (M-01..20) | Licence + quality |

Specification for each is in `docs/design/asset_production_requirements.md`.

---

## E. Phase 00 AI-generated samples — status

Six renders were generated during Phase 00 for direction research
(`docs/design/renders/01–06.png`). They are **not** production assets:

- They do not match the reference's lighting or camera precisely.
- Their mechanical accuracy is unverified (a bearing cage, a seam, a tooth count could be wrong).
- The owner has not licensed them for shipping.
- They are marked `production_ready = NO` in the CSV.

They may be used as **layout placeholders** in Phase 01 screens clearly flagged in code, or as
style references for whoever produces the real set. They must never appear in a release build
without explicit owner approval.
