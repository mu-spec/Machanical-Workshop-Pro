# Mechanical Workshop Pro — read-only audit, preliminary evidence package

**Audit target:** repository commit `9712d7da6b2916e555654276e20f28f3aafbab00`. **Status: incomplete; not release approval.** This package inventories the 93 V4 review views and samples every feature directory, but does **not** substantiate a complete control-by-control, data-set-by-data-set, design-reference-by-reference, or calculation-by-calculation audit. Rows marked “requires runtime verification” are not assertions of correct implementation. Screen recordings were not provided. Do not infer physical rendering, action success or production readiness from a route, a class, a written test, or owner build success.

## Authority and conflicts

`docs/product/PRD.md` is the master product/phase specification; its early green palette is explicitly superseded by `docs/design/design_status.md` and the precedence in `docs/final-design/Design_System.md`. The latter says approved physical Home first, accepted Welcome/Foundation second, original 13 crops third, V4 proposals pending approval. Do not call all 93 V4 views independently approved. `docs/final-design/Screen_Inventory.md` describes 93 browser review views (including shared states), while `docs/design/screen_inventory.md` describes 62 screens; these are different inventories, not interchangeable counts. Reference files `01-home.webp`, `05-cut-plan.webp`, and `08-machine-doctor.webp` were visually inspected as **reference images only**; no application screenshot was available for a visual comparison. Other reference images/assets require individual visual review.

## Coverage and counts

- **22 feature directories** enumerated under `app/lib/features`, all included in the feature matrix at least once. This is a source-file mapping and selective inspection, not proof every feature or control was audited.
- **31 scoped feature/subfeature inventory rows** in `FEATURE_COMPLETENESS_MATRIX.csv`; these are audit groupings, not a verified count of every product capability. Classifications are conservative: 0 complete in source; 0 assigned incorrect as an entire feature; 0 counted missing or placeholder as an entire feature; 0 assigned approved-deferred as an entire feature; 0 partial as an entire feature; **31 require runtime verification**. Specific documented defects and limitations are recorded separately; unassigned classifications do not imply none exist.
- **93 V4 review views** transcribed into both screen and functional matrices (23 foundation, 15 parts, 10 calculators/materials, 9 fabrication, 7 cutting, 10 workshop, 10 Machine Doctor, 9 advanced). They include states and composite views, not 93 independently verified screens. `app_router.dart` contains **84 textual `path:` declarations**; dynamic loops, aliases, nested paths and states mean this is not a unique active route count. There are **84 files named `*screen.dart`** under feature directories; these file names are not a screen count. Exact active route, screen, state and interactive-control totals are **not established**.
- The scoped issue register has **18 findings: 1 Critical, 10 High, 7 Medium, 0 Low**. These are audit-priority findings including risks and evidence gaps, not counts of confirmed failures or every application defect. All remain open for evidence or separately authorized remediation.
- Owner reports **985 passed / 72 failed / 1,057 outcomes / 93.19%**, followed by a successful physical Android build and installation. This is a user-reported result, not reproduced here. The detailed 72-failure names/log and current lockfile are not available; the 89-item Round 5 log and ledger are older and cannot be relabelled as the latest 72.

## Most consequential observations

1. `QA-001` reservation attribution and clamping risk; `QA-002` reversal identity and offcut dependencies remain unresolved. Do not accept these as safe stock accounting until multi-job transaction tests pass.
2. `QA-003` true historical migration verification remains incomplete; `QA-004` 44 earlier Drift warnings are not attributed. An observed warning is not proof of shared executor corruption.
3. `QA-005` attachment and imported binary bytes are not portable in the backup; this is a historically disclosed scope limitation, not an assertion of a newly introduced regression. Cross-device recovery needs an explicit owner decision.
4. `QA-006` T-branch mesh returns ring points while viewport contract expects triangle soup. Independent manufacturing geometry remains unverified despite candidate repairs.
5. `QA-007` due-date/instant semantics require agreement and device/timezone verification. User-reported latest 72 names are unavailable (`QA-012`).
6. Advanced Studio has documented limitations and deferred verification (`QA-011`); no claim of 3D CAD/FEA or certified diagnosis should be inferred.

## Deliverables and reading order

Read `PRIORITIZED_ISSUE_REGISTER.csv`, `DATABASE_INTEGRITY_AUDIT.md`, `ENGINEERING_ACCURACY_AUDIT.md`, then `REAL_DEVICE_RECORDING_CHECKLIST.md`. `FEATURE_COMPLETENESS_MATRIX.csv`, `SCREEN_DESIGN_AUDIT.csv` and `FUNCTIONAL_VERIFICATION_MATRIX.csv` are *coverage maps and proposed observations*, not proof of completed inspection. Other files cover usability, architecture, test gaps and proposed decisions. Evidence references are relative repository paths; issue severity is a provisional prioritization, not a measured incident rate.

## Explicit audit gaps / next inputs

Request the complete 72-failure original log and index, owner-resolved lockfile, release build/device environment details, physical recordings, and historic SQLite fixtures. Full source-to-PRD tracing, every control, each design asset/license and all engineering standards/datasets remain to be audited. No new owner approval for deferred features is inferred. No source, test, asset, dependency, schema or configuration changes were made as part of this audit. No tests, analysis, builds, generation, Gradle, emulator or CI were run. Phase 10B was not started.
