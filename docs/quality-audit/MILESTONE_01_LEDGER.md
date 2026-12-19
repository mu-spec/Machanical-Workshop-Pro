# Milestone 01 — cumulative UI foundation ledger

This ledger records source changes and open work, not milestone acceptance. No Flutter analysis, tests, builds, emulator, CI or physical-device verification was performed in Arena.

## M01-A — source checkpoint delivered

Commit `796dc7ca57ad4681a1bbf2326a65cd4284a2303f`: shared light-surface tokens, Identify and calculator controls, shell and project headers, Cutting Optimizer setup reflow, and focused unexecuted widget test source. Owner-side compilation, tests and device verification remain required.

## M01-B — targeted source checkpoint, incomplete inspection

Commit `2caac5b2fbe1f15e15d78dfe1840928c9529a8b5`: targeted light-surface and warning text fixes, disabled shared actions, 3D measurement chips, selected cutting labels and annotation overlay, with unexecuted contrast test source. It was not an exhaustive review of all surfaces and interactive states. Owner must run tests and verify rendered foreground/background contrast, especially safety panels, disabled states and composited artwork. The approved Home artwork remains unchanged: actual white-overlay contrast over its image and gradient requires measurement on rendered pixels, not inference from color tokens. M01-B must not be treated as runtime-verified or fully inspected.

## M01-C — bounded source checkpoint

This checkpoint addresses Mechanical Studio's cramped Properties/Motion/Export controls, workspace title, motion controls and scrollable control area; and 3D Library's fixed-height catalogue cards, truncated names and compressed viewer tool row. It adds unexecuted widget test source for long names and Studio controls at widths 320, 360, 390 and 412 dp, at 1x and 2x text scale. No claim is made for the untouched portions of either module. The viewer model-loading failure remains assigned to Milestone 08.

### Remaining M01-C source work

These paths are remaining review/implementation candidates, not assertions that each has a confirmed defect. No complete module review was performed in this checkpoint. Paths are relative to `app/lib/features/`:

- Calculators and formulas: `tools/presentation/calculators/calculator_library_screen.dart`, `calculator_detail_screen.dart`, `calculation_history_screen.dart`, `calculator_diagrams.dart`; `tools/presentation/formula/formula_library_screen.dart`; `tools/presentation/widgets/calc_widgets.dart`.
- Fabrication: `fabrication/presentation/fabrication_editor_screen.dart`, `family_grid_screen.dart`, `family_drawing_screen.dart`, `pattern_details_screen.dart`, `pattern_preview_screen.dart`, `pattern_canvas_2d.dart`, `preview3d_screen.dart`, `viewport_3d.dart`, `bom_screen.dart`, `export_screen.dart`. The duplicated seam allowance concern remains for Milestone 06; no seam or geometry logic was changed here.
- Identify: `identify/presentation/bearing_finder_screen.dart`, `fastener_screen.dart`, `seal_screen.dart`, `belt_screen.dart`, `fitting_screen.dart`, `matches_screen.dart`, `compare_screen.dart`, `part_detail_screen.dart`, `identify_screen.dart`, `identify_widgets.dart`, `thread_reference_screen.dart`.
- Materials: `tools/presentation/materials/materials_library_screen.dart`, `material_detail_screen.dart`, `material_compare_screen.dart`.
- Studio and 3D remainder: `studio/presentation/properties_sheet.dart`, `motion_readout_screen.dart`, `catalogue_picker.dart`, `studio_hub_screen.dart`, `assembly_export_screen.dart`, and further `studio_screen.dart` scenarios; `library3d/presentation/model_details_screen.dart` and further `model_library_screen.dart` / `viewer_screen.dart` scenarios.
- Machine Doctor: `machine_doctor/presentation/machine_form_screen.dart`, `fault_tree_screen.dart`, `cause_assessment_screen.dart`, `inspection_screen.dart`, `reminders_screen.dart`, `service_history_screen.dart`, `service_log_screen.dart`, `machine_detail_screen.dart`, `machine_list_screen.dart`, `machine_doctor_hub_screen.dart`, `error_codes_screen.dart`, `machine_scan_screen.dart`, `nameplate_screen.dart`.
- Projects and workshop: `projects/presentation/project_detail_screen.dart`, `project_edit_screen.dart`, `project_form_screen.dart`, `projects_screen.dart`; `customers/presentation/customer_detail_screen.dart`, `customer_edit_screen.dart`, `customers_screen.dart`; `workshop/presentation/inventory_screen.dart`, `stock_edit_screen.dart`, `stock_item_screen.dart`, `stock_move_screen.dart`, `quotation_preview_screen.dart`, `quotations_screen.dart`, `quote_builder_screen.dart`, `quote_line_editor_screen.dart`, `invoice_editor_screen.dart`, `workshop_profile_screen.dart`, `reports_screen.dart`.
- Cutting: `cutting/presentation/cut_plan_screen.dart`, `one_dimensional_screen.dart`, `compare_plans_screen.dart`, `cut_stock_screen.dart`, `polygon_nesting/polygon_nesting_screen.dart`, `widgets/minfeasible_view.dart`, `widgets/solver_layout_painter.dart`. The painter retains fixed small diagram labels; accessible scaling/alternative annotations require a bounded correction without changing solver geometry. Preserve the M01-A setup changes in `cut_setup_screen.dart`.
- Other surfaces: `library/presentation/library_screen.dart`, `search/presentation/global_search_screen.dart`, `settings/presentation/settings_screen.dart`, `units_screen.dart`, `data_storage_screen.dart`, and `annotation/presentation/annotation_screen.dart`.

