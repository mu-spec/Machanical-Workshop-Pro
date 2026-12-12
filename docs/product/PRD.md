# MASTER PRD — Mechanical Workshop Pro
**Platform:** Android + Flutter · **Version 1.0** · 12 December 2026 · Master specification
**Tagline:** Identify. Design. Fabricate. Maintain.

> A premium, offline-first mechanical engineering utility for real workshop jobs. Not a game, not a theory textbook, and not an unstructured collection of calculators.

| Product direction | Delivery approach |
|---|---|
| Practical mechanical workflows | Phased Arena AI implementation |
| Professional visual identity | Design approval before implementation |
| Verified engineering data | Tests and reviewer sign-off before release |
| Android first | Flutter, local storage, optional paid features |

**Document control.** Prepared for the product owner and Arena AI implementation team. Retain this file as the source of truth. No phase may silently redesign, remove or replace previously approved behavior.

**The product promise.** A technician can find a part, a fabricator can produce a cutting template, and a workshop owner can turn the same job into an organized quote and service record — without jumping between unrelated apps.

*Release scope: the complete roadmap is specified; only verified, usable modules become visible. Final branding, supported Android range and monetization prices require owner approval.*

---

## PRODUCT / 01 — Product definition & scope
**One workspace, a few clear jobs to do.**

### Users and jobs to be done
- **Mechanics and technicians:** identify replacement bearings, fasteners, seals, belts and fittings; investigate machine faults using verified references.
- **Fabricators and pipefitters:** generate accurate flat patterns, optimize stock cuts, estimate materials and export useful shop drawings.
- **Small workshop owners:** manage jobs, quotations, stock, service history and machine records without enterprise complexity.
- **Engineering students and enthusiasts:** inspect interactive mechanical parts and simulate simple mechanisms, without turning the app into a course or game.

### Product principles
- **Lead with actions, not features.** Every screen has one obvious primary action and a visible result. Progressive disclosure for advanced parameters.
- Keep everything related to a job connected: part selection, geometry, cut plan, materials, quote and report. Support quick standalone use too.
- **Offline by default;** no mandatory registration, remote calculation, cloud service or AI dependency for core work.
- **Accuracy, traceability and safety are product features.** Never invent standards, specifications, diagnoses or CAD data.

### Scope boundaries
No game levels, points, social feed, generic engineering articles, unrelated electrical/circuit modules, enterprise ERP, full CAD/FEA, certified inspection, autonomous diagnosis or safety-critical machine control. Avoid duplicate calculators and unnecessary onboarding.

### Success targets (proposed, not forecasts)
In usability testing, at least 8 of 10 target users complete each core task unassisted; find a tool within two taps from Home; recover saved projects after restart; complete a fabrication-to-quote flow without re-entering dimensions. Track opt-in aggregate first-task completion, return usage, crashes and export success; never collect job contents by default.

---

## PRODUCT / 02 — Competitor evidence & decisions
**Use observed complaints to set measurable requirements.**

| Competitor / evidence | Required response |
|---|---|
| TOLAN Engineering Tools: all-in-one references, 3D and calculators; review mentions poor German terminology. | Consistent premium UI; technical glossary; verified terminology. |
| SKF Bearing Assist: search and mounting workflows. | Manufacturer-neutral identification, verified specifications and source-linked matches. |
| Fabora: fabrication, cutting, quoting; subscription pricing concerns in prior review sample. | Offline workflow; clear limits; affordable one-time offline option. |
| Pipefitter Tools: prior reports of metric crashes and internet dependence. | Metric/imperial regression tests; offline access; no forced login. |
| CutList Optimizer: panel layouts; prior requests for row editing and shapes. | Editable lists, stock constraints, reusable offcuts and integrated fabrication. |
| Flat Pattern Bend Calculator: established patterns and export. | Correct seams, thickness, bend allowances and manufacturing-ready verification. |
| MaintainX / UpKeep: work orders and assets; prior upload/login complaints. | Simple local workshop records; robust save, backup and export. |
| MotionGen / Mobius iVibe: mechanism simulation and diagnostic references. | Clear constraints and guided investigation, not opaque diagnosis. |

Earlier research sampled 23 listings; four were reported at 1M+ cumulative installs. Those milestones establish demand for individual tools, not demand for the combined product. Reviews were selected, not exhaustive; older issues may have been fixed. No reliable country-specific Play Store volumes were obtained.

**Positioning.** Compete on connected practical work, offline reliability and technical correctness — not on having the greatest number of buttons. Validate initial keywords and acquisition costs before scaling.

---

## EXPERIENCE / 03 — Information architecture
**Four navigation destinations. Three visible home actions.**

| Destination | What belongs here |
|---|---|
| **Home** | Search; three large task cards: Find a part, Fabricate a part, Diagnose a machine. Recent project (if any); compact quick access to favorites. |
| **Tools** | Grouped list: Identify; Design & fabricate; Diagnose & maintain; Engineering resources. Each group opens a dedicated screen. |
| **Projects** | Jobs and drafts; project detail with parts, designs, cut plans, quotes, service records and reports. |
| **Library** | 3D models, material grades, verified reference tables, saved favorites. Settings accessed through header, not a fifth main tab. |

