# Scope reconciliation — controlling supplement

Source: [repository PRD](https://github.com/mu-spec/Machanical-Workshop-Pro/blob/main/docs/product/PRD.md), inspected 13 Dec 2026, blob `8c85955a8e3e45ae144fdc686d19b8ab7c203b12`, Phase 03, 04, 07–09. The existing V4 visual layouts and HTML remain byte-identical; this supplement resolves scope, not appearance. Owner approval of the supplement is still required.

## Calculators
The Phase 03 PRD explicitly names the following 14 calculators. The actual V4 CALCS list and custom calculator renderer already match them. The old generic m31 row and its copied Screen_Specifications.md text contain stale sample names (Shaft Design, Pressure Vessel, etc.). They are historical examples, not extra authorized calculators. At implementation use the following canonical list, preserve the approved grouped index layout and shared input/result templates. Keep custom formula editor, history and presets as supporting workflows, not extra numbered calculators.

1. Gear ratio & output RPM
2. Torque & power
3. Pulley speed
4. Belt length
5. Steel & profile weight
6. Pipe & tank volume
7. Thermal expansion
8. Pressure & force
9. Spring rate
10. Machining speed & feed
11. Material density
12. Pump flow & head estimates
13. Fits & tolerances
14. Welding cost

No pressure-vessel design, shaft stress certification or additional tools without a separately approved scope and reviewed formulas. Each calculator requires units, valid domain, assumptions, source/version, reference fixtures and precision tests before exposure.

## Fabrication
The eight V4 families match PRD Phase 04: cylinder, concentric cone/reducer, segmented elbow, offset reducer, hopper, square-to-round, T-branch/pipe intersection, flange/bolt-circle. No new families authorized. Release individually after technical verification.

## Equipment and 3D
PRD Phase 07 names pumps, compressors, fans, gearboxes, conveyors and hydraulic equipment. The generic existing motor artwork is supplementary, not a seventh reviewed fault tree. All six equipment art families need usable individual images and reviewed component diagrams. Phase 08 specifies a broader curated GLB library (bearings, fasteners, gears, shafts, pulleys, couplings, pumps, valves, hydraulic cylinders, gearboxes and workshop machines). The six model work items in the earlier register are a preliminary subset/preview and do not establish the complete library or a release-ready collection. Phase 09 also requires separate tested assembly components (gears, shafts, bearings, pulleys, belts, four-bar linkages). Stage the actual model selection according to reviewed scope, rights and device budget. Do not imply full CAD/FEA or certified outputs.