## M01-D and verification

Dialogs, dropdowns, bottom sheets, keyboard and bottom-action positioning remain for the separately authorized M01-D batch. Owner-side work must include analysis and regression execution, plus physical checks at the requested widths and text scales with long values, screen-reader operation, keyboard, system insets and actual composited contrast. Do not infer device compatibility or acceptance from source changes alone.

## M01-C2 — bounded calculators, formula and fabrication source changes

Shared calculator result rows stack at narrow widths or increased text scale; detail titles, result actions and preset saving have more space. Formula expressions are no longer line-limited in library entries; the editor expands the expression and stacks output and variable controls. The shared eight-family fabrication editor puts the complete family title in its body and separates stock inputs, and its generated canvas no longer reserves a fixed total height for a growing footer. BOM and pattern-detail values stack when constrained; the full-screen preview footer can scroll. Focused widget test source covers the requested widths and scales, a long result/expression/label and large stock values; it has not been executed.

This is a partial source checkpoint, not a claim that all M01-C2 scenarios meet acceptance. Remaining source risks include fabrication dimension and seam InputDecoration labels/helper text at 2x, long selected material names and dropdown menu contents, family/preview/drawing/export and calculator library/history layouts, app-bar and dialog action pressure, expression editing with the keyboard, unbroken long numbers, diagram and canvas annotations, and screen-reader/keyboard behavior. The new tests require owner execution and may expose additional defects. All eight fabrication families and their save/export/cutting flows still require device verification; no geometry, engine, storage or seam behavior was changed. The duplicate seam allowance concern stays assigned to M06, the 3D model-loading failure to M08, and prior contrast findings remain open. The calculator mathematical findings remain M05 work. The prior list of outstanding paths is retained as a review inventory, not a claim that this checkpoint completed them.

## M01-C3 — bounded Identify and Materials source checkpoint

The shared measurement widget stacks at phone widths, and bearing mode/tolerance and seal-type controls have more room. Candidate cards give names, descriptions, evidence and all supplied reasons the full card width, with a separate 48 dp comparison target; results actions stack. Identify comparison now scrolls vertically through individually labelled records with the same union of available dimensions, unknowns, variants, sources and verification. Part-detail dimensions and project saved-part notes have more room. Material catalogue descriptions no longer ellipsize; detail property labels/values and linking action stack; material comparison uses vertically scrollable grade-labelled groups, basis-aware values, per-property references and recorded source/caveat/temperature text. The existing thread reference is already a vertically scrolling list rather than a fixed table; no data or matcher was changed. Added unexecuted responsive widget test source for measurement and candidate widgets, seeded bearing comparison, material catalogue and comparison at 320/360/390/412 dp and 1x/2x.