### Home structure — portrait mobile
Header: wordmark + settings. Search: "Find a part or tool". Hero: Find a part (bearing/fastener render). Two large secondary cards: Fabricate a part and Diagnose a machine. Recent project: one concise row. Bottom bar: Home · Tools · Projects · Library. **Hide diagnostics until approved; use Cut Optimizer as the third card in early builds.**

### Interaction rules
- Quick search returns **grouped results** (parts, tools, projects) with typed filters; exact designation wins over fuzzy results. Search, favorites and recent work are local.
- **Tool detail:** clear title, small visual, essential inputs, persistent Calculate/Find/Generate button; result screen shows headline result, assumptions, Save/Export. Advanced settings collapse by default.
- Use **sheets** for selection, **full screens** for complex editors, confirmation only for destructive operations. Back retains inputs; unsaved work is recoverable.
- **First launch:** optional two-screen welcome (benefit + units); skip; no mandatory profile or tutorial. Ask permissions only when relevant.

### Copy rules
Use labels such as "Inner diameter", "Find matches", "Save to job". One short supporting line when necessary. Long theory, derivations, help and standards stay behind "Details". Avoid generic marketing copy, duplicate labels, empty cards, tiny text, and placeholder modules.

---

## DESIGN / 04 — Premium visual system
**Proposed direction: Precision Workshop — clean, technical, confident.**

Research basis: IBM Carbon typography and icon guidance (clear hierarchy and disciplined icon use), Phosphor icon family (consistent weights), Onshape mobile CAD (touch-first workspaces), and Flutter accessibility guidance. Use these as references, not templates to copy. [D1–D5]

| Token | Value | Usage |
|---|---|---|
| Canvas | `F4F6F5` | Cool off-white, main background |
| Surface | `FFFFFF` | Cards, sheets and forms |
| Ink | `192C35` | Main headings and values |
| Muted | `536671` | Supporting text; validate contrast |
| Primary | `12665F` | Primary actions, selection, links |
| Accent | `B65B22` | Rare technical highlight; not a second CTA |
| Border | `DCE4E3` | Dividers, subtle outlines |
| Error / success | `B42318` / `18734E` | Status only, paired with label/icon |

### Typography & layout
Proposed app fonts: **IBM Plex Sans** for UI and **IBM Plex Mono** for measured values/part codes (verify redistribution license and bundle locally). Screen title 26–28sp semibold; section title 18–20sp; body/input 16sp; label 14sp; captions ≥12sp; key result 28–36sp with tabular numerals. Use 8dp grid (4dp fine increments), 20dp screen margins, 12–16dp card gaps, 16dp card radius and restrained elevation. No gradient-heavy generic cards or rainbow colors.

### Icons
Use **Phosphor Regular (24dp)** for navigation and actions, selected Fill only when useful. Create **original engineering pictograms** (bearing, fitting, reducer, gearbox) on a matched 24dp grid. All icons carry semantic labels; no emoji or mixed stock icon sets. Minimum touch area 48×48dp. [D2–D4]

---

## DESIGN / 05 — Visual assets & screen standards
**No generic assets. No blurry images. No text-heavy screens.**

### Art direction and asset pipeline
- Create **original, accurate 3D hero renders** in a consistent industrial studio: brushed steel, controlled reflections, neutral pale background, soft shadows, 3/4 camera. Main motifs: bearing, bolt and nut, metal reducer, pump, stock sheets, gearbox. **No people or random factory stock photos.**
- Source models from owner-created 3ds Max assets or properly licensed libraries; maintain asset manifest (author, source, license, attribution, source file, export date). **Never copy competitor assets.**
- Hero/card renders: master at least 1600px wide, 2x/3x exports as WebP or AVIF if supported; preserve safe crop. Aim 80–200 KB per card asset; verify sharpness on real devices. Use SVG for technical drawings and icons; no rasterized text.
- GLB/glTF assets: consistent real-world scale, PBR materials, mesh compression if verified, named components, separate movable parts and animation clips. Provisional 1–3 MB per standard model; larger optional packs only after performance review. No broken images, network URLs or placeholder assets in production.

### Screen acceptance standards
- Approve a moodboard, token sheet, icon sample, **six original render samples** and annotated Home/Tool/Result/Project/3D editor screens before building the feature screens. Show portrait and small-phone views. Owner chooses or requests revision; lock approved assets and theme.
- Support **320–430dp** portrait widths, landscape editors and tablet adaptation; safe areas, keyboard, text scaling up to **200%**, TalkBack, high contrast and reduced-motion alternatives. Use semantic focus order and explicit error text.
- Show relevant diagrams adjacent to fields, units next to values, clear empty/loading/error states and one primary CTA. Avoid nested scroll traps, giant headers, dense card walls, hidden results or tiny hit targets.

