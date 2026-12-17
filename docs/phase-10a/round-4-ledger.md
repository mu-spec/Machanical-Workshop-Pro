# Phase 10A — Round 4 partial repair ledger

Owner baseline at `3c26ba83439213ca7240467f631a76c7b7066d3b`: 311 error diagnostics. The exact current remaining count is unknown: no analyzer, tests, builds or code generation were run. Edits may expose further errors. This is not a compilation or data-integrity sign-off.

This checkpoint addresses the five reported parser defects, targeted Drift string ordering, selected FilePicker and pdfx interfaces, cutting domain and test companion types, geometry imports, selected numeric and GLB/render interfaces, and selected UI and provider contracts. These changes are source-level and have not been verified. The owner lockfile remains unavailable; no dependency, Android configuration, schema version or generated Drift file was changed.

**Important owner verification:** Drift regeneration had constrained-default warnings. Verify emitted defaults and constraints on fresh installs and schema 1–10 migration paths, including user data and backup 1–9 restore; these warnings and runtime checks are not resolved by this compilation checkpoint.

## Original diagnostic location index

All 311 original report entries are listed below with their original line and column; duplicates represent distinct analyzer diagnostics. **E** means that file was edited, not that every issue in it is fixed; **U** means it was not edited. This is a conservative work ledger, not a newly measured error list.