This is a partial source checkpoint: all finder forms, matching and project flows, saved parts, catalogue search, thread reference, material linking, long unbroken values and URLs, keyboard/insets, screen readers and small landscape heights still need owner execution and device review. Parts catalogue search and project saved-parts sections use existing shared layouts, not separate catalogue/saved screens; no claim of comprehensive correction or full acceptance is made. Keep these known findings open for later milestones: bearing artwork reused for other components; incorrect bearing dimension diagrams; missing bolt, seal, belt and fitting illustrations; inconsistent thread-profile filtering; belt-length plausibility validation; limited parts/materials catalogue coverage; common-name material search limitations; non-responsive Identify Bolt card; and project attachment/removal usability. Prior M01-A/B/C1/C2 findings, M05 calculation issues, M06 seam concern and M08 3D loading failure remain open.

## M01-C4 — bounded Cutting, Projects and Workshop source checkpoint

### Cutting

- Changed `cutting/presentation/cut_plan_screen.dart`, `one_dimensional_screen.dart`, `compare_plans_screen.dart`, `cut_stock_screen.dart`, `polygon_nesting/polygon_nesting_screen.dart`, `widgets/minfeasible_view.dart` and `widgets/solver_layout_painter.dart`: stack result metrics, candidate selectors/cards, piece status, export/accept actions, stock details and polygon stock inputs. The existing M01-A `cut_setup_screen.dart` stacked fields and CSV preview were inspected and retained. Canvas controls wrap; an expandable text-scaled supplement presents stored SI stock dimensions, placements, offcuts and cut steps for 1D, 2D and polygon results. Labels are painted inside pieces only when they fit; crowded painted stock captions are replaced by the text supplement. No solver coordinates, engineering geometry, accounting, feasibility checks or session transfer were changed.
- Source-level work still open: the comparison screen labels `usedStockM` as m² even for 1D; resolve the units/technical correctness with cutting work, not by changing calculations here (M04). Canvas labels that fit still use small fixed painter fonts; zoom and the text alternative are available, but visual annotation scaling and dense layouts remain a source-level limitation. Review polygon piece list/progress, cut setup unit segment, CSV dialogs, and other stock dialogs at large scale. The owner's failure to produce 1D and 2D results remains a functional M04 issue; no result-transfer/solver repair is claimed.
- Owner runtime verification: actual 1D/2D/polygon results, text-to-diagram association, zoom/pan, long stock/piece values, offcuts, cut sequence, empty/refusal/stale states and save/export/accept at each requested width and scale.

### Projects

- Changed `projects/presentation/project_detail_screen.dart` and `project_edit_screen.dart`: put the long project name in the scrollable record, stack record/work label values and customer/date selectors, and let the record/date heading wrap. Existing linked records and actions remain in place.
- Source-level work still open: project list/create form, saved-part and saved-plan rows, other linked-record rows and action menus have not been comprehensively reworked; long labels beside status or action controls can still compress. Missing project integrations and attachment/removal usability remain later-milestone work, not corrected here.
- Owner runtime verification: create/edit/reopen project, long names and notes, linked parts and plan actions, keyboard, accessibility scaling and system insets.

### Customers and workshop

- Changed `customers/presentation/customer_detail_screen.dart`, `customers_screen.dart`; `workshop/presentation/inventory_screen.dart`, `stock_edit_screen.dart`, `stock_item_screen.dart`, `quote_builder_screen.dart`, `quote_line_editor_screen.dart`, `quotation_preview_screen.dart`, `quotations_screen.dart`, `invoice_editor_screen.dart`, and `reports_screen.dart`: stack contact and stock details, inventory and quotation cards, stock threshold/unit, quote numeric fields and line values, invoice dates and quotation/report totals. Document status wraps; long project/customer selection values are no longer ellipsized.
- Source-level work still open: customer and workshop profile forms, stock movements, filter chip heights, report headings, document action bars/dialogs, quotation/invoice lists and previews beyond the touched rows require further responsive inspection. Very long unbroken numbers/URLs may still wrap poorly, and some AppBars have competing long titles and actions. No stock ownership, reservation, movement/reversal, financial calculation, persistence or numbering change was made. Known functional, mathematical, database and integration findings remain assigned to their existing later milestones.
- Owner runtime verification: customer editing, stock movements/reservations, quote line edits and totals, invoices, report/export actions, long numbers and names, touch targets, keyboard/insets and 200% scaling.

