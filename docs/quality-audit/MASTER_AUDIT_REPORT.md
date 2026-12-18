# Mechanical Workshop Pro — read-only audit, preliminary evidence package

**Audit target:** repository commit `9712d7da6b2916e555654276e20f28f3aafbab00`. **Status: still incomplete; not release approval.** This expanded package inventories the 93 V4 review views, indexes 112 PRD bullets and 697 callback occurrences, examines all 13 original reference crops plus approved Home and onboarding reference images, and samples every feature directory. It does **not** substantiate a complete control-by-control, data-set-by-data-set or calculation-by-calculation audit. Rows marked “requires runtime verification” are not assertions of correct implementation. Screen recordings were not provided. Do not infer physical rendering, action success or production readiness from a route, a class, a written test, or owner build success.

## Authority and conflicts

`docs/product/PRD.md` is the master product/phase specification; its early green palette is explicitly superseded by `docs/design/design_status.md` and the precedence in `docs/final-design/Design_System.md`. The latter says approved physical Home first, accepted Welcome/Foundation second, original 13 crops third, V4 proposals pending approval. Do not call all 93 V4 views independently approved. `docs/final-design/Screen_Inventory.md` describes 93 browser review views (including shared states), while `docs/design/screen_inventory.md` describes 62 screens; these are different inventories, not interchangeable counts. All 13 original numbered reference crops, approved Home top/scrolled and Welcome/Units V2 were visually inspected as **reference images only**. No current application screenshot or recording was available for a visual comparison. Other assets and design variants require individual visual review.

## Coverage and counts

- **22 feature directories** enumerated under `app/lib/features`, all included in the feature matrix at least once. This is a source-file mapping and selective inspection, not proof every feature or control was audited.
- **39 scoped feature/subfeature inventory rows**: 28 partial, 3 incorrect (group-level source evidence), 1 missing, 2 explicit unavailable/placeholder routes, 5 documented deferred capabilities, and 0 asserted complete. These are scoped audit groupings, not every product capability; the deferred classification records documented boundaries and does not imply fresh owner approval. Runtime outcomes remain unverified.
- **93 V4 review views** transcribed into both screen and functional matrices (23 foundation, 15 parts, 10 calculators/materials, 9 fabrication, 7 cutting, 10 workshop, 10 Machine Doctor, 9 advanced). They include states and composite views, not 93 independently verified screens. `app_router.dart` contains **84 textual `path:` declarations**; dynamic loops, aliases, nested paths and states mean this is not a unique active route count. There are **84 files named `*screen.dart`** under feature directories; these file names are not a screen count. Exact active route, screen, state and interactive-control totals are **not established**.
- The scoped issue register has **27 findings: 2 Critical, 12 High, 13 Medium, 0 Low**. These are audit-priority findings including risks and evidence gaps, not counts of confirmed failures or every application defect. All remain open for evidence or separately authorized remediation.
- Owner reports **985 passed / 72 failed / 1,057 outcomes / 93.19%**, followed by a successful physical Android build and installation. This is a user-reported result, not reproduced here. The detailed 72-failure names/log and current lockfile are not available; the 89-item Round 5 log and ledger are older and cannot be relabelled as the latest 72.

## Most consequential observations

1. `QA-019` crossed-belt length and `QA-020` small-driver wrap-angle defects are supported by independent geometric derivations; no correction is authorized.
2. `QA-001` reservation attribution and clamping risk; `QA-002` reversal identity and offcut dependencies remain unresolved. Do not accept these as safe stock accounting until multi-job transaction tests pass.
3. `QA-003` true historical migration verification remains incomplete; `QA-004` 44 earlier Drift warnings are not attributed. An observed warning is not proof of shared executor corruption.
4. `QA-005` attachment and imported binary bytes are not portable in the backup; this is a historically disclosed scope limitation, not an assertion of a newly introduced regression. Cross-device recovery needs an explicit owner decision.
5. `QA-006` T-branch mesh returns ring points while viewport contract expects triangle soup. Independent manufacturing geometry remains unverified despite candidate repairs.
6. `QA-007` due-date/instant semantics require agreement and device/timezone verification. User-reported latest 72 names are unavailable (`QA-012`).
7. Advanced Studio has documented limitations and deferred verification (`QA-011`); no claim of 3D CAD/FEA or certified diagnosis should be inferred.

## Deliverables and reading order

Read `PRIORITIZED_ISSUE_REGISTER.csv`, `DATABASE_INTEGRITY_AUDIT.md`, `ENGINEERING_ACCURACY_AUDIT.md`, then `REAL_DEVICE_RECORDING_CHECKLIST.md`. `FEATURE_COMPLETENESS_MATRIX.csv`, `SCREEN_DESIGN_AUDIT.csv` and `FUNCTIONAL_VERIFICATION_MATRIX.csv` are *scoped assessments and proposed observations*, not proof of completed inspection. `DESIGN_REFERENCE_REVIEW.md` records the observed reference-to-source mapping; `PRD_REQUIREMENT_TRACE.csv` indexes 112 bullet lines but is not a complete subclause-level trace; `SOURCE_CONTROL_INDEX.csv` identifies 697 lexical callback occurrences, not a fully inspected control inventory. Other files cover usability, architecture, test gaps and proposed decisions. Evidence references are relative repository paths; issue severity is a provisional prioritization, not a measured incident rate.

## Explicit audit gaps / next inputs

Request the complete 72-failure original log and index, owner-resolved lockfile, release build/device environment details, physical recordings, and historic SQLite fixtures. Full source-to-PRD tracing, every control, each design asset/license and all engineering standards/datasets remain to be audited. No new owner approval for deferred features is inferred. No source, test, asset, dependency, schema or configuration changes were made as part of this audit. No tests, analysis, builds, generation, Gradle, emulator or CI were run. Phase 10B was not started.
