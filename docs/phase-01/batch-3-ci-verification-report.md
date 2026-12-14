# Batch 3 — CI Verification Report

**Batch:** Phase 01, Batch 3 — Projects (create, list, search, sort, rename, delete)
**Verified commit:** `b9f0d9905204640b5ad3734e3cc77196d88353f1`
**Run:** [#49236546537](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49236546537) — `push`, attempt 1, **success**, 166 s
**Date:** 2026-12-14

---

## 1. Scope

Establish permanent automated verification on GitHub Actions, then use it to verify
Batch 3 — which had been committed and pushed **without ever being compiled**.

Batch 3 functionality is unchanged by this work. No feature was added, removed or
redesigned. Three production defects were repaired, because the code as pushed did
not compile or could not be operated.

## 2. What the CI system does

`.github/workflows/verify.yml` — one job, `analyze + test`, `ubuntu-24.04`.

| # | Step |
|---|---|
| 1 | Check out the exact commit (`fetch-depth: 1`) |
| 2 | Install Flutter **3.50.3** (stable, SDK cached) |
| 3 | Report the resolved `flutter --version` / `dart --version` |
| 4 | Restore caches keyed on `app/pubspec.lock` |
| 5 | `flutter pub get` |
| 6 | `dart run build_runner build` |
| 7 | Assert `lib/data/database/app_database.g.dart` exists |
| 8 | `flutter analyze` |
| 9 | `flutter test --reporter expanded` |
| 10 | Publish a summary table to `$GITHUB_STEP_SUMMARY` (`if: always()`) |

Triggers: `push` to main, `pull_request` to main, `workflow_dispatch`.
`permissions: contents: read`. `concurrency` with `cancel-in-progress: true`.
`timeout-minutes: 30`. **No APK step** — routine verification stays cheap.

Three deliberate deviations from a naive workflow:

- **`flutter analyze` is strict, not `--no-fatal-infos`.** The project standard is
  zero analyzer issues; allowing infos would let a new lint pass silently.
- **`build_runner` without `--delete-conflicting-outputs`.** That flag was removed
  upstream; passing it emits "these options have been removed and were ignored",
  which reads like a problem in the log and masks real warnings.
- **The generated file is asserted explicitly.** A generator that reports success
  while writing nothing would otherwise appear later as a confusing analyzer error.

No Flutter version, dependency, Gradle or Android configuration was changed to suit
CI. The version was pinned to what the project already targets.

## 3. Result on the verified commit

| Check | Result | Evidence from the run log |
|---|---|---|
| Toolchain resolved | **Flutter 3.50.3**, Dart 3.14.3, stable | `Flutter 3.50.3 • channel stable`, `Tools • Dart 3.14.3` |
| Dependency resolution | pass | `Got dependencies!` |
| Database code generation | **pass** | `Built with build_runner/aot in 31s; wrote 123 outputs` |
| Generated file present | **pass** | `app_database.g.dart generated (504 lines)` |
| Analyzer | **zero issues** | `No issues found! (ran in 5.1s)` |
| Tests | **201 passed, 0 failed** | `00:11 +201: All tests passed!` |
| Job | **success** | all 11 steps green; no `::error` emitted |

## 4. Failures found, and their root causes

Running the real toolchain for the first time surfaced **13 analyzer errors, 36
lints and 6 failing tests**. All are fixed in `1941c7a`. The workflow commit
`b9f0d99` is workflow-only.

### 4.1 Production defects

**(a) Wrong generated table class name — 5 errors.**
`app_database.dart` referred to `ProjectsTable`; `drift_dev` generates
`$ProjectsTable`. A Batch 3 comment asserted the wrong name as fact, which is how it
survived the static audit. Fixed by correcting the type at all five sites.

**(b) The row menu was unreachable by a screen reader.**
In `project_card.dart` the kebab's `Semantics` was merged into the card node. The
rendered node carried one concatenated label and **one** tap action, which opened
the detail screen. A screen-reader user therefore could not open the row menu at
all. Fixed with `container: true`. Verified before/after: one node with
`actions=4194305` before, two independent nodes after.

**(c) Both bottom sheets threw on open.**
The sort sheet and the row-action sheet each placed a `ListTile` inside a decorated
`Container` with no `Material` ancestor. The framework asserts exactly this ("ListTile
background color or ink splashes may be invisible"), and the ink was in fact
invisible. `ListTile` is the correct widget here, so the container was wrong: now
`Material` + `Padding`, with identical geometry and radius.

### 4.2 Test defects

Each was fixed at its root cause. **No test was deleted, skipped or weakened.** The
assertion count went **200 → 201**.

- **`project_name_test` asserted something untrue.** It claimed 120 Devanagari
  characters are 360 UTF-16 code units. They are 120 — U+0915 is in the Basic
  Multilingual Plane. **The validator was already correct**; the test was wrong. It
  now asserts the BMP-versus-astral distinction that genuinely exists.
- **The empty-dashboard test demanded one "Create project".** The approved design
  deliberately offers two — the floating button and the empty state's action. The
  test now asserts both.
- **`find.bySemanticsLabel('Clear search').first` matched the page header's close
  icon**, which comes first in the tree. The test closed the search bar and then
  expected the list restored. Now scoped to the search field's own button.
- **The fake repository cached its query at subscribe time** and re-emitted it
  unchanged, so deletes and creates never reached the screen. It now recomputes per
  emission, like Drift's `watch()`.
- **`home_layout_test`'s `_FakeRepo`** needed the two methods Batch 3 added to the
  interface; 18 lines added, no existing assertion touched.

## 5. Files changed

| File | Change |
|---|---|
| `.github/workflows/verify.yml` | new — the verification workflow |
| `app/lib/data/database/app_database.dart` | `$ProjectsTable` type fix |
| `app/lib/features/projects/presentation/widgets/project_card.dart` | kebab semantics container |
| `app/lib/features/projects/presentation/projects_screen.dart` | both sheets use `Material`; import fix |
| `app/lib/features/projects/presentation/project_form_screen.dart` | `ProjectFilter` import |
| `app/lib/features/projects/presentation/project_detail_screen.dart` | `const` corrections |
| `app/test/features/home/home_layout_test.dart` | two interface methods on the fake |
| `app/test/features/projects/project_name_test.dart` | corrected runes assertion |
| `app/test/features/projects/project_actions_test.dart` | enum imports |
| `app/test/features/projects/projects_screen_test.dart` | live fake repository, scoped finders, two-affordance assertion |

## 6. What is verified, and what is not

**Implemented:** Batch 3 project management — real create, rename, soft delete;
search with LIKE escaping; three sort orders; date bands sharing `ProjectDateBands`
with SQL; both create entry points through one `ProjectActions` write path; Home kept
in sync by one Drift stream; schema `id, name, createdAt, updatedAt, deletedAt`
unchanged at `schemaVersion 1`.

**Automatically verified on `b9f0d99`:** compilation, database code generation,
zero analyzer issues, 201 tests, on the pinned toolchain, on a clean CI runner.

**NOT verified — requires a device:** actual rendering, animation, scroll feel,
touch targets under real fingers, keyboard behaviour, and behaviour at 320 dp and
412 dp with 200 % text scale. Widget tests assert layout does not overflow; they do
not prove it looks right.

**NOT verified — requires engineering review:** the six Tools artworks remain under
an outstanding rights review. That gate is unchanged by this report.

**Still open:** the `workflow_dispatch` trigger is configured but has never been
exercised end to end — see §7.

## 7. Limitations

- **`workflow_dispatch` is configured but unproven.** Firing it needs `actions: write`;
  the credential available to the agent was `actions: read`, so GitHub returned
  `403 Resource not accessible by personal access token`. The trigger is declared and
  syntactically valid; a maintainer should press "Run workflow" once to confirm it.
- **`pull_request` trigger is unproven.** No PR has been opened against main since
  the workflow landed. The `push` trigger is proven.
- **Cache effectiveness is unmeasured.** The first run started cold. A second run is
  needed to confirm the `pubspec.lock`-keyed cache warms correctly.
- **No dependency or SDK upgrade was performed**, deliberately. `pub get` reports 26
  packages with newer versions incompatible with current constraints; that is a
  planned, reviewed change, not a CI concern.

## 8. Commit history

Preserved in full. No force-push, no squash, no rewrite.

```
b9f0d99  ci: add permanent Actions verification workflow
1941c7a  fix(projects): correct defects the first real compile caught
76c72ff  feat(projects): genuine project management for Batch 3
6d24e1d  Model the card border in the compaction height; no production change
```

`b9f0d99` contains only the workflow. The application fixes are isolated in
`1941c7a`, so the history shows plainly that Batch 3 as originally pushed was
broken and what repaired it.

## 9. Gate status

Batch 3 now has a green Actions run on its exact commit and is technically
verified. **Owner approval is still required**, and Batch 4 has not been started.
