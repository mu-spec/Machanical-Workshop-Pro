# Asset Production Requirements

**For the owner.** This is the precise list of graphical assets that must be produced or supplied
externally, with specifications detailed enough to hand to a 3D artist without further conversation.

> Per instruction: *"If suitable graphical assets cannot be found, request them from me instead of
> lowering the quality."* This document is that request.

---

## 0. Why this document exists

Research into licensed asset libraries (Poly Haven, ambientCG, Free Parts Library, GrabCAD,
Sketchfab, CGTrader, TurboSquid) found **no source that provides the mechanical renders in the
approved reference, with clean redistribution rights, at the required quality.**

- GrabCAD / CGTrader / TurboSquid: licences typically permit *rendered output* but **prohibit
  redistributing the model file inside an app**, and bundled renders are often restricted.
- Free Parts Library (Innerscene): genuinely CC0 for many parts, and **does list ball bearings
  6000–6205 and spur gears** — useful for the GLB models, but the renders are bare CAD style, not
  the studio-quality artwork in the reference.
- Poly Haven / ambientCG: excellent CC0 textures and HDRIs, few finished mechanical assemblies.

Conclusion: the **hero renders must be produced**. They are the product's visual signature.

---

## 1. Non-negotiable art direction

Every asset must share one studio setup so screens look like one product.

| Parameter | Requirement |
|---|---|
| **Lighting** | One large soft key from **upper-left** (~40° elevation), broad fill from right, subtle cool rim. No hard specular hotspots. |
| **Background** | Fully transparent (cut-outs) OR the approved blueprint ground (full-bleed only). **Never** a white box, never a coloured gradient. |
| **Camera** | 3/4 view, ~35–50 mm equivalent, minimal perspective distortion, object centred. |
| **Material** | Physically based: brushed steel (anisotropic), machined aluminium, zinc/galvanised, anodised blue (brand `#0057B8` family), brass `#C9A227`. |
| **Surface detail** | Turning marks, chamfers, thread relief, casting texture — subtle but present. No perfectly smooth plastic look. |
| **Contact shadow** | Soft elliptical, ~15% opacity, directly under the object, for grounding. |
| **Edges** | Clean alpha edges. No fringing, no white halo, no clipped highlights. |
| **Consistency** | All assets in a set rendered from the same scene setup, same world, same exposure. |

**Forbidden:** cartoon, low-poly, cel-shaded, neon, glowing parts, heavy vignettes, drop shadows
with visible blur radius boundaries, reflections of a studio you can see.

---

## 2. Priority 1 — Dashboard heroes (3 assets)

These three carry the entire first impression. Nothing else matters until these exist.

### A-01 · `hero-bearing.webp`
- **Subject:** sealed deep-groove ball bearing, ~6204 proportions.
- **Pose:** 3/4, axis angled ~30° toward viewer so both the face and the OD are visible.
- **Detail:** dark rubber seal on the visible face, brass/nickel cage glimpsed through the gap,
  visible ball track, laser-etched designation area left **blank** (no fake part numbers).
- **Output:** 2000×2000 master PNG (16-bit if available) → 600×600 WebP α, ≤90 KB.

### A-02 · `hero-reducer.webp`
- **Subject:** fabricated concentric conical reducer in 3 mm mild steel.
- **Pose:** 3/4, large-end down, seam rotated toward camera.
- **Detail:** visible TIG weld bead along the seam with heat tint, slight mill scale on the outside,
  clean laser-cut top edge. **No fabricated weld that would not exist on a real part.**
- **Output:** 2000×2000 → 600×600 WebP α, ≤100 KB.

### A-03 · `hero-motor.webp`
- **Subject:** industrial three-phase motor, cut away through the stator housing.
- **Pose:** 3/4, shaft toward camera-left.
- **Detail:** anodised/painted blue housing matching brand, copper windings visible, laminated
  stator stack, machined shaft with keyway, terminal box. Fan cowl optional.
- **Output:** 2000×2000 → 600×600 WebP α, ≤100 KB.

---

## 3. Priority 2 — Screen heroes (6 assets)

| ID | Subject | Composition | Notes |
|---|---|---|---|
| A-04 | Bearing, face-on 3/4 | Centred, generous margin all round | **Silhouette must be clean** — the app draws dimension arrows over it |
| A-05 | Bolt + nut on blueprint ground | Full-bleed, top-down 3/4, shallow DoF | Rendered on the blueprint tile, not composited later |
| A-06 | Motor cut-away on blueprint ground | Full-bleed, 3/4 | Same ground as A-05 for visual consistency |
| A-07 | Bearing close-up with gold cage | Square, dark backdrop | Interim art for 3D Viewer until live GL ships |
| A-08 | Conical reducer, softer lighting | 3/4, contact shadow | For project detail hero |
| A-09 | Gear train, high-key | 3/4 | Used at 8% opacity as a header ghost |