### Design review deliverables
Screen matrix, asset board, token source files, screenshot set, golden tests and an accessibility checklist. No change to approved visual identity without owner approval. **Actual imagery is a Phase 00 deliverable**, not represented as completed in this PRD.

---

## ARCHITECTURE / 06 — Flutter implementation contract
**Native-quality UI, independent engines, reliable local data.**

| Layer | Requirements |
|---|---|
| UI | Flutter stable, Material 3 primitives with custom theme; feature-first screens; Riverpod or agreed equivalent; go_router; reusable input, result and project components. |
| Domain | Pure Dart engines: units, catalog matching, fabrication geometry, optimization, costing and mechanisms. No UI logic in formulas. Typed result/error models. |
| Data | Drift/SQLite with repositories, transactions, migrations, indexed search and schema versioning; local private files for documents and assets. |
| Rendering | CustomPainter for accurate 2D geometry; touch-controlled offline WebGL/glTF viewer in embedded surface or validated native alternative. Separate rendering from numerical truth. |
| Services | Local notifications, permission-gated OCR, file picker/export via Android sharing, billing adapter, optional crash analytics with consent. No cloud by default. |

### Core data entities
Project, Customer, PartSpec, PartMatch, CatalogSource, MaterialGrade, CalculationRun, FabricationDesign, Pattern, StockItem, CutPlan, Offcut, Quote, QuoteLine, Machine, Inspection, ServiceRecord, FaultCase, InventoryItem, StockTransaction, Attachment, ModelAsset, MechanismDesign and AppSettings. IDs stable; timestamps, version, unit system, source revision and project references where relevant. Store measurement values canonically in **SI**, original entered units separately; use **integer minor currency units** or decimal arithmetic.

### Platform decisions
Android first; Flutter project with pinned SDK/dependencies and reproducible Gradle build. Proposed minSdk 24 and ARM64-first physical testing; confirm whether older Android and ARMv7 are supported before locking. Target API 36 or higher per current Play requirements, recheck at release [D7]. Use app-specific package ID approved by owner. **No signing keys or secrets in Git.**

### Files and project contract
Versioned JSON backup + manifest/checksums and attachments; transactional import with preview, duplicate handling and rollback. Autosave drafts; preserve user data on upgrade; exports are separate immutable snapshots. Local private storage; no broad storage permissions.

---

## ENGINEERING / 07 — Accuracy, safety & data provenance
**Professional-looking outputs must also be technically defensible.**

### Numerical and catalog rules
- Each formula has a source, edition/date, assumptions, supported domain, units, known examples, error limits and technical reviewer. Maintain formula registry and tests. Do not scrape or redistribute copyrighted standards or manufacturer tables without permission.
- Create a versioned catalog import pipeline: source URL/document, license, date, manufacturer, designation, dimensions, tolerances and confidence. Reject missing required values; distinguish measured, estimated and manufacturer values. Never fabricate catalog entries or cross-reference compatibility.
- Keep full internal precision; configurable display decimals, explicit rounding and unit conversions (1 in = 25.4 mm). Validate missing, impossible and out-of-range values; handle zero, extreme cases, non-finite values and invalid geometry.
- Verified calculations show formula/assumptions on demand. Numerical tolerances are defined per operation and tested against independent reference examples, not arbitrary blanket accuracy promises. Manufacturing exports require dimensional and geometry validation.

### Safety boundaries
- Parts with matching dimensions are **candidates, not automatically interchangeable**: check load, material, grade, clearance, seal, lubrication, temperature, speed and application constraints. No automatic safety-critical recommendations.
- **Machine Doctor is decision support:** possible causes, missing information, manufacturer manual reference and safe inspection boundaries. Do not instruct live electrical, pressurized, rotating or hot equipment work. Require safe isolation and qualified technician where appropriate.
- No certified pressure-vessel, structural, lifting or high-risk load design claims. Label educational mechanisms and estimates; do not imply professional certification. Technical sign-off required before any module ships.

### Quality evidence
Record test fixtures, reference sources, review decisions and unresolved limitations in `docs/engineering/verification.md`. Unreviewed features are disabled/hidden in production, not shipped with a disclaimer instead of correctness.

---

## IMPLEMENTATION / PHASE 00 — Research & design approval
**Lock the experience before coding the app.**

**Build requirements**
- Create a reference board from Carbon, Phosphor, Onshape mobile and selected premium industrial tools; document what is borrowed as a principle, not copied as UI. Verify asset and font licenses.
- Deliver the app's visual direction, exact color tokens, typography, icon family, **6 render samples**, navigation and high-fidelity screens for **Home, Tools, Bearing Finder, Fabrication, Cut Plan and Project**.
- Define product ID, Android support, asset budget and database sources. Create screen inventory and technical validation matrix; prioritize approved scope.

