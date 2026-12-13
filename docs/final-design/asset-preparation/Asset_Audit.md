# Mechanical Workshop Pro — asset preparation audit

**Owner decision:** V4 layouts visually accepted. Home stays locked. This supplement does not authorize implementation or certify missing artwork, catalog data, engineering geometry or rights.

Inspected all 25 image/vector file records in this package and retained source variants; 70 production work items/families, not a claim of that many unique final image files. Five new files are resized derivatives of existing renders, not newly generated artwork.

## Status summary

| Status | Work items | Meaning |
|---|---:|---|
| PRESERVE | 1 | Do not replace approved Home appearance |
| REVIEW | 5 | Existing file or family available; confirm approval and rights |
| REUSE CANDIDATE | 4 | Existing visual can be repurposed; no new artwork implied |
| MISSING | 26 | New artwork or actual model needed |
| TECHNICAL REVIEW | 28 | Technical diagram, geometry or content needs expert validation |
| IMPLEMENT | 6 | Generate via native UI or validated data/engine, not a static raster |

## Priority order

1. Complete the six-tile Tools artwork system: reuse bearing, plates, profiles; produce calculator, cut-plan and 3D assembly art. Preserve existing layouts. Reuse matching art in search.
2. Produce component family illustrations, material swatches and fabrication silhouettes. Existing motor can represent equipment only.
3. Review measurement anchors, calculator variable diagrams and geometry contracts with a qualified technical reviewer.
4. Obtain genuine licensed 3D models and metadata for the advanced phase; validate scale, part labels, exploded/section behaviour.
5. Finish source/rights records and visual approval before locking the final package. Keep module-specific technical gates even after layout approval.

## Production artwork brief

- Isolated mechanical object, transparent background, consistent upper-left studio key light, cool-neutral fill, brushed steel/aluminium or restrained precision-blue paint. No labels, numbers, brand marks, background panels or fake measurements.
- Master preferably 1024 × 1024 or greater at native resolution; transparent WebP derivatives 512 and 256 where useful. No artificial upscaling; preserve master. Normalize visible optical footprint rather than just image bounding box.
- Keep natural contact shadows and clean alpha edges; check at 44–62dp tile size on white and cool canvas. No generative approximations for actual geometry, standards, dimensions or certification.
- Asset QA: check recognizability, plausible construction, alpha fringes, file dimensions and size, correct family, source/rights, approved preview. Store checksum.

## Outstanding specification mismatch

The V4 calculator index still lists example tiles such as Shaft Design and Pressure Vessel, whereas its 14 explicit variants are enumerated in the register. Do not invent additional calculators or silently remove a tile. Reconcile with the approved PRD before implementation. The eight explicit fabrication families are listed as supplied by V4; they are proposed scope, not verified equations.

## Files and usage

`Verified_Asset_Files.csv` contains dimensions, transparency and SHA-256 of actual bundled files. `Asset_Production_Register.csv` maps production work to V4 review IDs. `retained-masters/` holds existing higher-resolution exports (not new native masters). `reuse-candidates/` contains derived candidates. `Existing_Asset_Contact_Sheet.png` is for visual review only. The original 43 V4 files are retained byte-for-byte; no Flutter changes.

Do not copy candidates into app/assets automatically. Keep technical and licensing blockers explicit. Arena remains paused until final design/asset handoff is approved.
