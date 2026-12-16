# Phase 04 → Phase 05 handoff: the Pattern DTO contract

This is the seam between Fabrication Studio and the Cutting Optimizer
(Phase 05). The optimizer consumes a saved pattern **as data** — it never
re-enters dimensions, never re-runs an engine, and never invents geometry.

## Where the data comes from

- In-session: `PatternDesign` (Dart object, `pattern_dto.dart`).
- Across sessions: `fabrication_designs.patternJson` — the exact
  `PatternDesign.toJson()` document, restored byte-for-byte by backup v4
  and by the repository (`fabrication_repository.dart`).

The unit of exchange is one **valid** design: `validation.status ==
PatternStatus.valid` and `canEnterManufacturing == true`. Refusals
(`refusalReason`) and non-developable results (`nonDevelopable`) carry no
cutting geometry and must not reach the optimizer.

## Document shape (all lengths in metres, SI)

```
{
  "designId":  string (uuid),
  "revision":  int ≥ 1,
  "familyId":  cylinder | cone | elbow | eccentric | hopper
               | squareRound | tbranch | flange,
  "engineId":  string (e.g. "f01-cylinder"),
  "engineVersion": int,
  "enteredValues": { key: double },   // as typed, entered units
  "enteredUnits":  { key: string },   // "mm" | "in" | "°" | "pcs"
  "canonicalDims": { key: double },   // SI metres / radians — the truth
  "material": {
    "materialId", "grade", "condition",
    "revision":       string,         // library content hash
    "densityKgM3":    double ≥ 0,
    "densityBasis":   "library-reference" | "user-entered",
    "sources":        [string]
  },
  "thicknessM": double ≥ 0,
  "quantity":   int ≥ 1,
  "pieces": [ {
      "pieceId", "label", "index",
      "outerContours": [Contour2],    // lines + arcs, analytic
      "holes":         [Contour2],
      "lines":         [LineAnnotation],   // role: seam|bend|construction|reference
      "dimensions":    [DimensionAnnotation],
      "grossAreaM2", "netAreaM2", "perimeterM", "cutPathLengthM",
      "bbox": {minX, minY, maxX, maxY}
  } ],
  "allowances": {
    "seamEnabled": bool, "seamType": string, "seamOverlapM": double,
    "kerfM": double, "kerfApplied": false,      // Phase 04: hard-false
    "contourAdjustments": [string]              // seam already folded in
  },
  "validation":  { "status": "valid" | …, "issues": [...] },
  "approximation": null | { method, disclosedToleranceM, … },
  "references":  [ { title, location, url, reviewStatus } ],
  "inputFingerprint": string (sha256/32 of the inputs),
  "generatedAt": ISO-8601,
  "notes": [string]
}
```

`Contour2` edges are `{line:{a,b}}` or `{arc:{center,radius,startAngle,
sweep}}` — sweep in radians, `|sweep| ≤ 2π`; a full circle is a single arc
with `|sweep| ≈ 2π`. Exporters keep arcs analytic (DXF `ARC`/`CIRCLE`);
tessellation for a canvas or nest is the consumer's choice and must
disclose its own sagitta bound — the DTO's `approximation` field describes
how the *pattern itself* was derived, not how any consumer draws it.

## Rules the Phase 05 consumer must honour

1. **One authority.** The contours are the cut authority. `bbox` is a
   bounding box — never a stand-in for area. `netAreaM2` is the true
   contour area (gross − holes).
2. **Units.** Everything geometric is SI metres. `enteredValues` are
   display-only. `thicknessM` is the stock thickness for nesting depth;
   kerf width for the optimizer comes from *its* inputs (`kerfM` in the
   DTO is metadata and `kerfApplied` is always `false` — applying it here
   would be the first application, never a second one).
3. **Identity.** `(designId, revision, pieceId)` identify the data.
   Re-saving an edited design bumps `revision` and changes
   `inputFingerprint`; a fingerprint mismatch means the pattern is stale
   and must not be nested silently.
4. **Fidelity.** Round-trip the JSON as given. Do not snap vertices, do
   not close gaps beyond `kManufacturingClosureM` (1e-4 m) without
   reporting it, and do not merge pieces. `quantity` multiplies the nest;
   pieces inside one design are distinct parts.
5. **Honesty gate.** Refuse to nest anything whose `validation.status`
   is not `valid`, or whose `approximation` discloses a tolerance wider
   than the job's tolerance — surface the disclosed value instead of
   hiding it.
6. **Material.** `material.densityBasis == "user-entered"` means the
   density is the user's typed number, not a library minimum; carry the
   basis through any mass estimate.

## What Phase 04 deliberately did not hand over

- No nesting, no utilisation percentage, no cut order, no microjoint or
  lead-in placement — Phase 05 owns all of those.
- No stock rectangles: the DTO knows pieces, not sheets.
- No flange/squareRound flat patterns beyond what the engines produced
  (square-to-round refuses: inputs validated, no flat pattern in this
  build — the 3-D mesh and exact surface area are the honest output).

## Compatibility

The backup and repository caps apply to the exchanged document:
`patternJson ≤ 4 MB`, `inputsJson ≤ 64 KB`, `name ≤ 80`. A future DTO
change must bump a version field before it changes any existing key —
Phase 03/04 files must stay restorable (`docs/phase-04` backup v4 rules).
