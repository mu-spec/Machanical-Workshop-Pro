# Tile illustration set — authoring contract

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
| Projection | isometric, 30°, camera 35° above horizon |
| Key light | upper-left, one light, no second source |
| Steel ramp | `#F4F8FD → #93A9C2 → #5D7591 → #2E4460` |
| Brand blue | `#0057B8`, highlights `#3C8FE0`, shadow `#00306B` |
| Line weight | outline `1.2`, internal detail `0.7` |
| Palette cap | ≤ 10 distinct fills per file |

Gradients are used only to describe a surface turning away from the key light —
never as decoration, never as a cast shadow on a neighbour.

## The six files

| File | Subject | Reads as |
|---|---|---|
| `tool-calculators.svg` | Engineering calculator, isometric | keypad, LCD, bezel |
| `tool-part-identifier.svg` | Deep-groove bearing, isometric | outer race, inner race, 8 balls |
| `tool-fabrication.svg` | Formed components | formed sheet + tube offcut + bend line |
| `tool-cutting-optimizer.svg` | Sheet-metal cutting layout | stock plate, placed parts, kerf gaps |
| `tool-materials.svg` | Metallic profiles | angle, round tube, hex bar stock |
| `tool-3d-viewer.svg` | Isometric mechanical assembly | shaft, gears, bearing, end plates |

## Provenance and rights

Authored in this repository as original SVG geometry — programmatic paths,
gradients and polygons, hand-specified. No tracing of any existing product,
brand, catalogue or competitor artwork. No bitmap source, no AI raster, no
third-party library, no icon-font glyph.

## Status — what is NOT claimed

- **Not owner-approved.** These are candidates presented for visual approval.
- **Not technically reviewed.** The bearing is an illustrative deep-groove form,
  not a dimensioned component; the cutting layout is a diagram, not solver
  output; the assembly is decorative, not validated geometry. No figure here is
  an engineering result.
- **Not size-optimised by a build step.** SVGs are hand-written and
  hand-minified; no optimiser pass was run.
- Rights record: original to this project; no external licence attaches.

## Per-file hashes

See `tools-tiles.manifest.csv` in this directory.

## Review artefacts

- `approval-sheet.html` — all six at full size, at real 78dp tile size, and as a
  file/provenance table. Open it locally; it embeds the SVGs inline so it works
  with no network.
- `tools-tiles.manifest.csv` — filename, label, viewBox, byte size, SHA-256,
  provenance and status per file.

## Revision history

| Rev | What changed |
|---|---|
| 1 | First pass. Cut/fab/materials/3D read poorly at tile size. |
| 2 | Fabrication rebuilt as an L-bracket with a centred crease. |
| 3 | Materials rebuilt as an L-angle + round tube + hex bar on one baseline. |
| 4 | 3D Viewer rebuilt around an exploded disc over a back plate. |
| 5 | All six re-checked at 78dp. Palette and light direction verified uniform. |

Static QC performed: every file parses as XML, renders identically in two
rasterisers, and was inspected at both 256px and 78px. **This is not owner
approval and not device verification.**
