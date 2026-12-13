# Screen specifications — master review candidate

Use the HTML to inspect each proposed layout and original reference. Every preview is subject to owner approval; preserve approved layouts rather than reskinning. Values in mockups are examples only. The actual app must implement data, inputs, safe validation and accessibility, not HTML or screenshot rendering.

## Shared component requirements

Each view uses a title/header, a scrollable content region, a clear primary action when applicable, and a back path. Every form preserves drafts and explicit units, validates ranges, shows inline errors and prevents invalid actions. Every list has real empty/loading/error/populated states, selection, and source or status when relevant. Every export has preview, permission/error/success and cancel; do not claim success until a real file exists. Every destructive action requires explicit confirmation. Large text grows or reflows. Missing features remain hidden or clearly unavailable.

## Foundation implementation requirements

Home is locked to physical-device visual screenshots and current production geometry. Onboarding V2 is preserved. Foundation V3 layout approval carries four refinements: align specialized tool artwork; make project filters readable and touch-friendly; constrain Settings ghost art to header; distinguish search categories. V4 implements the latter three as preview treatment and uses existing bearing/motor/metal artwork plus schematic cut-plan illustration. Final calculator, cutting and model tiles require cohesive approved production artwork. Use actual persisted projects only; notifications are honest empty until real reminders. Restore policy remains proposed; no automatic destructive replace without owner approval and backup verification.


## 02 Mechanical Parts Finder

### m19 — Identify
Purpose: Find the right mechanical component. Layout type: list.
Primary action: Choose a relevant destination. Reference: new proposal.
Content and fields: Bearings — Dimensions or designation — 20; Fasteners & threads — Metric, UNC, UNF, BSP — 25; Seals & O-rings — Dimensions and profile — 26; Belts — Profile and length — 27; Fittings — BSP, NPT, JIC — 28.
Implementation / validation: Only validated component families become available. Search and recent lookups are contextual.

### m20 — Bearing Finder
Purpose: By Dimension. Layout type: form.
Primary action: Find matches. Reference: original crop 3.
Content and fields: d · Inner diameter — 20 — mm; D · Outer diameter — 47 — mm; B · Width — 14 — mm; Tolerance — ±0.05 — mm.
Implementation / validation: Measurement arrows are data-bound overlays, not baked-in values.

### m21 — Bearing by designation
Purpose: By Designation. Layout type: form.
Primary action: Find matches. Reference: new proposal.
Content and fields: Part designation — 6204; Suffix / manufacturer — Optional.
Implementation / validation: Same segmented Bearing Finder shell, not necessarily a distinct route. Preserve suffixes and confirm ambiguous codes.

### m22 — Bearing matches
Purpose: 20 × 47 × 14 mm · illustrative matches. Layout type: list.
Primary action: Compare. Reference: original crop 4.
Content and fields: 6204 — Deep groove ball bearing — 23; 6204-2RS — Sealed variant — 23; 6204-ZZ — Shielded variant — 23.
Implementation / validation: Reference values are examples, never hardcoded catalog results. Save to project available from verified records.

### m23 — Part detail & provenance
Purpose: Deep groove ball bearing. Layout type: detail.
Primary action: Save to project. Reference: new proposal.
Content and fields: Designation — 6204; Dimensions — d / D / B; Seal / shield — Catalog variant; Source — Manufacturer / edition; Verification — Evidence and limitations.
Implementation / validation: No unverified load/speed ratings. Show source, version and applicable conditions.

### m24 — Compare candidates
Purpose: Compare verified component specifications. Layout type: compare.
Primary action: Save selected. Reference: new proposal.
Content and fields: Designation — 6204 — 6204-2RS; d / D / B — 20 / 47 / 14 — 20 / 47 / 14; Closure — Open — Sealed; Source — Catalog required — Catalog required.
Implementation / validation: Illustrative comparison; horizontal scroll or stacked rows at large text scales.

