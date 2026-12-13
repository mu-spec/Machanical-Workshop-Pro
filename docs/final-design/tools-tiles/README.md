# Tools tile artwork — selected from the existing library

**Status: approved and implemented in Phase 01 Batch 2.** Design presentation:
`tools-dashboard-design.html`. Implementation report: `docs/phase-01/batch-2-report.md`.

Revision 6's hand-drawn SVG set was **rejected** by the owner as below the premium
visual standard. It is retained under `rejected-rev6/` for the record and is **not**
in the app.

## What is used instead

Photorealistic candidates that were already in the repository. Nothing was
regenerated, redrawn or upscaled.

| Tile | File in app | Source in package | Register |
|---|---|---|---|
| Calculators | `engineering-calculator.webp` | `asset-production/tile-256/` | A003 |
| Part Identifier | `part-identifier.webp` | `asset-preparation/reuse-candidates/` | A004 |
| Fabrication Tools | `fabrication-tools.webp` | `assets/tool-fabrication.webp` | A005 |
| Cutting Optimizer | `cutting-optimizer.webp` | `asset-production/tile-256/` | A006 |
| Materials Library | `materials-library.webp` | `assets/tool-materials.webp` | A007 |
| 3D Viewer | `exploded-assembly.webp` | `asset-production/tile-256/` | A008 |

Full bytes, dimensions and SHA-256 are in `selected-artwork.csv`.

## 3D Viewer — resolved, with a caveat

The register listed A008 as **MISSING**, requesting "a compact exploded mechanical
bearing or gear assembly … preview only, not an actual model". The
`exploded-bearing-preview` candidate in `asset-production/` meets that brief
exactly, so it is selected. It is an **illustration of** an exploded assembly, not
interactive geometry; the tile descriptor reads "Model library · exploded" and
claims nothing more.

## Normalisation

The six files arrive at two resolutions and with very different visual weight — a
dense bearing disc against two sparse steel plates. Left alone the bearing reads
twice as heavy as its neighbours.

Each file was:

1. cropped to its alpha bounding box;
2. scaled so its **total alpha mass** matches the group mean, not its bounding box;
3. centred in a square with 6% breathing room.

| Tile | Source px | Scale | Final footprint |
|---|---|---|---|
| Calculators | 232 × 224 | ×1.16 | 225 × 216 |
| Part Identifier | 384 × 453 | ×0.59 | 190 × 225 |
| Fabrication Tools | 223 × 190 | ×1.28 | 225 × 192 |
| Cutting Optimizer | 232 × 185 | ×1.30 | 225 × 179 |
| Materials Library | 223 × 196 | ×1.22 | 225 × 197 |
| 3D Viewer | 232 × 174 | ×1.38 | 225 × 168 |

One LANCZOS pass each. The Part Identifier is the only tile reduced, because its
512px source is higher-resolution than the rest. **The app ships the original
bytes** — normalisation is a presentation step for the design mockup, not a
re-encode, so no quality is traded for file size.

## Outstanding gates

| Gate | State |
|---|---|
| Owner visual approval of the composition | ✅ approved |
| Asset rights review | **pending — blocks public release** |
| Technical review (no tile claims dimensions/ratings) | satisfied by copy, needs sign-off |
| Device verification (78dp legibility, 320–412dp, 200%) | **not performed** |

All six manifests mark these files "AI-generated decorative candidate; owner
review and technical/rights review pending". Selection does not clear rights.

**Where this gate is recorded.** Per owner direction, rights-review notes live in
project documentation — this file and
`docs/phase-01/batch-2-report.md` — and in the internal constant
`toolArtworkProvenance` in
`app/lib/features/tools/domain/tool_module.dart`. They are **not** rendered on
any customer-facing screen: the module screens carry only the tool name, its
illustration, the planned capabilities and an honest availability statement.
Correction round 1 removed the provenance line that Batch 2 had put at the foot
of every module screen, and `app/test/features/tools/tools_screen_test.dart` now
asserts that no "rights" copy can reappear in the UI.

## Files here

- `tools-dashboard-design.html` — the design presentation: the dashboard at 390dp,
  plus 320dp and 412dp, asset provenance, and the normalisation table.
- `selected-artwork.csv` — exact bytes, dimensions and hashes of what was copied
  into the app.
- `rejected-rev6/` — the rejected hand-drawn SVG set, kept for audit only.