---

## 4. Priority 3 — UI pictograms (20 assets)

These are the small coloured tiles in Tools and Calculators. They are **not** icon-font glyphs —
they are miniature illustrations. No icon package provides them.

| Style requirement | Value |
|---|---|
| Grid | 48×48dp optical, drawn in a 64×64 viewBox |
| Perspective | Light isometric or flat-front depending on subject, consistent within the set |
| Palette | Navy line `#0A1930`, mid-blue `#0057B8`, light blue fill `#BCDBFD`, grey steel `#8FA3B8`, white highlight |
| Stroke | 1.5–2px at 48dp, consistent across the set |
| Detail | Enough to read as the object at 44dp, no micro-detail that muddies |
| Format | SVG, hand-optimised, no embedded raster |

**The twenty:**
1. Calculators · 2. Part Identifier · 3. Fabrication Tools · 4. Cutting Optimizer ·
5. Materials Library · 6. 3D Viewer · 7. Power & Torque · 8. Belt & Pulley ·
9. Shaft Design · 10. Pressure Vessel · 11. Welding · 12. Material Weight ·
13. Gear & Ratio · 14. Flow & Volume · 15. Thermal Expansion · 16. Spring ·
17. Fits & Tolerances · 18. Thread profiles (×4: Metric/UNC/UNF/BSP) ·
19. Blueprint tile texture · 20. Empty-state illustration set (bearing, folder, search)

Items 1–6 are visible in the approved reference and must match its style closely.
Items 7–17 are not shown in the reference and are **proposals** — they need owner approval.

---

## 5. Priority 4 — Brand (2 assets + derivatives)

| Asset | Spec |
|---|---|
| **Logo mark** | Blue gear with a wrench/spanner motif, as in the reference header. Must read at 24dp (header) and 512dp (store). Flat vector, 2 colours max. Deliver SVG + PNG @1x/2x/3x. |
| **Launcher icon** | Android adaptive: 108dp foreground layer (logo, 66% safe zone), 432dp background layer (solid `#0057B8` or subtle radial). Plus monochrome layer for themed icons. |
| Derivatives | Splash screen, Play feature graphic 1024×500, store screenshots (Phase 10). |

---

## 6. Priority 5 — Material swatches (8 assets)

Consistent macro photography or render, same lighting, same crop, transparent or edge-to-edge.

Steel sections · Aluminium extrusions · Copper pipe · PVC/HDPE pipe, each at 800×800 master and
240×240 thumbnail, plus four macro surface swatches at 320×320.

---

## 7. Priority 6 — 3D models (Phase 08, 10–20 assets)

| Requirement | Value |
|---|---|
| Format | GLB, Draco-compressed, PBR metallic-roughness |
| Poly budget | ≤60k triangles per standard model; ≤80k for assemblies |
| Scale | Real-world millimetres, consistent origin at the mounting face |
| Structure | Named components, separate movable parts, explosion groups defined |
| Textures | ≤2K, baked where possible, no external references |
| Licence | Must permit **redistribution inside a commercial app** |

**Candidate sources to evaluate (with the licence caveat):** Free Parts Library (CC0 bearings 6000–6205, spur gears), Poly Haven (CC0, limited mechanical), commissioned work.

**Warning:** a model that is free to *download* is frequently not free to *bundle*. Every GLB must
have its licence recorded per file before it enters the repo.

---

## 8. Delivery contract

For every asset delivered, please include:

| Field | Example |
|---|---|
| Asset ID | `A-01` |
| Source file | `hero-bearing.blend` (masters are preserved separately from exports) |
| Author | studio or artist name |
| Licence | "Project-owned" / "CC0" / "Licensed, order #" |
| Date exported | 2026-12-12 |
| Notes | e.g. "cage is a nylon type, not brass" |

Masters stay in a `masters/` folder outside the app bundle. Optimised exports go to
`assets/img/`. **The app never ships a master.**

---

## 9. What happens if these are not supplied

Phases 01–07 can be built with **placed temporary assets**, each flagged in code as
`// TEMPORARY ASSET — pending production` and listed in every phase report.

Consequence, stated plainly: the app will **function** correctly and **look** like a placeholder.
The visual quality contract cannot be met, and no phase may claim reference fidelity.

**The functionality can ship without these. The premium appearance cannot.**