### m25 — Bolt & Thread Identifier
Purpose: Measure and identify a thread. Layout type: form.
Primary action: Find candidates. Reference: original crop 7.
Content and fields: Major diameter —  — mm; Pitch / TPI —  — mm / TPI; Thread profile — Choose standard.
Implementation / validation: Reference covers entry hub only; form is a new proposal. Thread profile illustrations require technical approval.

### m26 — Seal Finder
Purpose: Identify a seal or O-ring. Layout type: form.
Primary action: Find candidates. Reference: new proposal.
Content and fields: Seal type — Select profile; Inner diameter —  — mm; Outer diameter —  — mm; Cross-section / width —  — mm.
Implementation / validation: Fields depend on selected profile; reject invalid dimensions and uncertain matches.

### m27 — Belt Finder
Purpose: Identify the belt profile and size. Layout type: form.
Primary action: Find candidates. Reference: new proposal.
Content and fields: Belt family — Select profile; Top width —  — mm; Length —  — mm; Length convention — Select.
Implementation / validation: Distinguish effective, inner and outer length conventions; verify standards.

### m28 — Fitting Identifier
Purpose: BSP / NPT / JIC. Layout type: form.
Primary action: Find candidates. Reference: new proposal.
Content and fields: Connection type — Select; Diameter —  — mm; Pitch / TPI —  — TPI; Seat / taper — Select.
Implementation / validation: Never imply interchangeability from diameter alone.

### m29 — Confirm scanned part number
Purpose: Confirm the text before lookup. Layout type: form.
Primary action: Search catalog. Reference: new proposal.
Content and fields: Recognized text — 6204-2RS; Manufacturer — Optional; Image region — Retake or edit.
Implementation / validation: OCR confidence is not verification; camera/file permissions only when required.

### m30 — No verified match
Purpose: No verified match in this catalog. Layout type: states.
Primary action: Edit search. Reference: new proposal.
Content and fields: Check the dimensions — Review units and tolerance; Try designation — Enter an exact part number; Catalog coverage — Some families may not be available.
Implementation / validation: No fabricated or guaranteed matches; retain original input.

### mpart-select — Select project for part
Purpose: Choose a destination. Layout type: list.
Primary action: Done. Reference: new proposal.
Content and fields: New project — Create a named project — create; Existing project — Select a saved project — detail.
Implementation / validation: No automatic save; explicit project selection.

### mcapture — Scan part number
Purpose: Camera / imported image preview. Layout type: canvas.
Primary action: Confirm text. Reference: new proposal.
Content and fields: Capture or select image; Crop text region; Confirm recognized text.
Implementation / validation: Camera permission and OCR failure variants require implementation. No real camera access in HTML.

### mcandidate-results — Component candidates
Purpose: Review verified candidates. Layout type: list.
Primary action: Compare. Reference: new proposal.
Content and fields: Candidate designation — Catalog record required; Dimensions — Compare entered and catalog values.
Implementation / validation: Generic non-bearing results; no fake match or cross-family recommendation.

## 03 Engineering calculators & materials

### m31 — Calculators
Purpose: Essential engineering calculations. Layout type: grid.
Primary action: More calculators. Reference: original crop 10.
Content and fields: Power & Torque —  — 32; Belt & Pulley —  — 32; Shaft Design —  — 32; Pressure Vessel —  — 32; Welding —  — 32; Material Weight —  — 32.
Implementation / validation: Approved calculator index. 14 tool variants share input/result templates; final names/formula scope must follow PRD and review.

### m32 — Calculator input
Purpose: Material weight · example template. Layout type: form.
Primary action: Calculate. Reference: new proposal.
Content and fields: Material — Select verified grade; Length —  — mm; Width —  — mm; Thickness —  — mm.
Implementation / validation: Every calculator provides explicit variables, units, validation and assumptions. 14 variants need individual field review.

### m33 — Calculation result
Purpose: Material weight · layout example. Layout type: result.
Primary action: Save calculation. Reference: new proposal.
Content and fields: Result — — kg; Inputs — Review values; Formula — Show verified expression; Assumptions — Source and limits.
Implementation / validation: No numeric output until real verified input and calculation. Show calculation steps and source.