- **E · lib/data/repositories/customer_repository.dart** — 1: 106:36 `undefined_method`
- **E · lib/features/annotation/presentation/annotation_screen.dart** — 9: 76:13 `undefined_class`, 76:57 `undefined_getter`, 88:16 `undefined_getter`, 105:26 `undefined_getter`, 155:30 `undefined_getter`, 176:22 `undefined_getter`, 261:40 `unchecked_use_of_nullable_value`, 331:58 `undefined_getter`, 922:62 `undefined_getter`
- **E · lib/features/attachments/attachment_service.dart** — 3: 304:13 `undefined_class`, 304:57 `undefined_getter`, 311:37 `undefined_getter`
- **E · lib/features/cutting/application/cut_setup_controller.dart** — 8: 460:27 `unchecked_use_of_nullable_value`, 462:23 `argument_type_not_assignable`, 482:27 `unchecked_use_of_nullable_value`, 484:23 `argument_type_not_assignable`, 515:27 `unchecked_use_of_nullable_value`, 531:27 `unchecked_use_of_nullable_value`, 575:21 `argument_type_not_assignable`, 587:21 `argument_type_not_assignable`
- **E · lib/features/cutting/application/pattern_bridge.dart** — 6: 130:21 `invalid_assignment`, 151:18 `non_type_as_type_argument`, 154:16 `undefined_class`, 164:20 `non_type_as_type_argument`, 165:29 `argument_type_not_assignable`, 167:18 `undefined_class`
- **E · lib/features/cutting/application/stock_service.dart** — 1: 69:64 `argument_type_not_assignable`
- **E · lib/features/cutting/domain/cut_pdf_writer.dart** — 3: 46:12 `final_initialized_in_declaration_and_constructor`, 93:22 `argument_type_not_assignable`, 432:10 `return_of_invalid_type`
- **E · lib/features/cutting/domain/cut_types.dart** — 2: 198:10 `missing_method_parameters`, 541:42 `expected_token`
- **U · lib/features/cutting/domain/plan_validator.dart** — 1: 407:16 `argument_type_not_assignable`
- **E · lib/features/cutting/domain/polygon_ops.dart** — 7: 52:17 `undefined_function`, 96:20 `invalid_assignment`, 97:20 `invalid_assignment`, 98:20 `invalid_assignment`, 99:20 `invalid_assignment`, 219:19 `undefined_function`, 223:17 `undefined_function`
- **E · lib/features/cutting/domain/solver2d.dart** — 3: 38:28 `undefined_getter`, 38:47 `undefined_getter`, 378:31 `undefined_function`
- **E · lib/features/cutting/domain/solver_polygon.dart** — 3: 153:38 `invalid_assignment`, 181:42 `undefined_method`, 268:27 `argument_type_not_assignable`
- **E · lib/features/cutting/presentation/compare_plans_screen.dart** — 1: 45:44 `undefined_method`
- **E · lib/features/cutting/presentation/cut_plan_screen.dart** — 3: 483:11 `invalid_assignment`, 484:29 `invalid_assignment`, 512:29 `invalid_assignment`
- **E · lib/features/cutting/presentation/cut_setup_screen.dart** — 5: 126:29 `undefined_named_parameter`, 139:29 `undefined_named_parameter`, 152:29 `undefined_named_parameter`, 252:36 `undefined_getter`, 574:13 `undefined_named_parameter`
- **U · lib/features/cutting/presentation/cut_stock_screen.dart** — 1: 283:18 `argument_type_not_assignable`
- **E · lib/features/cutting/presentation/one_dimensional_screen.dart** — 3: 406:11 `invalid_assignment`, 407:29 `invalid_assignment`, 432:29 `invalid_assignment`
- **U · lib/features/cutting/presentation/polygon_nesting/polygon_nesting_screen.dart** — 7: 456:11 `assignment_to_final`, 472:17 `argument_type_not_assignable`, 514:16 `non_type_as_type_argument`, 514:39 `undefined_method`, 531:28 `undefined_identifier`, 620:47 `undefined_getter`, 827:54 `unchecked_use_of_nullable_value`
- **E · lib/features/cutting/presentation/widgets/solver_layout_painter.dart** — 3: 252:16 `undefined_class`, 464:16 `undefined_class`, 477:16 `undefined_class`
- **E · lib/features/fabrication/application/export_service.dart** — 2: 42:14 `argument_type_not_assignable`, 72:14 `argument_type_not_assignable`
- **E · lib/features/fabrication/application/fabrication_editor_controller.dart** — 4: 14:8 `uri_does_not_exist`, 378:29 `invalid_assignment`, 432:17 `undefined_method`, 494:29 `invalid_assignment`
- **E · lib/features/fabrication/domain/families/eccentric_engine.dart** — 1: 192:14 `undefined_function`
- **E · lib/features/fabrication/domain/families/flange_engine.dart** — 16: 109:11 `undefined_class`, 109:28 `undefined_method`, 110:8 `non_type_as_type_argument`, 111:9 `undefined_identifier`, 118:13 `undefined_identifier`, 120:16 `non_type_as_type_argument`, 120:35 `non_type_as_type_argument`, 121:7 `undefined_method`, 122:10 `non_type_as_type_argument`, 123:11 `undefined_identifier`, 130:15 `undefined_identifier`, 133:9 `undefined_method`, 134:12 `non_type_as_type_argument`, 135:13 `undefined_identifier`, 143:17 `undefined_identifier`, 150:15 `non_type_as_type_argument`
- **E · lib/features/fabrication/domain/families/square_round_engine.dart** — 6: 70:14 `undefined_function`, 70:39 `undefined_function`, 117:31 `undefined_function`, 133:34 `invocation_of_non_function_expression`, 174:39 `undefined_function`, 174:62 `undefined_function`
- **E · lib/features/fabrication/domain/families/tbranch_engine.dart** — 10: 91:19 `undefined_function`, 94:27 `undefined_function`, 109:20 `undefined_function`, 125:14 `undefined_function`, 152:11 `undefined_class`, 152:28 `undefined_identifier`, 152:56 `undefined_identifier`, 157:15 `non_type_as_type_argument`, 201:9 `undefined_named_parameter`, 222:36 `undefined_function`
- **E · lib/features/fabrication/domain/geometry/geom_types.dart** — 1: 260:8 `missing_method_parameters`
- **U · lib/features/fabrication/domain/pattern/pattern_dto.dart** — 2: 782:58 `invalid_constant`, 948:10 `non_bool_negation_expression`
- **U · lib/features/fabrication/presentation/export_screen.dart** — 1: 248:9 `undefined_named_parameter`
- **U · lib/features/fabrication/presentation/fabrication_editor_screen.dart** — 1: 59:38 `undefined_getter`
- **E · lib/features/fabrication/presentation/pattern_details_screen.dart** — 3: 68:41 `argument_type_not_assignable`, 71:46 `undefined_getter`, 122:28 `undefined_class`
- **E · lib/features/fabrication/presentation/pattern_states.dart** — 2: 47:44 `unchecked_use_of_nullable_value`, 102:44 `unchecked_use_of_nullable_value`
- **E · lib/features/identify/domain/thread_matcher.dart** — 1: 63:21 `invalid_assignment`
- **E · lib/features/identify/presentation/identify_screen.dart** — 1: 98:54 `undefined_class`
- **U · lib/features/library/presentation/library_screen.dart** — 2: 766:11 `undefined_class`, 766:36 `undefined_identifier`
- **E · lib/features/library3d/application/model_repository.dart** — 1: 115:31 `argument_type_not_assignable`
- **E · lib/features/library3d/application/viewer_session.dart** — 2: 206:20 `invalid_assignment`, 242:22 `invalid_assignment`
- **E · lib/features/library3d/domain/animation_player.dart** — 2: 132:11 `undefined_class`, 175:30 `undefined_class`
- **E · lib/features/library3d/domain/glb_loader.dart** — 4: 324:35 `invalid_assignment`, 345:25 `const_initialized_with_non_constant_value`, 455:37 `duplicate_definition`, 701:15 `argument_type_not_assignable`
- **E · lib/features/library3d/domain/model_manifest.dart** — 1: 152:37 `invalid_assignment`
- **E · lib/features/library3d/domain/render_pipeline.dart** — 1: 273:19 `undefined_class`
- **E · lib/features/library3d/domain/scene_graph.dart** — 2: 180:25 `undefined_getter`, 191:50 `undefined_getter`
- **E · lib/features/library3d/export/glb_exporter.dart** — 3: 51:67 `undefined_operator`, 51:68 `missing_identifier`, 262:36 `argument_type_not_assignable`
- **E · lib/features/library3d/export/model_export_service.dart** — 14: 25:25 `undefined_class`, 27:25 `undefined_class`, 32:14 `undefined_class`, 33:14 `undefined_class`, 139:5 `undefined_class`, 150:13 `undefined_class`, 154:20 `undefined_class`, 157:19 `ambiguous_import`, 158:33 `invocation_of_non_function`, 158:33 `ambiguous_import`, 178:17 `invocation_of_non_function`, 178:17 `ambiguous_import`, 178:41 `invocation_of_non_function`, 178:41 `ambiguous_import`
- **E · lib/features/library3d/export/stl_exporter.dart** — 1: 188:36 `argument_type_not_assignable`
- **E · lib/features/library3d/presentation/model_details_screen.dart** — 10: 89:29 `undefined_getter`, 89:46 `undefined_getter`, 89:67 `undefined_getter`, 116:56 `const_eval_method_invocation`, 116:56 `argument_type_not_assignable`, 124:33 `undefined_getter`, 126:44 `undefined_getter`, 346:34 `argument_type_not_assignable`, 361:17 `undefined_class`, 370:17 `undefined_class`
- **E · lib/features/library3d/presentation/model_library_screen.dart** — 12: 54:13 `undefined_class`, 54:57 `undefined_getter`, 66:16 `undefined_getter`, 68:33 `undefined_getter`, 293:22 `argument_type_not_assignable`, 294:32 `return_of_invalid_type_from_closure`, 296:53 `return_of_invalid_type_from_closure`, 301:28 `return_of_invalid_type_from_closure`, 303:26 `return_of_invalid_type_from_closure`, 332:9 `undefined_named_parameter`, 347:9 `undefined_named_parameter`, 426:46 `undefined_getter`
- **U · lib/features/library3d/presentation/viewer_screen.dart** — 3: 48:9 `undefined_class`, 83:15 `undefined_class`, 412:7 `undefined_named_parameter`
- **E · lib/features/machine_doctor/data/machine_doctor_repository.dart** — 1: 487:7 `var_and_type`
- **U · lib/features/machine_doctor/infrastructure/flutter_maintenance_notifier.dart** — 6: 57:19 `missing_required_argument`, 58:7 `extra_positional_arguments_could_be_named`, 88:21 `missing_required_argument`, 88:28 `extra_positional_arguments_could_be_named`, 113:19 `missing_required_argument`, 113:26 `extra_positional_arguments_could_be_named`
- **U · lib/features/machine_doctor/infrastructure/maintenance_schedule_service.dart** — 1: 49:24 `undefined_class`
- **U · lib/features/machine_doctor/presentation/cause_assessment_screen.dart** — 4: 229:47 `argument_type_not_assignable`, 403:15 `undefined_named_parameter`, 472:15 `undefined_named_parameter`, 651:9 `undefined_named_parameter`
- **U · lib/features/machine_doctor/presentation/inspection_screen.dart** — 1: 543:9 `undefined_named_parameter`
- **U · lib/features/machine_doctor/presentation/machine_detail_screen.dart** — 5: 125:21 `missing_required_argument`, 137:21 `missing_required_argument`, 149:21 `missing_required_argument`, 161:21 `missing_required_argument`, 173:21 `missing_required_argument`
- **U · lib/features/machine_doctor/presentation/machine_scan_screen.dart** — 1: 224:23 `undefined_named_parameter`
- **U · lib/features/machine_doctor/presentation/nameplate_screen.dart** — 1: 259:31 `argument_type_not_assignable`
- **U · lib/features/machine_doctor/presentation/reminders_screen.dart** — 1: 295:9 `undefined_named_parameter`
- **U · lib/features/projects/presentation/project_detail_screen.dart** — 5: 328:23 `non_type_as_type_argument`, 358:30 `non_type_as_type_argument`, 361:36 `non_type_as_type_argument`, 362:26 `non_type_as_type_argument`, 363:33 `non_type_as_type_argument`
- **U · lib/features/projects/presentation/project_edit_screen.dart** — 3: 59:45 `undefined_getter`, 115:5 `non_exhaustive_switch_statement`, 123:42 `undefined_getter`
- **U · lib/features/projects/presentation/project_form_screen.dart** — 1: 157:5 `non_exhaustive_switch_statement`
- **U · lib/features/workshop/domain/money.dart** — 2: 316:31 `undefined_method`, 325:31 `undefined_method`
- **U · lib/features/workshop/export/document_exporter.dart** — 1: 26:29 `invalid_assignment`
- **U · lib/features/workshop/export/quotation_document.dart** — 5: 118:7 `undefined_method`, 222:11 `undefined_method`, 224:11 `undefined_method`, 230:23 `undefined_method`, 258:23 `undefined_method`
- **U · lib/features/workshop/presentation/invoice_editor_screen.dart** — 1: 193:41 `undefined_getter`
- **U · lib/features/workshop/presentation/quotation_preview_screen.dart** — 11: 36:19 `argument_type_not_assignable`, 41:19 `argument_type_not_assignable`, 65:55 `undefined_getter`, 66:20 `argument_type_not_assignable`, 123:41 `undefined_getter`, 133:40 `undefined_getter`, 217:40 `undefined_method`, 305:15 `undefined_method`, 306:55 `unchecked_use_of_nullable_value`, 315:15 `undefined_method`, 447:17 `undefined_method`
- **U · lib/features/workshop/presentation/quotations_screen.dart** — 6: 38:19 `argument_type_not_assignable`, 40:16 `argument_type_not_assignable`, 107:67 `undefined_getter`, 116:19 `argument_type_not_assignable`, 234:57 `undefined_getter`, 236:59 `undefined_getter`
- **U · lib/features/workshop/presentation/quote_builder_screen.dart** — 12: 75:25 `ambiguous_import`, 76:30 `ambiguous_import`, 78:24 `ambiguous_import`, 106:41 `undefined_getter`, 134:40 `undefined_getter`, 259:45 `undefined_method`, 374:19 `argument_type_not_assignable`, 379:19 `argument_type_not_assignable`, 411:36 `undefined_method`, 428:36 `invalid_assignment`, 434:68 `undefined_getter`, 438:62 `undefined_getter`
- **U · lib/features/workshop/presentation/reports_screen.dart** — 1: 36:39 `undefined_getter`
- **U · lib/features/workshop/presentation/workshop_profile_screen.dart** — 1: 135:19 `argument_type_not_assignable`
- **U · test/app/startup_gate_test.dart** — 1: 35:7 `non_abstract_class_inherits_abstract_member`
- **E · test/core/units/measurement_value_test.dart** — 2: 31:78 `undefined_enum_constant`, 37:65 `undefined_enum_constant`
- **E · test/data/cutting_migration_test.dart** — 23: 124:16 `argument_type_not_assignable`, 125:26 `argument_type_not_assignable`, 126:21 `argument_type_not_assignable`, 127:25 `argument_type_not_assignable`, 135:19 `argument_type_not_assignable`, 136:15 `argument_type_not_assignable`, 138:22 `argument_type_not_assignable`, 139:17 `argument_type_not_assignable`, 140:23 `argument_type_not_assignable`, 148:21 `argument_type_not_assignable`, 149:17 `argument_type_not_assignable`, 150:18 `argument_type_not_assignable`, 151:18 `argument_type_not_assignable`, 152:19 `argument_type_not_assignable`, 199:21 `argument_type_not_assignable`, 200:17 `argument_type_not_assignable`, 201:18 `argument_type_not_assignable`, 202:18 `argument_type_not_assignable`, 203:19 `argument_type_not_assignable`, 227:21 `argument_type_not_assignable`, 239:25 `argument_type_not_assignable`, 240:21 `argument_type_not_assignable`, 241:22 `argument_type_not_assignable`
- **U · test/data/fabrication_migration_test.dart** — 1: 101:9 `undefined_method`
- **U · test/features/backup/backup_v3_format_test.dart** — 3: 362:24 `const_with_non_const`, 396:24 `const_with_non_const`, 397:24 `const_with_non_const`
- **U · test/features/customers/customers_test.dart** — 1: 137:13 `undefined_class`
- **U · test/features/cutting/cut_runner_polygon_test.dart** — 4: 18:11 `const_constructor_param_type_mismatch`, 18:17 `argument_type_not_assignable`, 51:53 `undefined_identifier`, 69:63 `undefined_identifier`
- **U · test/features/cutting/plan_exports_test.dart** — 2: 25:9 `const_constructor_param_type_mismatch`, 25:15 `argument_type_not_assignable`
- **U · test/features/cutting/solver1d_test.dart** — 2: 42:17 `argument_type_not_assignable`, 176:28 `undefined_getter`
- **U · test/features/cutting/solver_polygon_test.dart** — 4: 35:17 `const_constructor_param_type_mismatch`, 35:23 `argument_type_not_assignable`, 82:36 `const_constructor_param_type_mismatch`, 82:42 `argument_type_not_assignable`
- **U · test/features/cutting/stock_ledger_test.dart** — 1: 247:55 `undefined_getter`
- **U · test/features/fabrication/elbow_engine_test.dart** — 1: 176:9 `undefined_named_parameter`
- **U · test/features/fabrication/square_round_engine_test.dart** — 1: 19:13 `undefined_class`
- **U · test/features/home/home_layout_test.dart** — 1: 28:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/identify/matchers_test.dart** — 4: 245:17 `const_constructor_param_type_mismatch`, 259:17 `const_constructor_param_type_mismatch`, 307:17 `const_constructor_param_type_mismatch`, 321:17 `const_constructor_param_type_mismatch`
- **U · test/features/machine_doctor/service_records_test.dart** — 1: 101:15 `undefined_named_parameter`
- **U · test/features/onboarding/first_launch_gate_test.dart** — 1: 31:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/projects/project_actions_test.dart** — 1: 15:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/projects/projects_screen_test.dart** — 1: 29:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/search/global_search_screen_test.dart** — 2: 34:7 `non_abstract_class_inherits_abstract_member`, 66:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/settings/onboarding_flow_test.dart** — 1: 32:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/settings/settings_screen_test.dart** — 1: 23:7 `non_abstract_class_inherits_abstract_member`
- **U · tool/preview/batch5_previews.dart** — 2: 34:7 `non_abstract_class_inherits_abstract_member`, 62:7 `non_abstract_class_inherits_abstract_member`
- **U · tool/preview/preview_capture.dart** — 1: 28:7 `non_abstract_class_inherits_abstract_member`

## Explicitly open work

- All unedited entries above remain open; edited files can still contain original errors or new errors. Prioritize cutting stock and polygon screens, nullable controller interfaces and test fakes.
- Complete 3D loader, scene, manifest and export integration; verify geometry, resource limits and all eleven bundled assets.
- Complete fabrication family/controller/geometry interfaces and validate numerical outcomes independently.
- Complete workshop monetary, quotation and provider contracts; preserve issued snapshots and exact arithmetic.
- Complete Machine Doctor notification APIs, answer collections and widget contracts; preserve safety gates.
- Complete annotations, attachments, projects, identification, customer queries, all tests and all three preview diagnostics. Tests must not be skipped or weakened.
- The owner must rerun Drift regeneration and analysis, then independent tests, migration/backup and runtime verification. No Phase 10B work has begun.