**Acceptance gate**
- Owner explicitly approves visual board and screen hierarchy; no generic template design. **Home has no more than three main task cards.**
- Assets are crisp, consistent and license-tracked; accessibility checks and 320dp layout demonstrated. Unresolved data licensing and formula sources are listed as blockers.

**Arena AI phase instruction:** Implement Phase 00 only. Research and present design reference links, moodboard, original or licensed asset samples, tokens and screen prototypes. Do not begin production feature coding or invent missing catalog data. Record decisions in `docs/design/` and `docs/product/`. Obtain owner approval before continuing.

---

## IMPLEMENTATION / PHASE 01 — App foundation & local workspace
**Build the polished shell and reliable project infrastructure.**

**Build requirements**
- Set up Flutter repo, linting, CI, architecture and dependency lock. Implement approved theme, reusable components, onboarding/units, Home, Tools, Projects, Library, Settings and global search skeleton. Only approved functional tools appear; **no dead buttons.**
- Create Drift schema, repository interfaces, migrations, typed errors, local autosave, project create/rename/archive/delete, attachment handling, settings, unit conversion and backup/restore. Add project-linked data contracts for later phases.
- Implement shared result screen, validation components, keyboard handling, favorites and recents. Setup localization keys (English launch; locale-aware numbers). Design empty states with a single useful next action.

**Acceptance gate**
- Clean install, offline launch, create/edit/reopen project, restart, backup/restore, migration and destructive confirmation tests pass. No data loss or hardcoded demo results.
- Approved screenshots match tokens and spacing, no overflow at 320dp or 200% text scale. Analyze/test pass and local debug run documented.

**Arena AI phase instruction:** Implement Phase 01 only using the approved Phase 00 design. Read current repo and PRD; keep existing behavior. Create foundation, navigation and persistent projects; hide future tools. Add migrations, tests and screenshots. Do not implement later engines, publish, or build a release APK unless the owner requests it.

---

## IMPLEMENTATION / PHASE 02 — Mechanical parts identification
**Find real replacement candidates without guessing.**

**Build requirements**
- **Bearing Finder:** designation or bore/OD/width/type search; adjustable measurement tolerance, result ranking, seals, clearance, load/speed and source details. Compare and save candidates, no blanket equivalence. Support ball, roller, tapered, needle and thrust families when verified.
- **Fastener & thread identifier:** metric/imperial diameter, pitch/TPI, length, thread family, grade and material; visualize profiles, tapping-drill reference, compare nut/bolt dimensions. Include BSP/NPT/JIC fitting identification via verified profile tables, not universal compatibility.
- **Seal & belt finder:** O-ring ID/cross-section, oil seal ID/OD/width/material, belt profile/length; verified catalog and filters. Search by markings, use camera OCR for part numbers with manual confirmation; calibrated photo measurement deferred to Phase 08.
- Import catalog version, provenance and license metadata; editable local notes and favorite parts; attach candidates to job/stock. Provide offline matching and a clear **"No verified match"** state.

**Acceptance gate**
- Fixture: 20 × 47 × 14 mm returns verified 6204 candidates, explicitly distinguishing suffixes; unmatched inputs never fabricate results. Test metric/inch conversions, tolerances, OCR corrections and catalog migrations.
- Technical reviewer approves included catalog and compatibility limitations. Search and details function offline; no measurement or scanning claims beyond validation.

**Arena AI phase instruction:** Implement Phase 02 only. Build all supported parts identification workflows on Phase 01 repositories; use legally sourced, reviewed catalog data. Include diagram-led inputs and candidate comparison. Add catalog import tooling, fixtures and offline tests. If data is missing, disable that family and document why.

---

## IMPLEMENTATION / PHASE 03 — Engineering tools & materials
**A curated set of frequently used mechanical tools.**

**Build requirements**
- Implement a searchable, grouped calculator library: gear ratio/output RPM, torque-power, pulley speed, belt length, steel/profile weight, pipe/tank volume, thermal expansion, pressure-force, spring rate, machining speed/feed, material density, pump flow/head estimates, fits/tolerances and welding cost. Add tools only with verified formulas.
- **One calculator template:** contextual diagram, labeled inputs, unit selectors, Calculate, result, details (equations, assumptions, references), save/export to project. Support reusable presets and calculation history.
- **Material library:** specific grade, condition, density, strength/hardness, temperature limits, source and usage caveats; compare grades; link material to stock and fabrication. Include custom formula library with sandboxed arithmetic parser, units, input bounds and user-created label; never execute arbitrary code.

**Acceptance gate**
- Every enabled calculator has independent reference fixtures, valid-domain and invalid-input tests, unit round-trip and precision checks. Confirm gear example 20/40 teeth at 1500 RPM yields 750 RPM, ideal torque multiplier 2.
- No calculator wall on Home. Users can locate a specific tool within two taps or search; results reopen with original inputs, formula version and units.

**Arena AI phase instruction:** Implement Phase 03 only. Use a shared formula registry and pure Dart calculators with test fixtures. Build material grades, fits/tolerance tools and safe custom formula templates. Display results, assumptions and provenance. Hide unverified formulas; do not generate technical tables from AI guesses.