### m34 — History & presets
Purpose: Saved calculations and reusable inputs. Layout type: list.
Primary action: New calculation. Reference: new proposal.
Content and fields: Recent calculations — Date and tool; Saved presets — Named input sets.
Implementation / validation: Show empty and populated states; restore values with units.

### m35 — Material Library
Purpose: Material properties, sizes and weights. Layout type: list.
Primary action: Choose a relevant destination. Reference: original crop 12.
Content and fields: Steel — MS · SS · Alloy — 36; Aluminium — Profiles · Sheets — 36; Copper — Pipe · Sheet · Bar — 36; Plastics — PVC · HDPE · PP — 36.
Implementation / validation: Approved material family list. Individual material records require validated sources.

### m36 — Material detail
Purpose: Material grade and properties. Layout type: detail.
Primary action: Compare materials. Reference: new proposal.
Content and fields: Grade — Select record; Density — Verified value; Yield / tensile — Condition-specific; Source — Standard / revision.
Implementation / validation: Do not present generic material properties as certified grade-specific data.

### m37 — Material comparison
Purpose: Compare materials by verified properties. Layout type: compare.
Primary action: Save comparison. Reference: new proposal.
Content and fields: Property — Material A — Material B; Density — — — —; Strength — — — —; Condition — — — —; Source — Required — Required.
Implementation / validation: Keep units and conditions comparable; missing values marked unavailable.

### m38 — Custom formula editor
Purpose: Build a reusable calculation. Layout type: form.
Primary action: Validate formula. Reference: new proposal.
Content and fields: Formula name — Untitled; Expression — Define variables; Variable units — Configure; Output unit — Select.
Implementation / validation: Sandboxed parser, syntax errors, unit consistency and explicit user-defined label.

### m39 — Fits & tolerances
Purpose: Determine limits and fit. Layout type: form.
Primary action: Calculate fit. Reference: new proposal.
Content and fields: Nominal diameter —  — mm; Hole tolerance — Select; Shaft tolerance — Select; Standard — Verified edition.
Implementation / validation: Diagram and result must use validated tables. Show limits and clearance/interference.

### mpreset-edit — Save calculation preset
Purpose: Reuse a named input set. Layout type: form.
Primary action: Save preset. Reference: new proposal.
Content and fields: Preset name —  — ; Notes —  — .
Implementation / validation: Save inputs with explicit units and version.

## 04 Fabrication Studio

### m40 — Fabrication Studio
Purpose: Choose a pattern family. Layout type: grid.
Primary action: Choose a relevant destination. Reference: new proposal.
Content and fields: Cylinder —  — 41; Cone / reducer — reducer — 41; Elbow —  — 41; Hopper —  — 41; Transition —  — 41; More families —  — 41.
Implementation / validation: Eight shared pattern-editor variants planned; family list and equations need technical sign-off. Artwork for each missing family is pending.

### m41 — Pattern editor
Purpose: Cone / reducer · example. Layout type: form.
Primary action: Generate pattern. Reference: new proposal.
Content and fields: Large diameter —  — mm; Small diameter —  — mm; Height —  — mm; Thickness —  — mm.
Implementation / validation: Parametric editor: live geometry, independent dimensions, inline validity checks. Shared shell ×8 families.

### m42 — 2D pattern preview
Purpose: Flat pattern · verify dimensions. Layout type: canvas.
Primary action: View 3D. Reference: new proposal.
Content and fields: Pattern outline; Dimensions and scale; Seam / bend reference.
Implementation / validation: Geometry from validated engine. Zoom/pan/reset, fit-to-view, printable scale. Schematic here is not a usable cutting template.

### m43 — 3D orbit preview
Purpose: Inspect the generated geometry. Layout type: viewer.
Primary action: Pattern details. Reference: original crop 11.
Content and fields: Rotate; Pan; Zoom; Reset.
Implementation / validation: 3D reference establishes viewer styling only. Fabrication-specific model and engine are pending.