Added `app/test/features/responsive/cutting_projects_workshop_responsive_test.dart` for representative result layouts/text details, comparison selectors, project details, stock and quotation-line fields, and a large invoice amount at 320/360/390/412 dp and 1x/2x. These are unexecuted test sources, not evidence of compilation or device compatibility. The earlier M01 ledger and all prior unresolved findings remain in force; M01-C4 and M01 as a whole are not accepted on source inspection.

### M01-C5 — Machine Doctor and remaining screens (source checkpoint)

Starting revision: `34dda3c2296117d6e6f862dd2ceabe39642b0335`. This is a partial source checkpoint, not M01 acceptance. The following presentation changes preserve existing callbacks, data, diagnostic, scheduling, file, search and geometry logic:

- Machine Doctor: large-text hub card reflow; full-width machine details and visible required/optional form labels; constrained due-service text; expanded dropdowns; stacked nameplate choices and expense fields; wrapping reminder actions and status/title; untruncated service notes and cause titles.
- Search, Library and Settings: growable headers and large-text card reflow; stacked backup metadata and untruncated header. Annotation: a separate horizontally scrollable action row and scrollable calibration form content.
- Added representative widget regression source for 320/360/390/412 dp and 1x/2x text covering hub, isolation warning, machine form, search, settings, Library and annotation. It has not been executed.

Exact files:
- `app/lib/features/machine_doctor/presentation/{cause_assessment_screen,inspection_screen,machine_detail_screen,machine_doctor_hub_screen,machine_form_screen,machine_list_screen,nameplate_screen,reminders_screen,service_history_screen,service_log_screen}.dart`
- `app/lib/features/search/presentation/global_search_screen.dart`
- `app/lib/features/library/presentation/library_screen.dart`
- `app/lib/features/settings/presentation/{data_storage_screen,settings_screen,units_screen}.dart`
- `app/lib/features/settings/presentation/widgets/settings_row.dart`
- `app/lib/features/annotation/presentation/annotation_screen.dart`
- `app/test/features/responsive/machine_doctor_remaining_responsive_test.dart`
- `docs/quality-audit/MILESTONE_01_LEDGER.md`

**Remaining source-level risks / defects:** Library still says “Material data arrives in Phase 03” even though the later Materials feature exists; reconcile obsolete development-phase messages and catalog state in M02, without inventing data here. Selected dropdown values and editable text fields may still visually clip very long unbroken strings; additional responsive examination across the diagnostic flows, Library references, backup previews and drawing controls remains required. Annotation's known blank navigation failure is deferred, not fixed. Prior M01-C3 defects and all earlier ledger limitations remain open.

**Owner runtime verification:** Execute analyzer and focused/full tests on the approved SDK; inspect actual 320/360/390/412 dp at 1x/2x, keyboard and long values, warnings, touch targets, scroll reachability, screen readers and approved artwork parity. Validate QR/camera permissions, recognition, backup/restore, migration and hardware on owner devices. No Flutter analyzer, tests, builds, codegen, Gradle, emulator or CI ran in this checkpoint; compilation and usability are not established by source edits or `git diff --check`.

Functional/technical deferrals remain: M04 cutting result failure; M05 belt calculations; M06 fabrication seam allowance concern; M08 3D loading; M09 OCR/QR functionality; lockfile synchronization, existing warnings, migration/backup and Phase 09 exhaustive accessibility/integration/regression verification per prior ledger. This checkpoint does not authorize or start M01-D/E or declare M01 complete.

### M01-D — Shared interactions and action layouts (source checkpoint)