---

## IMPLEMENTATION / PHASE 04 — Fabrication Studio
**Convert a dimensioned part into a verified cutting pattern.**

**Build requirements**
- Parametric shapes: cylinder, concentric cone/reducer, segmented elbow, offset reducer, hopper, square-to-round, T-branch/pipe intersection and flange/bolt-circle layout. Release families individually when verified. Each has annotated dimensions, live 2D preview and optional 3D orbit.
- Inputs: dimensions, thickness, material, seam/overlap, bend radius, K-factor or verified bend table, kerf allowance, units and quantity where applicable. Distinguish neutral-surface development from outer dimensions. Warn on non-developable geometry and invalid intersections.
- Generate true-scale closed flat patterns, reference/bend lines, labeled dimensions and material area/weight; save versioned designs, duplicate, edit and generate BOM. Export DXF with explicit units/layers and scale-correct vector PDF with print ruler and tiled pages where needed.
- Pass geometry to cutting optimizer through a stable **Pattern DTO**; no re-entry of dimensions. No full CAD kernel or industrial pressure design claim.

**Acceptance gate**
- Check cylinder and cone patterns against analytical references, complex shapes against independent CAD fixtures; validate closure, scale, seam/bend allowances, bounding boxes and impossible geometry.
- Open exported DXF in independent CAD; measure sample PDF at actual size. Test mm/in, edits, undo and reopen. Technical review required for each released pattern type.

**Arena AI phase instruction:** Implement Phase 04 only. Build verified parametric fabrication engines, clean editors and 2D/3D previews. Add DXF and printable PDF exports, test independent fixtures and handoff contracts. No unsupported geometry, fake preview, or claims of manufacturing accuracy without evidence.

---

## IMPLEMENTATION / PHASE 05 — Cutting optimizer & stock
**Reduce material waste without losing job context.**

**Build requirements**
- **1D mode:** pipes, rods, tubes and bars. Inputs stock lengths/quantity, requested lengths/quantity, kerf, end trim, compatible material/profile, minimum reusable offcut and allowed angled ends. Start with validated straight-cut plans; angle cuts only with proven geometry.
- **2D mode:** rectangular sheets, kerf, trim, rotation rules, grain direction and guillotine constraint where applicable. Support manual part rows, reorder, CSV import, stock quantities and source project patterns. Advanced polygon nesting in Phase 08 after validation.
- Generate bounded-time feasible layouts with material usage, waste, cut sequence, unplaced pieces and estimated costs. Show original stock and reused offcuts. User can adjust constraints and compare plans. **Never claim mathematical optimality unless proven.**
- Save cut plan, reserve/consume stock atomically, create reusable offcuts and support undo/reversal. Export labeled PDF/CSV and material list to quotation workflow.

**Acceptance gate**
- Every piece placed at most requested quantity, within stock, no overlap, respecting trim/kerf/grain; report unplaced pieces explicitly. Test infeasible, large, repeated, fractional and mixed-unit cases.
- Run solver off main UI thread with progress/cancel. Fixture confirms no waste metric includes uncut reusable stock incorrectly; no double deduction of stock on retry.

**Arena AI phase instruction:** Implement Phase 05 only. Create tested 1D and 2D optimization engines and accessible graphical layouts. Connect fabrication patterns, stock/offcuts and BOM. Include clear feasibility checks, deterministic tests, cancellation and exports. Keep irregular nesting hidden until Phase 08 verification.

---

## IMPLEMENTATION / PHASE 06 — Workshop projects, quotes & inventory
**Turn a design into a real job without duplicate data entry.**

**Build requirements**
- **Project workspace:** customer, job number, status, notes, due date, attachments, parts, calculations, designs, cut plans, service links and exports. Provide standalone tool use plus "Save to project". Reusable templates and recent drafts.
- **Quote builder:** transfer BOM/material quantities from designs/cuts; labor, machine time, consumables, overhead, finishing, tax, markup versus margin, discounts and currency. Show estimated and actual costs separately; immutable issued quote versions.
- **Inventory:** parts, stock materials, offcuts, supplier, bin/location, min quantity, cost and QR labels. Record receipts, reserves, consumption, adjustments and returns; stock movements audited; no duplicate deductions.
- Branded PDF quotes, simple invoice/receipt records where configured, job history, profit estimate and CSV/PDF reports. No automatic payment processing, tax/legal compliance claims or full accounting suite.

**Acceptance gate**
- Complete reducer workflow from design to cut plan to BOM to quote with no re-entered dimensions; edit updates dependent draft or flags old snapshot.
- Test quote arithmetic, decimal currency, markup vs margin, inventory balance, cancellation/reversal, backup and export. Verify issued quotes stay unchanged when later prices change.

**Arena AI phase instruction:** Implement Phase 06 only. Connect existing domain modules into a project workspace. Add accurate quote calculations, inventory transactions, customer records and PDF export. Keep UI simple; avoid enterprise ERP. Add end-to-end tests covering a saved design through quotation and stock consumption.