### m44 — Pattern details
Purpose: Adjust fabrication allowances. Layout type: form.
Primary action: Update pattern. Reference: new proposal.
Content and fields: Seam allowance —  — mm; Bend radius —  — mm; K-factor — Select / enter; Thickness —  — mm.
Implementation / validation: Only applicable fields for the selected family. Explain allowance assumptions.

### m45 — Bill of materials
Purpose: Review material requirements. Layout type: list.
Primary action: Optimize cuts. Reference: new proposal.
Content and fields: Pattern pieces — Quantity and dimensions; Sheet material — Grade and thickness; Total material — Calculated from geometry.
Implementation / validation: Real BOM from the same geometry DTO. Send to project and quote without re-entry.

### m46 — Export pattern
Purpose: Choose an export format. Layout type: choice.
Primary action: Export. Reference: new proposal.
Content and fields: PDF · dimensioned drawing; DXF · geometry data; Share · generated file.
Implementation / validation: Include scale, units, revision and validation status; no fake exports.

### m47 — Non-developable geometry
Purpose: This shape needs a different method. Layout type: states.
Primary action: Edit pattern. Reference: new proposal.
Content and fields: Geometry cannot be flattened exactly — Explain the reason; Review inputs — Preserve the project; Alternative method — Only if validated.
Implementation / validation: Do not output a misleading flat pattern. Warning uses text and icon, not color alone.

### mfamily-drawing — Drawing export preview
Purpose: Dimensioned vector drawing. Layout type: document.
Primary action: Export preview. Reference: new proposal.
Content and fields: Drawing title; Units and scale; Revision and print ruler; Geometry and dimensions.
Implementation / validation: No physical cutting template; preview only.

## 05 Cutting optimizer

### m48 — Cut job setup
Purpose: Choose stock and required pieces. Layout type: form.
Primary action: Optimize. Reference: new proposal.
Content and fields: Layout type — 1D / 2D; Stock dimensions —  — mm; Kerf —  — mm; Pieces & quantities — Add items; Rotation — Allowed / restricted.
Implementation / validation: Use 1D stock length or 2D sheets as applicable; validate kerf, grain and stock limits.

### m49 — 1D cut layout
Purpose: Stock length · illustrative layout. Layout type: cut.
Primary action: Save plan. Reference: new proposal.
Content and fields: Used — —; Waste — —; Offcut — —.
Implementation / validation: Bars and kerf from actual solver; unplaced pieces explicitly listed.

### m50 — 2D cut layout
Purpose: Optimize material usage and reduce waste. Layout type: cut.
Primary action: Export PDF. Reference: original crop 5.
Content and fields: Used — —; Waste — —; Offcut — —.
Implementation / validation: Approved result styling; all percentages and geometry must come from solver output.

### m51 — Stock & offcuts
Purpose: Reuse available workshop material. Layout type: list.
Primary action: Add stock. Reference: new proposal.
Content and fields: Stock sheets — Grade · dimensions; Bars and profiles — Length · quantity; Reusable offcuts — Dimensions · source job.
Implementation / validation: Track available vs reserved stock; do not double-count reusable offcuts.

### m52 — Compare cut plans
Purpose: Compare feasible plans. Layout type: compare.
Primary action: Choose plan. Reference: new proposal.
Content and fields: Plan — A — B; Used material — — — —; Waste — — — —; Unplaced pieces — — — —; Offcuts — — — —.
Implementation / validation: Infeasible report lists pieces and constraints; never mark incomplete plans complete.

### mcut-pieces — Pieces & quantities
Purpose: Edit required pieces. Layout type: form.
Primary action: Return to setup. Reference: new proposal.
Content and fields: Part label —  — ; Length —  — mm; Width (2D) —  — mm; Quantity —  — pcs; Rotation — Allowed / restricted.
Implementation / validation: Preserve stable IDs; add/delete rows; check stock constraints.

