# Implementation roadmap — design approval gate

This package is NOT authorization to begin Batch 2. Owner first approves the complete visual design, resolves missing assets, settles count/state conventions and records exact approvals. Final Home visual composition approved from physical screenshots; the last observed full test run was 114 passed / 0 failed. Final analyzer/build state on the exact implementation commit, system navigation icon contrast and physical functional checks must still be confirmed. No production files are changed by this package.

After approval, store package under `docs/final-design/` in the existing repository. Read latest source before every change. Preserve existing architecture (Flutter/Riverpod/GoRouter/Drift/SQLite, offline-first), approved Home assets and Android build configuration. Review `docs/product/PRD.md`, current operating rules and exact phase plan. Never treat the browser demo as a software requirement that supersedes the PRD.

| Phase | Implementation gate |
|---|---|
| 01 | Finish foundation navigation, projects, settings, search and backup only in assigned batches; retain honest unavailable behavior. |
| 02 | Validated catalog families, provenance, measurement and designation lookup, OCR confirmation, comparisons. |
| 03 | 14 reviewed calculator variants, materials and verified formula fixtures, fits/tolerances. |
| 04 | Eight independently verified fabrication families, parametric geometry, BOM, DXF/PDF. |
| 05 | 1D/2D solver verification, stock/offcut and incomplete constraints. |
| 06 | Connected project artifacts, inventory ledger, costing, quote/customer/report persistence. |
| 07 | Technical and safety reviewer sign-off before diagnostic visibility, equipment records, service/reminders. |
| 08 | Licensed verified 3D model library, viewer, measurement and annotation. |
| 09 | Supported constraints/mechanisms, motion validation, save/export. |
| 10 | Release, monetization/localization choices, legal content, signing, Play QA. |

Arena implements only explicit assigned scope; no builds, tests, analysis, emulators, ZIP or dependency/Gradle changes without approval. It may author tests and report source changes; no fabricated passing claims. Owner pushes changes, pulls on Windows, runs analyzer and tests, builds APK/AAB locally and verifies actual device. ChatGPT reviews reports against approved specs. Release only validated, usable modules; engineering outputs need qualified reviewer sign-off. Do not confuse design review completion with engineering validation.

## Browser verification record
V4: rendered 93 review views, checked navigational target IDs and loaded image elements, rendered 14 calculator input/result variants and 8 fabrication input variants. Checked 12 key layouts at four widths (320, 360, 390, 412) and three CSS text sizes (100%, 150%, 200%): no detected horizontal overflow beyond 2px or scroll viewport below 160px in that test. No observed JavaScript page errors. This was a Chromium content-render test, not exhaustive click-path/visual/state/accessibility QA or Android testing. Review notes are browser-local where supported; export before closing. Static diagrams and engineering buttons are not validated calculations or real exports.