---

## IMPLEMENTATION / PHASE 07 — Machine Doctor & service manager
**Support structured fault investigation and repeat maintenance.**

**Build requirements**
- Guided symptom trees for pumps, compressors, fans, gearboxes, conveyors and hydraulic equipment, with component diagrams. Input symptoms, model, context and observations; present possible causes, differentiating questions, safe next steps and manual links. **Do not claim confirmed diagnosis.**
- Fault data uses reviewed source, equipment applicability, revision, hazards and confidence. Nameplate OCR for model/serial/RPM/power, confirm before saving. Error-code finder only for verified manufacturer-specific entries. Optional recorded vibration/sound attachments, not automatic diagnosis.
- **Machine records:** asset ID, QR, model, serial, service intervals, inspection checklist, fault cases, service history, expenses, parts used, photos, contractor and documents. Local notifications and overdue tasks; manual rescheduling and service completion.
- Generate concise service/inspection report with observations, actions, unresolved items and signatures/notes where appropriate; link inventory transactions and projects.

**Acceptance gate**
- Offline diagnostic flow never returns invented causes or unsupported error codes. High-risk symptoms trigger safe-stop/service guidance; reviewer signs content.
- Test reminders across reboot/time-zone changes, denied permissions, QR lookup, photo storage, service completion and backup. No notification spam or misleading fault certainty.

**Arena AI phase instruction:** Implement Phase 07 only. Use reviewed, deterministic troubleshooting trees and machine service records; integrate existing stock/project data. Build safe OCR and QR workflows. Do not enable AI diagnosis, live repair guidance or unsupported fault tables. Provide technical review evidence and tests.

---

## IMPLEMENTATION / PHASE 08 — 3D library & advanced workshop tools
**Deliver visual understanding and reusable manufacturing outputs.**

**Build requirements**
- Interactive **GLB library**: bearings, fasteners, gears, shafts, pulleys, couplings, pumps, valves, hydraulic cylinders, gearboxes and workshop machines. Orbit/pan/zoom, reset, isolated part, exploded views, section views (only real geometry), labels and verified working animations. Start with a curated reviewed set, expand only as assets pass QA.
- Provide parametric 3D preview for supported fabrication shapes and dimension-driven component export. GLB/STL for visual/mesh use; **STEP only if validated CAD/B-rep engine and license are available. No mesh renamed as STEP.** Export exact DXF from geometry engine.
- Add drawing import/annotation (PDF/image, calibrated dimensions), optional photo measurement with known reference, plane/perspective calibration and uncertainty. **No phone-camera claim of metrology-grade accuracy.**
- Add irregular polygon nesting for validated simple closed profiles, orientation/spacing constraints, collision tests, unplaced reports and export; benchmark solver. Support optional model packs and offline fallback visuals.

**Acceptance gate**
- 3D model identities, dimensions, labels and motion reviewed. Viewer works offline, no blank canvas, handles unavailable GPU gracefully. Performance tested on 4 GB RAM Android reference device.
- Verify CAD exports against independent viewers and measurements; calibration tests show uncertainty; irregular plans pass overlap/containment tests. Hide unavailable export formats.

**Arena AI phase instruction:** Implement Phase 08 only. Integrate approved high-quality 3D assets and offline viewer. Add advanced export, annotation and nesting only when validated. Provide asset manifest, device profiling, independent CAD checks and fallback visuals. Do not introduce a game engine or fake 3D/CAD support.

---

## IMPLEMENTATION / PHASE 09 — Mechanical Design Studio
**An interactive mechanical workspace, not an engineering certification tool.**

**Build requirements**
- Build 2D drag-and-drop canvas with grid, snap, pan/zoom, component selection, properties, rotate, duplicate, delete, undo/redo and save/load. Components: gears, shafts, bearings, pulleys, belts and four-bar linkages; add only tested types.
- Define ports and constraints, meshing compatibility (module/pitch and center distance), fixed shafts, pulley axes, linkage joints and input motor speed. Visualize motion, direction, speed ratios and displacement using validated kinematic equations.
- Play/pause/step/reset controls, adjustable simulation speed and graph/readout, error messages for incompatible or overconstrained assemblies. Separate visual movement from numerical model; no unsupported load, fatigue, stress or collision claims.
- Export project diagrams and BOM; optional validated 3D representation linked to assembly. User can reuse verified parts from catalog. Keep advanced editor separate from daily workshop tools.

**Acceptance gate**
- Known gear ratios, rotation direction, pulley ratio and four-bar closure fixtures pass; reject incompatible gear geometry and invalid joints. Save/reload preserves topology and parameters.
- Performance and gestures tested on target phone; editor supports undo after movement/connect/delete and clear error recovery. No simulated certification or physical accuracy beyond tested scope.