### minfeasible — Incomplete cut plan
Purpose: Some pieces cannot be placed. Layout type: states.
Primary action: Edit setup. Reference: new proposal.
Content and fields: Unplaced pieces — List each missing piece; Stock constraints — Review kerf and grain; Action — Change stock or piece list.
Implementation / validation: Never claim all pieces fit.

## 06 Workshop management

### m53 — Quote builder
Purpose: Prepare an estimate from the project. Layout type: form.
Primary action: Preview quotation. Reference: new proposal.
Content and fields: Customer — Select record; Material — From project BOM; Labour —  — hours; Overhead —  — currency; Tax / discount — Configure.
Implementation / validation: Editable line items and currency; totals from actual inputs. No tax assumptions by country.

### m54 — Quotation preview
Purpose: Review before export. Layout type: document.
Primary action: Export PDF. Reference: new proposal.
Content and fields: Workshop details; Customer and project; Line items and quantities; Subtotal, taxes, total; Terms and validity.
Implementation / validation: Use user-entered business data. Document preview must match exported file.

### m55 — Inventory
Purpose: Manage workshop stock. Layout type: list.
Primary action: Add inventory item. Reference: new proposal.
Content and fields: Material stock — Available and reserved — 56; Spare parts — Quantity and location — 56; Low stock — Actual thresholds — 56.
Implementation / validation: Show real data and filters; no invented counts.

### m56 — Inventory item & ledger
Purpose: Stock item record. Layout type: workspace.
Primary action: Record movement. Reference: new proposal.
Content and fields: Item details — Unit and location; Current quantity — Calculated balance; Movement history — In / out / adjustment; Linked jobs — Traceability.
Implementation / validation: Append-only transaction history; validation and explicit correction policy.

### m57 — Customers
Purpose: Manage customer records. Layout type: list.
Primary action: Add customer. Reference: new proposal.
Content and fields: Customer list — Search by name; Customer detail — Contact and jobs.
Implementation / validation: Local storage; avoid unnecessary personal data. Add/edit and deletion confirmations.

### m58 — Reports
Purpose: Export workshop records. Layout type: list.
Primary action: Generate report. Reference: new proposal.
Content and fields: Job reports — PDF; Stock movements — CSV; Quotations — PDF; Cost summary — CSV / PDF.
Implementation / validation: Date filters, preview, export success/failure; report actual data only.

### m59 — Project workspace
Purpose: One job, connected artifacts. Layout type: workspace.
Primary action: Create quote. Reference: original crop 6.
Content and fields: Parts — Saved verified records — 23; Designs — Pattern and 3D models — 41; Cut plans — Optimizer results — 50; Quote — Estimate and export — 53; Stock — Reserved and consumed — 55.
Implementation / validation: Expanded version of approved project detail; no fake counts or readiness states.

### mcustomer-edit — Customer details
Purpose: Create or edit a customer. Layout type: form.
Primary action: Preview save. Reference: new proposal.
Content and fields: Name —  — ; Contact —  — ; Address —  — ; Notes —  — .
Implementation / validation: Local customer records; fields optional except name.

### mstock-move — Record stock movement
Purpose: Add a traceable transaction. Layout type: form.
Primary action: Review movement. Reference: new proposal.
Content and fields: Movement — In / Out / Adjustment; Quantity —  — ; Unit — Select unit; Reason —  — ; Linked job — Optional.
Implementation / validation: No stock mutation in HTML; production must enforce balance and ledger.

### mquote-lines — Quotation line items
Purpose: Edit material, labour and other costs. Layout type: form.
Primary action: Return to quotation. Reference: new proposal.
Content and fields: Description —  — ; Quantity —  — ; Unit price —  — Currency; Discount —  — %.
Implementation / validation: Use exact currency precision; taxes configured explicitly.

## 07 Machine Doctor & service

### mMD — Machine Doctor
Purpose: Diagnose faults and plan safe inspections. Layout type: list.
Primary action: Choose a relevant destination. Reference: original crop 8.
Content and fields: Symptom Check — Guided questions — 60; Component Inspection — Reviewed checklist — 65; Maintenance Guide — Machine records — 62.
Implementation / validation: Approved reference hub has no distinct row in the 66-entry phase tables. Keep it explicit; reconcile count with owner.

