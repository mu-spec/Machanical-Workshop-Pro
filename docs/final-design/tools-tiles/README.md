# Tile illustration set — Revision 6

Six tools-tile illustrations, drawn to one shared optical system. This document
is the provenance and quality record. It is a **proposal awaiting owner visual
approval**, not an approved asset library.

## Why these exist

The consolidated handoff package lists "Tools tile set" as a **missing production
family**: "Matched premium calculator, identifier, fabrication, cut plan,
material, 3D assembly; consistent optical size and lighting." The package
supplies 2 flat vectors, 2 photographic AI rasters with rights review pending,
and nothing for Cutting Optimizer or 3D Viewer.

Mixing those three families in one grid would violate the manifest's own
"consistent optical size and lighting" requirement, so the owner authorised a
purpose-drawn set instead.

## Shared system

Every file is **64 × 64 units, transparent background**, and obeys:

| Property | Value |
|---|---|
| Canvas / viewBox | `0 0 64 64`, no margin baked in |
| Optical bounds | subject occupies 44–52 units on its long axis, centred |
| Projection | isometric, single viewpoint per tile |
| Key light | upper-left, one source, no second fill |
| Steel ramp | `#F4F8FD → #93A9C2 → #5D7591 → #2A3F57` |
| Brand blue | `#0057B8`, highlights `#3C8FE0`, shadow `#002E67` |
| Line weight | outline `0.7`–`1.4`, internal detail `0.5`–`0.9` |
| Palette cap | ≤ 22 distinct fills per file |

Gradients only ever describe a surface turning away from the key light — never
decoration, never a cast shadow onto a neighbour.

## The six files

| File | Subject | Reads as |
|---|---|---|
| `tool-calculators.svg` | Upright engineering calculator | recessed LCD, 12 keys inside the front face, right-hand body draft |
| `tool-part-identifier.svg` | Deep-groove bearing | outer race wall, race groove, 8 visible balls, hollow bore |
| `tool-fabrication.svg` | Formed L-bracket | centred bend crease, clevis holes, relief slot |
| `tool-cutting-optimizer.svg` | Sheet-metal cutting layout | 6px sheet thickness, 3 nested parts, kerf paths, hatched offcut |
| `tool-materials.svg` | Metallic profiles | standing angle, standing hex bar, hollow tube across the front |
| `tool-3d-viewer.svg` | Exploded mechanical assembly | end plate → bearing → gear → collar on one shaft axis |

## ID namespacing

Each file prefixes every gradient id with its own token (`cal-`, `pid-`, `fab-`,
`cut-`, `mat-`, `vwr-`). Six SVGs inlined into one document share a single id
namespace, so without prefixes every `url(#top)` resolved to the first file's
definition and the approval sheet's previews rendered with the wrong gradients.
The sheet additionally adds a per-instance suffix, because each file appears
three times on that page.

## Provenance and rights

Authored in this repository as original SVG geometry — programmatic paths,
gradients and polygons, hand-specified. No tracing of any existing product,
brand, catalogue or competitor artwork. No bitmap source, no AI raster, no
third-party library, no icon-font glyph.

## Status — what is NOT claimed

- **Not owner-approved.** Revision 6 is a candidate presented for visual approval.
- **Not technically reviewed.** The bearing is an illustrative deep-groove form,
  not a dimensioned component; the cutting layout is a diagram, not solver
  output; the assembly is decorative, not validated geometry. No figure here is
  an engineering result.
- **Not size-optimised by a build step.** SVGs are hand-written; no optimiser ran.
- Rights record: original to this project; no external licence attaches.

## Review artefacts

- `approval-sheet.html` — all six at full size, at real 78 × 78 px tile size, a
  Revision 6 change log, and a file/provenance table. Self-contained: the SVGs are
  inline, so it works with no network.
- `tools-tiles.manifest.csv` — filename, label, viewBox, byte size, SHA-256,
  provenance and status per file, regenerated from the final geometry.

## Revision history

| Rev | What changed |
|---|---|
| 1–4 | Early passes; cut/fab/materials/3D read poorly at tile size. |
| 5 | First coherent set. Presented and **not approved**. |
| 6 | Calculators re-proportioned, keys contained; bearing races rebuilt with 8
visible balls and a hollow bore; cutting redrawn as a thick isometric slab with a
hatched offcut; materials recomposed as one pile; 3D replaced with a four-station
exploded assembly on a common axis; fabrication preserved; approval sheet ids
namespaced and 78px previews fixed. |

Static QC performed: every file parses as XML, renders in two rasterisers, and was
inspected at 256px and at exactly 78px. **This is not owner approval and not
device verification.**