Starting revision `e4243799b706a6be20b50b265d9f6e76fcaa447d`. No Flutter analyzer, tests, builds, code generation, Gradle, emulators or CI were run. This checkpoint is not M01 acceptance.

**Source corrections implemented:** Added a reusable bounded, safe-area and keyboard-inset-aware scrolling sheet, used by Fabrication allowances. Made the Part Identifier save-to-project sheet and Project sort/action sheets scrollable, and the Annotation calibration-choice sheet scrollable. Enabled scrollable confirmation/form dialogs for new/delete project, backup destructive confirmation, cutting stock, Machine Doctor stock link, Studio constraint/edit/name/delete, fabrication save and annotation text; bounded the calculator project picker viewport. Made targeted material, component, machine, stock, belt, fastener and strategy dropdown menu entries variable height and expanded where applicable; preserved a separate full-text display for selected Fabrication material and linked stock. Stacked Studio property actions and pose inputs, wrapped nudge controls with minimum touch height, and allowed the 3D component chip to wrap. No selection, computation, confirmation, file or navigation logic was deliberately changed.

**Inspected and no new correction made:** Cutting plan export/save/accept actions were already vertically stacked and scroll with page content; the 3D tool row already scrolls horizontally; the workshop quotation save control is a full-width action; the existing shell hides bottom navigation when the keyboard opens. These observations do not establish runtime accessibility.

**Confirmed unresolved source scope:** This checkpoint does not establish that every feature-specific bottom action, keyboard form, dialog and selector in the requested bounded M01-D scope has been corrected. In particular, full interaction paths in engineering calculators, Workshop, project editors and the 3D viewer have not all been checked against 200% text and narrow-width layout constraints; prior C5 notes on long selected values and unbroken text remain open until the actual affected controls are resolved. Do not treat this scope gap as merely missing runtime verification or mark M01-D complete.

**Runtime verification required:** Owner to run analyzer and the focused test source plus existing regression suite, verify keyboard display and dismissal, long-value rendering, semantics, physical touch targets and action reachability at 320/360/390/412 dp and 1x/2x, and confirm unchanged dialog/sheet operations. The new tests are unexecuted source, not evidence of passing behavior.

**Deferred to assigned later milestones:** M02 obsolete Library phase messages and catalogue reconciliation; M04 cutting results; M05 belt calculations; M06 fabrication seam allowance; M08 3D loading; M09 OCR/QR functionality. Annotation blank-navigation defect remains deferred as recorded in C5. Existing lockfile, migration/backup, warnings and Phase 09 integration/accessibility limitations remain as previously recorded.

Exact source and test files changed:
- `app/lib/core/widgets/responsive_sheet.dart`
- `app/lib/features/annotation/presentation/annotation_screen.dart`
- `app/lib/features/cutting/presentation/compare_plans_screen.dart`
- `app/lib/features/cutting/presentation/cut_stock_screen.dart`
- `app/lib/features/fabrication/presentation/fabrication_editor_screen.dart`
- `app/lib/features/home/presentation/new_project_dialog.dart`
- `app/lib/features/identify/presentation/belt_screen.dart`
- `app/lib/features/identify/presentation/fastener_screen.dart`
- `app/lib/features/identify/presentation/matches_screen.dart`
- `app/lib/features/library3d/presentation/viewer_screen.dart`
- `app/lib/features/machine_doctor/presentation/inspection_screen.dart`
- `app/lib/features/machine_doctor/presentation/machine_form_screen.dart`
- `app/lib/features/machine_doctor/presentation/reminders_screen.dart`
- `app/lib/features/machine_doctor/presentation/service_log_screen.dart`
- `app/lib/features/projects/presentation/projects_screen.dart`
- `app/lib/features/settings/presentation/data_storage_screen.dart`
- `app/lib/features/studio/presentation/properties_sheet.dart`
- `app/lib/features/studio/presentation/studio_hub_screen.dart`
- `app/lib/features/studio/presentation/studio_screen.dart`
- `app/lib/features/tools/presentation/calculators/calculator_detail_screen.dart`
- `app/test/features/responsive/shared_interactions_responsive_test.dart`
- `docs/quality-audit/MILESTONE_01_LEDGER.md`