### m60 — Fault tree runner
Purpose: Guided symptom check. Layout type: choice.
Primary action: Continue. Reference: new proposal.
Content and fields: Unusual noise or vibration; Excessive temperature; Reduced performance; Other symptom.
Implementation / validation: Example symptom categories only; validated safety content required. Isolate hazardous energy before inspection; no live unsafe tests.

### m61 — Possible causes
Purpose: Diagnostic guidance, not a confirmed diagnosis. Layout type: result.
Primary action: Continue inspection. Reference: new proposal.
Content and fields: Possible cause — Reviewed knowledge required; Differentiating question — Next observation; Safe inspection — Reviewed procedure; Escalation — Qualified technician.
Implementation / validation: Show uncertainty, sources and stop conditions; no fabricated diagnosis or instructions for unsafe work.

### m62 — Machines
Purpose: Manage equipment records. Layout type: list.
Primary action: Add machine. Reference: new proposal.
Content and fields: Machine records — Search equipment — 63; Service due — From actual schedules — 66.
Implementation / validation: Machine Doctor entry hub is separately referenced below; equipment list has no fake readings.

### m63 — Machine record
Purpose: Equipment profile. Layout type: workspace.
Primary action: Add service entry. Reference: new proposal.
Content and fields: Identification — Model and serial; Nameplate — Confirm OCR; Service history — Actual records — 64; Inspection — Checklist — 65; Maintenance reminders — Schedule — 66.
Implementation / validation: QR identification, nameplate capture and local service data. No automatic machine diagnosis.

### m64 — Service log entry
Purpose: Record completed work. Layout type: form.
Primary action: Save entry. Reference: new proposal.
Content and fields: Date — Select date; Work performed — Enter notes; Parts replaced — Link records; Next service — Optional.
Implementation / validation: Attach photos where authorized; no fake technician signatures.

### m65 — Inspection checklist
Purpose: Perform a reviewed safe inspection. Layout type: check.
Primary action: Save inspection. Reference: new proposal.
Content and fields: Equipment isolated where required; Inspect externally for visible damage; Record observations; Review unresolved items.
Implementation / validation: Illustrative checklist UI only. Actual steps require expert review, job-specific risk assessment and safe conditions.

### m66 — Maintenance reminders
Purpose: Set local service reminders. Layout type: form.
Primary action: Save reminder. Reference: new proposal.
Content and fields: Machine — Select equipment; Due date — Select date; Interval — Optional; Notifications — Permission status.
Implementation / validation: Show permission denied and missed reminders; no notification badge unless real.

### mmachine-edit — Equipment details
Purpose: Add or edit equipment. Layout type: form.
Primary action: Review record. Reference: new proposal.
Content and fields: Machine name —  — ; Manufacturer —  — ; Model —  — ; Serial number —  — ; Location —  — .
Implementation / validation: QR/nameplate data require confirmation.

### mnameplate — Nameplate / QR confirmation
Purpose: Review recognized equipment text. Layout type: form.
Primary action: Confirm record. Reference: new proposal.
Content and fields: Model —  — ; Serial number —  — ; Equipment ID —  — .
Implementation / validation: OCR/QR sample only; no camera or inference.

## 08–09 3D Engineering & Design Studio

### mmodel-library — 3D model library
Purpose: Choose a verified model. Layout type: grid.
Primary action: Choose a relevant destination. Reference: new proposal.
Content and fields: Bearing — bearing — 67; Motor — motor — 67; Gear assembly —  — 67; Pulley system —  — 67.
Implementation / validation: Only licensed verified-scale models ship.

### m67 — 3D viewer
Purpose: View and inspect mechanical components. Layout type: viewer.
Primary action: Model details. Reference: original crop 11.
Content and fields: Rotate; Explode; Measure; Layers.
Implementation / validation: Reference approved. Real model, layer data and dimensions required; no static picture passed off as an interactive model.