**Arena AI phase instruction:** Implement Phase 09 only. Create deterministic mechanical kinematics and an intuitive editor using the existing domain/data architecture. Add component constraints, test cases, animations, save/export and accessibility alternatives. Do not expand into full CAD, FEA, collision physics or unrelated games.

---

## IMPLEMENTATION / PHASE 10 — Commercial release & quality gate
**Release a polished, trustworthy Android application.**

**Build requirements**
- Implement billing entitlement adapter, restore purchases, clear feature limits, offline cached entitlement behavior, transparent pricing and refund/support links. Proposed free core tools; one-time Pro for offline advanced tools and exports; optional subscription only for ongoing cloud costs (future approval).
- If AdMob approved: banner/native on passive screens only, optional rewarded access where clear; **no ads during calculations, measuring, diagnostics, editors, exports, onboarding or fault/safety warnings.** Consent, data safety disclosures and test ads in development.
- Complete localization architecture, English content; German/French/Spanish only after technical translation review. Metric/imperial, locale currency and decimal conventions. Include privacy policy, licenses, feedback, contact and local data delete/export.
- Prepare Play listing, icon, feature graphic, real device screenshots, release notes, signed AAB and versioning. Check current target SDK, 64-bit, 16 KB page-size compatibility for native libraries, billing/ads/permissions policies and Play testing requirements.

**Acceptance gate**
- All exposed features verified; no stub menus, fake data, broken assets, crashes or unresolved critical/high defects. Full regression, migration, offline, purchase and accessibility tests; owner approves final device screenshots.
- Signing owner-controlled; no keys committed; release build only upon explicit authorization. Verify AAB with Play internal/closed testing as applicable before production.

**Arena AI phase instruction:** Implement Phase 10 only after owner approves the scope and QA evidence. Integrate compliant monetization, privacy and release configuration; run full regression and real-device tests. Do not publish or sign with unknown keys. Produce release checklist, screenshots and build instructions; build only when authorized.

---

## DELIVERY / 08 — Arena AI operating protocol
**Apply one phase at a time. Preserve the existing project.**

### Master instruction to prepend to every phase prompt
> You are the implementation engineer for Mechanical Workshop Pro. Read this PRD, existing repository, architecture decisions and last approved phase. Implement only the requested phase. Follow the approved design tokens, assets and navigation. Do not replace working features, change product identity, add unrelated modules, introduce fake data or make unapproved UI changes. If a dependency, catalog, asset or technical reference is missing, document it and keep affected functionality unavailable. Use source-backed engineering data and independent tests. Do not claim success for work not executed.

### Required work sequence
- Inspect repository and git status; identify affected files and dependencies; state scope, risks and acceptance criteria. Preserve user edits and existing tests.
- Implement in small coherent changes. Keep business logic testable, use source manifests, migrate data safely, avoid hardcoded placeholders. Update docs and golden screenshots.
- Run `dart format` (changed files), `flutter analyze`, `flutter test`, relevant integration tests and debug verification where environment permits. Report exact commands and results, not invented pass counts.
- Provide a change summary, known blockers, screenshots, tests, data-source/licensing evidence, migration notes and manual QA steps. Commit and push only to the approved GitHub repo/branch when requested. No APK/AAB by default; owner pulls and tests locally.

### Owner review checklist
Review on real phone: main navigation, font size, artwork sharpness, loading/error states, calculations, saved work, offline mode and phase-specific acceptance. Approve explicitly before next phase. No scope creep; changes to approved design or data model require a recorded decision.

### Suggested repo docs
`docs/product/PRD.md` · `docs/design/tokens.md` · `docs/design/asset_manifest.csv` · `docs/engineering/formulas.md` · `docs/engineering/verification.md` · `docs/qa/phase-N.md` · `CHANGELOG.md`. Use versioned migrations, test fixtures and source references in the repo.

---

## DELIVERY / 09 — Release strategy & test matrix
**Complete roadmap, staged exposure. Do not launch half-built tools.**

| Milestone | Scope and gate |
|---|---|
| Internal prototype | Phases 00–01; approved UI, persistence and navigation. No public release. |
| First usable beta | Phases 02–05; identify, calculate, fabricate and optimize; real jobs can be saved. Only reviewed families visible. |
| Workshop beta | Phases 06–07; integrated projects, quoting, stock and machine service. Pilot with mechanics and fabricators. |
| Full product | Phases 08–10; validated 3D library, design tools, mechanical simulator, billing and Play-ready AAB. Optional phased release only after owner approval. |

### Cross-phase QA targets (proposed)
Cold launch target ≤3 seconds and local indexed search ≤300 ms on chosen midrange ARM64 device; 3D view target ≥30 fps for standard assets; solve typical 50-piece cutting jobs within 5 seconds or show progress/cancel; no main-thread stalls. Measure on an actual device and adjust targets only with documented evidence. Initial app download budget **≤100 MB**; optional asset packs separated if needed.

