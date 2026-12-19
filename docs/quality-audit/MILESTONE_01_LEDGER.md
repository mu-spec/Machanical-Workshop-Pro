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