### m68 — Model detail & labels
Purpose: Explore a mechanical component. Layout type: detail.
Primary action: Open viewer. Reference: new proposal.
Content and fields: Component family — Bearing; Parts and labels — Model metadata; Dimensions — Verified model scale; Source and licence — Required.
Implementation / validation: Exploded and sectional views require valid model topology and rights.

### m69 — Drawing annotation
Purpose: Calibrate a drawing or photo. Layout type: canvas.
Primary action: Save annotation. Reference: new proposal.
Content and fields: Known reference length; Scale calibration; Add annotation.
Implementation / validation: Measurement only after known-scale calibration; warn about perspective and uncertainty.

### m70 — Polygon nesting setup
Purpose: Advanced cutting setup. Layout type: form.
Primary action: Optimize layout. Reference: new proposal.
Content and fields: Sheet dimensions —  — mm; Import outlines — Choose file; Kerf / spacing —  — mm; Rotation / grain — Configure.
Implementation / validation: Validate closed nonintersecting polygons, scale and solver constraints.

### m71 — Mechanical Design Studio
Purpose: Assemble simple mechanical mechanisms. Layout type: studio.
Primary action: Inspect motion. Reference: new proposal.
Content and fields: Components; Constraints; Motion; Properties.
Implementation / validation: Touch-first canvas, inspector panel and component palette. No promise of general CAD/FEA; supported mechanisms only.

### m72 — Components & properties
Purpose: Configure selected component. Layout type: form.
Primary action: Apply to assembly. Reference: new proposal.
Content and fields: Component — Gear / shaft / bearing / pulley; Dimensions —  — mm; Connection — Select constraint; Material — Optional verified record.
Implementation / validation: Validate geometry and constraints; undo/redo and selection remain accessible.

### m73 — Motion readout & export
Purpose: Inspect validated simple mechanism motion. Layout type: result.
Primary action: Save assembly. Reference: new proposal.
Content and fields: Input speed — — rpm; Output speed — — rpm; Ratio — —; Constraints — Validation status.
Implementation / validation: Only supported equations; disclose assumptions and invalid constraints; no certification or general physics claims.

### massembly-export — Assembly export
Purpose: Choose a supported output. Layout type: choice.
Primary action: Preview export. Reference: new proposal.
Content and fields: Project file; Supported geometry export; Motion summary.
Implementation / validation: Exact export formats pending engine approval.

## Calculator variants (14)

All use a shared form/result shell with a named tool, relevant input reference, labelled unit-aware fields, numerical result(s), verified formula and assumptions, saved presets/history, invalid-input and unit-change states. The field lists are design proposals; confirm each exact required variable, units and domain against the PRD and technical reviewer before coding.

### C01 Gear ratio & output RPM
Inputs: Driver teeth · teeth; Driven teeth · teeth; Input speed · rpm.
Results: Output speed · rpm; Gear ratio · :1; Ideal torque multiplier · ×.
Illustrative diagram: gear. No verified formula in the preview.

### C02 Torque & power
Inputs: Torque · N·m; Rotational speed · rpm.
Results: Power · kW.
Illustrative diagram: gear. No verified formula in the preview.

### C03 Pulley speed
Inputs: Driver diameter · mm; Driven diameter · mm; Input speed · rpm.
Results: Output speed · rpm; Speed ratio · :1.
Illustrative diagram: belt. No verified formula in the preview.

### C04 Belt length
Inputs: Driver diameter · mm; Driven diameter · mm; Centre distance · mm; Belt arrangement · Open,Crossed.
Results: Belt length · mm.
Illustrative diagram: belt. No verified formula in the preview.

### C05 Steel & profile weight
Inputs: Material grade · Select grade; Profile · Plate,Round bar,Tube,Rectangular hollow; Length · mm; Width / diameter · mm; Thickness · mm; Quantity · pcs.
Results: Total mass · kg; Volume · m³.
Illustrative diagram: stock. No verified formula in the preview.