| Test area | Minimum evidence |
|---|---|
| Functional | Core end-to-end flows; invalid and boundary inputs; back/undo; offline; permissions denied; restart. |
| Data | Migration from prior phase, backup/restore checksums, corrupted import rejection, stock transactions. |
| Visual | 320/360/412dp, tablet, landscape editors, keyboard, text scaling, TalkBack, contrast, golden tests. |
| Engineering | Independent numeric and geometry fixtures; catalog license/provenance; signed technical review. |
| Release | Real device APK test, billing sandbox, ads test IDs, AAB validation, privacy and Play policy review. |

### Open decisions
Confirm brand/package ID, minSdk and architectures, pricing, supported countries/languages, catalog licenses, external engineering reviewer, initial model count, export engine and optional cloud. Do not assume decisions from other apps automatically apply here.

---

## TRACEABILITY / 10 — Feature coverage & release ownership
Every approved capability has a home; additions are not extra top-level menus.

| Capability | Phase |
|---|---|
| Parts search / bearing / bolt & thread / seal / belt / fitting / cross-reference / part OCR | 02 |
| Engineering calculators / verified formulas / material library / fit & tolerance / custom formulas | 03 |
| Fabrication templates / parametric preview / BOM / DXF & PDF | 04 |
| 1D/2D optimizer / stock constraints / reusable offcuts | 05 |
| Projects / quotes / actual costs / inventory / supplier / PDF reporting | 06 |
| Machine Doctor / service log / fault references / nameplate OCR / QR / reports | 07 |
| 3D library / CAD export / drawing annotation / calibrated photo measure / irregular nesting | 08 |
| Mechanical assembly editor / gears, pulleys, linkages / motion simulation | 09 |
| Monetization / privacy / localization / Play production | 10 |

### Navigation exposure by workflow
Identify → parts tools. Fabricate → fabrication, optimizer and related calculations. Diagnose → Machine Doctor and service. Projects connects all outputs; Library contains materials, parts models and references. Advanced tools remain grouped, searchable and favoritable. **No requirement to display all capabilities on Home.**

### Product acceptance definition
All phase gates met; no unresolved high-priority defects, no unsupported engineering claims, source/license records complete, actual design and technical sign-off captured. Any deferred capability remains hidden with its reason documented; **do not count hidden functionality as complete.**

### Post-launch learning
Measure which workflows earn repeat use, not total feature count. Pilot with at least 5 mechanics and 5 fabricators; record time saved, errors, abandoned screens and requests. Validate localized Play keywords and acquisition before investing in more modules. Maintain a feedback backlog; ship focused improvements, not more unrelated tools.

---

## REFERENCES / 11 — Research & implementation sources
Public references checked December 2026; verify versions and licenses before use.

**Design and technical references**
- [D1] IBM Carbon Design System — Typography: https://www.carbondesignsystem.com/building-blocks/foundations/typography/overview
- [D2] IBM Carbon — Icon guidelines: https://www.carbondesignsystem.com/building-blocks/foundations/icons/guidelines
- [D3] Phosphor Icons — https://phosphoricons.com/ ; Flutter implementation and license: https://github.com/phosphor-icons/flutter
- [D4] Flutter accessibility — https://docs.flutter.dev/ui/accessibility/ui-design-and-styling
- [D5] Onshape mobile touch navigation — https://cad.onshape.com/help/Content/Mobile/mobile_touch_interface_videos.htm
- [D6] Flutter architecture and offline-first — https://docs.flutter.dev/app-architecture ; https://docs.flutter.dev/app-architecture/design-patterns/offline-first
- [D7] Google Play target SDK — https://developer.android.com/google/play/requirements/target-sdk

**Competitor listing references**
- Engineering Tools: Mechanical — https://play.google.com/store/apps/details?id=com.asistan.AsistanPro
- Fabora — https://play.google.com/store/apps/details?id=com.fabora.steeltools
- SKF Bearing Assist — https://play.google.com/store/apps/details?id=com.skf.bearingassist
- Pipefitter Tools — https://play.google.com/store/apps/details?id=com.odesk.calculator
- CutList Optimizer — https://play.google.com/store/apps/details?id=com.cutlistoptimizer
- Cutter — https://play.google.com/store/apps/details?id=com.embarcadero.OptimizaCorte
- Flat Pattern Bend Calculator — https://play.google.com/store/apps/details?id=ru.sotnikov.flatpattern
- Thread Pitch Gauge — https://play.google.com/store/apps/details?id=kr.sira.thread
- MaintainX — https://play.google.com/store/apps/details?id=com.commas.client
- UpKeep — https://play.google.com/store/apps/details?id=com.onupkeep
- MotionGen — https://play.google.com/store/apps/details?id=com.stonybrookuniversity.motiongen
- Mobius iVibe — https://play.google.com/store/apps/details?id=in.aes.app.mobiusivibe

> Research references are inspiration and market evidence, not engineering formula sources. Actual catalog rights, standards, geometry formulas and domain review must be obtained and documented by each phase. Current Play policies, package compatibility and listing claims may change.
