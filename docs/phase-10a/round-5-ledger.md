# Phase 10A — Round 5 partial repair ledger

Baseline: the owner reports 122 errors at `1335453d546fab598c85db7a662c1e7f43de7c48`. This checkpoint was not analyzed, generated, built or tested; **the exact remaining count is unknown**, and edited files can still have unresolved or new diagnostics. This is a source checkpoint, not a compilation or safety sign-off.

Repairs attempted include workshop Riverpod/document contracts and exact-money imports, selected project/result handling, Machine Doctor notification/widget contracts, cutting polygon interfaces, fabrication and 3D interfaces, and selected test fixtures. All need owner verification. The complete repository fakes and preview contract work remain open. Runtime migration/backup checks and constrained-default warnings remain deferred. No Phase 10B work.

## Original diagnostic locations

E = file edited; U = file not edited. E is not a claim that every diagnostic in that file is fixed. Locations below refer to the original owner report, not the current source.

- **E · lib/features/annotation/presentation/annotation_screen.dart** — 1: 154:30 `undefined_getter`
- **E · lib/features/cutting/presentation/cut_stock_screen.dart** — 1: 283:18 `argument_type_not_assignable`
- **E · lib/features/cutting/presentation/polygon_nesting/polygon_nesting_screen.dart** — 7: 456:11 `assignment_to_final`, 472:17 `argument_type_not_assignable`, 514:16 `non_type_as_type_argument`, 514:39 `undefined_method`, 531:28 `undefined_identifier`, 620:47 `undefined_getter`, 827:54 `unchecked_use_of_nullable_value`
- **E · lib/features/fabrication/application/fabrication_editor_controller.dart** — 2: 378:29 `invalid_assignment`, 494:29 `invalid_assignment`
- **E · lib/features/fabrication/domain/families/tbranch_engine.dart** — 1: 202:9 `undefined_named_parameter`
- **E · lib/features/fabrication/domain/pattern/pattern_dto.dart** — 1: 782:58 `invalid_constant`
- **E · lib/features/fabrication/presentation/export_screen.dart** — 1: 248:9 `undefined_named_parameter`
- **E · lib/features/fabrication/presentation/fabrication_editor_screen.dart** — 1: 59:38 `undefined_getter`
- **E · lib/features/library/presentation/library_screen.dart** — 2: 766:11 `undefined_class`, 766:36 `undefined_identifier`
- **E · lib/features/library3d/presentation/viewer_screen.dart** — 3: 48:9 `undefined_class`, 83:15 `undefined_class`, 412:7 `undefined_named_parameter`
- **E · lib/features/machine_doctor/infrastructure/flutter_maintenance_notifier.dart** — 6: 57:19 `missing_required_argument`, 58:7 `extra_positional_arguments_could_be_named`, 88:21 `missing_required_argument`, 88:28 `extra_positional_arguments_could_be_named`, 113:19 `missing_required_argument`, 113:26 `extra_positional_arguments_could_be_named`
- **E · lib/features/machine_doctor/infrastructure/maintenance_schedule_service.dart** — 1: 49:24 `undefined_class`
- **E · lib/features/machine_doctor/presentation/cause_assessment_screen.dart** — 4: 229:47 `argument_type_not_assignable`, 403:15 `undefined_named_parameter`, 472:15 `undefined_named_parameter`, 651:9 `undefined_named_parameter`
- **E · lib/features/machine_doctor/presentation/inspection_screen.dart** — 1: 543:9 `undefined_named_parameter`
- **E · lib/features/machine_doctor/presentation/machine_detail_screen.dart** — 5: 125:21 `missing_required_argument`, 137:21 `missing_required_argument`, 149:21 `missing_required_argument`, 161:21 `missing_required_argument`, 173:21 `missing_required_argument`
- **E · lib/features/machine_doctor/presentation/machine_scan_screen.dart** — 1: 224:23 `undefined_named_parameter`
- **E · lib/features/machine_doctor/presentation/nameplate_screen.dart** — 1: 259:31 `argument_type_not_assignable`
- **E · lib/features/machine_doctor/presentation/reminders_screen.dart** — 1: 295:9 `undefined_named_parameter`
- **E · lib/features/projects/presentation/project_detail_screen.dart** — 5: 328:23 `non_type_as_type_argument`, 358:30 `non_type_as_type_argument`, 361:36 `non_type_as_type_argument`, 362:26 `non_type_as_type_argument`, 363:33 `non_type_as_type_argument`
- **E · lib/features/projects/presentation/project_edit_screen.dart** — 3: 59:45 `undefined_getter`, 115:5 `non_exhaustive_switch_statement`, 123:42 `undefined_getter`
- **E · lib/features/projects/presentation/project_form_screen.dart** — 1: 157:5 `non_exhaustive_switch_statement`
- **E · lib/features/workshop/domain/money.dart** — 2: 316:31 `undefined_method`, 325:31 `undefined_method`
- **E · lib/features/workshop/export/document_exporter.dart** — 1: 26:29 `invalid_assignment`
- **E · lib/features/workshop/export/quotation_document.dart** — 5: 118:7 `undefined_method`, 222:11 `undefined_method`, 224:11 `undefined_method`, 230:23 `undefined_method`, 258:23 `undefined_method`
- **E · lib/features/workshop/presentation/invoice_editor_screen.dart** — 1: 193:41 `undefined_getter`
- **E · lib/features/workshop/presentation/quotation_preview_screen.dart** — 11: 36:19 `argument_type_not_assignable`, 41:19 `argument_type_not_assignable`, 65:55 `undefined_getter`, 66:20 `argument_type_not_assignable`, 123:41 `undefined_getter`, 133:40 `undefined_getter`, 217:40 `undefined_method`, 305:15 `undefined_method`, 306:55 `unchecked_use_of_nullable_value`, 315:15 `undefined_method`, 447:17 `undefined_method`
- **E · lib/features/workshop/presentation/quotations_screen.dart** — 6: 38:19 `argument_type_not_assignable`, 40:16 `argument_type_not_assignable`, 107:67 `undefined_getter`, 116:19 `argument_type_not_assignable`, 234:57 `undefined_getter`, 236:59 `undefined_getter`
- **E · lib/features/workshop/presentation/quote_builder_screen.dart** — 12: 75:25 `ambiguous_import`, 76:30 `ambiguous_import`, 78:24 `ambiguous_import`, 106:41 `undefined_getter`, 134:40 `undefined_getter`, 259:45 `undefined_method`, 374:19 `argument_type_not_assignable`, 379:19 `argument_type_not_assignable`, 411:36 `undefined_method`, 428:36 `invalid_assignment`, 434:68 `undefined_getter`, 438:62 `undefined_getter`
- **E · lib/features/workshop/presentation/reports_screen.dart** — 1: 36:39 `undefined_getter`
- **E · lib/features/workshop/presentation/workshop_profile_screen.dart** — 1: 135:19 `argument_type_not_assignable`
- **U · test/app/startup_gate_test.dart** — 1: 35:7 `non_abstract_class_inherits_abstract_member`
- **E · test/data/fabrication_migration_test.dart** — 1: 101:9 `undefined_method`
- **E · test/features/backup/backup_v3_format_test.dart** — 3: 362:24 `const_with_non_const`, 396:24 `const_with_non_const`, 397:24 `const_with_non_const`
- **E · test/features/customers/customers_test.dart** — 1: 137:13 `undefined_class`
- **E · test/features/cutting/cut_runner_polygon_test.dart** — 4: 18:11 `const_constructor_param_type_mismatch`, 18:17 `argument_type_not_assignable`, 51:53 `undefined_identifier`, 69:63 `undefined_identifier`
- **E · test/features/cutting/plan_exports_test.dart** — 2: 25:9 `const_constructor_param_type_mismatch`, 25:15 `argument_type_not_assignable`
- **E · test/features/cutting/solver1d_test.dart** — 2: 42:17 `argument_type_not_assignable`, 176:28 `undefined_getter`
- **E · test/features/cutting/solver_polygon_test.dart** — 4: 35:17 `const_constructor_param_type_mismatch`, 35:23 `argument_type_not_assignable`, 82:36 `const_constructor_param_type_mismatch`, 82:42 `argument_type_not_assignable`
- **E · test/features/cutting/stock_ledger_test.dart** — 1: 247:55 `undefined_getter`
- **E · test/features/fabrication/elbow_engine_test.dart** — 1: 176:9 `undefined_named_parameter`
- **E · test/features/fabrication/square_round_engine_test.dart** — 1: 19:13 `undefined_class`
- **U · test/features/home/home_layout_test.dart** — 1: 28:7 `non_abstract_class_inherits_abstract_member`
- **E · test/features/machine_doctor/service_records_test.dart** — 1: 101:15 `undefined_named_parameter`
- **U · test/features/onboarding/first_launch_gate_test.dart** — 1: 31:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/projects/project_actions_test.dart** — 1: 15:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/projects/projects_screen_test.dart** — 1: 29:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/search/global_search_screen_test.dart** — 2: 34:7 `non_abstract_class_inherits_abstract_member`, 66:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/settings/onboarding_flow_test.dart** — 1: 32:7 `non_abstract_class_inherits_abstract_member`
- **U · test/features/settings/settings_screen_test.dart** — 1: 23:7 `non_abstract_class_inherits_abstract_member`
- **U · tool/preview/batch5_previews.dart** — 2: 34:7 `non_abstract_class_inherits_abstract_member`, 62:7 `non_abstract_class_inherits_abstract_member`
- **U · tool/preview/preview_capture.dart** — 1: 28:7 `non_abstract_class_inherits_abstract_member`

Baseline diagnostics indexed: 122 across 51 files.

## Remaining work

- Implement all missing test and preview repository methods as meaningful fakes consistent with ProjectRepository and SettingsRepository; no methods, assertions or tests should be skipped.
- Recheck every edited production interface against the fresh analyzer report, particularly quotation snapshots and exact monetary validation, notification scheduling, polygon safety and project result handling.
- Consolidate the two percentage parsers without changing financial validation semantics; review all stock and URI export behavior.
- Rerun owner-side Drift generation and analysis; independently run tests, migration/backup verification and engineering/safety validation before completion.