### C06 Pipe & tank volume
Inputs: Shape · Cylinder,Pipe; Inner diameter · mm; Length · mm.
Results: Internal volume · L.
Illustrative diagram: cylinder. No verified formula in the preview.

### C07 Thermal expansion
Inputs: Material grade · Select grade; Initial length · mm; Temperature change · °C.
Results: Length change · mm.
Illustrative diagram: stock. No verified formula in the preview.

### C08 Pressure & force
Inputs: Pressure · bar; Effective area · mm².
Results: Force · N.
Illustrative diagram: cylinder. No verified formula in the preview.

### C09 Spring rate
Inputs: Wire diameter · mm; Mean coil diameter · mm; Active turns · turns; Shear modulus · GPa.
Results: Spring rate · N/mm.
Illustrative diagram: spring. No verified formula in the preview.

### C10 Machining speed & feed
Inputs: Tool diameter · mm; Cutting speed · m/min; Feed per tooth · mm; Number of teeth · teeth.
Results: Spindle speed · rpm; Feed rate · mm/min.
Illustrative diagram: bolt. No verified formula in the preview.

### C11 Material density
Inputs: Mass · kg; Volume · m³.
Results: Density · kg/m³.
Illustrative diagram: stock. No verified formula in the preview.

### C12 Pump flow & head
Inputs: Flow rate · L/min; Head · m; Fluid density · kg/m³; Efficiency · %.
Results: Hydraulic power · kW; Estimated input power · kW.
Illustrative diagram: motor. No verified formula in the preview.

### C13 Fits & tolerances
Inputs: Nominal diameter · mm; Hole class · Select class; Shaft class · Select class; Standard edition · Select verified edition.
Results: Minimum clearance · mm; Maximum clearance · mm.
Illustrative diagram: bearing. No verified formula in the preview.

### C14 Welding cost
Inputs: Weld length · m; Consumable quantity · kg; Consumable unit cost · Currency/kg; Labour time · h; Hourly rate · Currency/h.
Results: Estimated cost · Currency.
Illustrative diagram: stock. No verified formula in the preview.

## Fabrication variants (8)

Each variant requires a technically approved annotated diagram, valid ranges, independent dimensions, allowed allowances, real scale 2D geometry, optional 3D, BOM and export. V4 flat patterns are explicitly nonusable schematic illustrations. Nondevelopable geometry must never output a false exact flat pattern.

### F01 Cylinder
Proposed fields: Diameter · mm; Length · mm; Thickness · mm; Seam allowance · mm.
Preview shape: cylinder. Verify geometry independently.

### F02 Concentric cone / reducer
Proposed fields: Large diameter · mm; Small diameter · mm; Axial height · mm; Thickness · mm.
Preview shape: cone. Verify geometry independently.

### F03 Segmented elbow
Proposed fields: Pipe diameter · mm; Centreline radius · mm; Elbow angle · °; Segments · pcs; Thickness · mm.
Preview shape: elbow. Verify geometry independently.

### F04 Offset reducer
Proposed fields: Large diameter · mm; Small diameter · mm; Height · mm; Offset · mm; Thickness · mm.
Preview shape: offset. Verify geometry independently.

### F05 Hopper
Proposed fields: Top width · mm; Top depth · mm; Outlet width · mm; Outlet depth · mm; Height · mm.
Preview shape: hopper. Verify geometry independently.

### F06 Square-to-round
Proposed fields: Square side · mm; Round diameter · mm; Height · mm; Offset · mm; Thickness · mm.
Preview shape: transition. Verify geometry independently.

### F07 T-branch / intersection
Proposed fields: Main pipe diameter · mm; Branch diameter · mm; Intersection angle · °; Offset · mm.
Preview shape: branch. Verify geometry independently.

### F08 Flange / bolt circle
Proposed fields: Outer diameter · mm; Bore diameter · mm; Pitch circle diameter · mm; Hole diameter · mm; Hole count · pcs.
Preview shape: flange. Verify geometry independently.
