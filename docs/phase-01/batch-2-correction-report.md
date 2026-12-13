# Phase 01 · Batch 2 — Verification Correction

**Supersedes nothing.** This is a correction round on `b249509`, the commit the owner
verified. Batch 2's report (`batch-2-report.md`) stands as the record of what was built;
this file records what was wrong with it and what was changed.

**Status:** corrected, awaiting owner re-verification. No Flutter analysis, tests or
builds were run in the authoring workspace. **I am not claiming any test passes.**

---

## 1. Owner-side result being corrected

```
flutter analyze   35 issues   (8 errors, 27 lint notices)
flutter test      125 passed, 2 failed
expected          146
```

Both counts now reconcile exactly, and the numbers turned out to be a precise
fingerprint of the root causes rather than a vague shortfall. See §6.

---

## 2. Root causes, in the order they mattered

### A1/A2 — `AppSpacing.toolTileGap` was never defined (3 errors)

**Cause.** In Batch 2 I added the Tools tokens by editing `app_spacing.dart` with a
match on the `cardGap` declaration. That match landed the *first* new token inside
`AppSizes` (which begins at line 40 of that file), not inside `AppSpacing` (line 8),
which is where the layout-gap tokens live. The constant was therefore
`AppSizes.toolTileGap`, while three call sites referenced `AppSpacing.toolTileGap`:

- `tools_layout_metrics.dart:52`
- `tools_screen.dart:125`
- `tools_screen.dart:132`

Each is an `undefined_getter`, and each is an error rather than a lint, because the
constant genuinely did not exist on that class.

**Why my own pre-commit audit missed it.** My static check collected the union of all
`AppTypography`/`AppSizes`/`AppSpacing` symbols across the theme files and asserted
that every symbol *used anywhere* existed *somewhere*. `toolTileGap` did exist — on the
wrong class. The audit never verified `ClassName.member` membership. It reported
"31 used, 0 missing" and was structurally incapable of catching this.

**Correction.** `toolTileGap` is defined once, in `AppSpacing`, at line 21, as the
approved 10dp — sitting directly beside `cardGap`, which is the 10dp vertical gap the
Home dashboard already uses, so the two dashboards share one rhythm. The duplicate was
**removed** from `AppSizes` rather than left in place: two competing definitions of one
gap is exactly how a token set rots. Verified: one definition, three references, all
resolving.

### A3 — malformed `testWidgets` declaration (5 errors)

**Cause.** At `tools_screen_test.dart:434` the test description had been written as
two adjacent string literals **separated by a comma**:

```dart
testWidgets('no module screen exposes an input or a result', '
    '(nothing here can produce a number)', (WidgetTester tester) async {
```

`testWidgets` takes two positional parameters. This call passed three: two strings and
the body. Every one of the 5 errors follows from that single defect — the framework
rejects the extra argument, the body expression `(WidgetTester tester) async {` is
suddenly in argument position, and the enclosing `group` fails to resolve.

**Why I twice hand-reviewed this line and judged it "fine".** I was running a
bracket-balance heuristic. Braces *were* balanced — masked single-line string literals
and the stray `'` collapsed into the following string, so the counts came out even. The
defect was never a bracket problem; it was an **arity** problem. Adjacent string
literals are legal Dart, `'a', 'b'` as two positional arguments is legal syntax, and
the only thing wrong was that there was one argument too many. A balance check cannot
see that. I have stopped trusting that heuristic and replaced it with a lexer that
classifies each argument and counts the string literals before the first non-string
argument — it now reports exactly this one defect and nothing else across all seven
files.

**Correction.** Merged into one adjacent-literal group:

```dart
testWidgets('no module screen exposes an input or a result '
    '(nothing here can produce a number)', (WidgetTester tester) async {
```

The test body is untouched, and the test is now registered.

### B — 27 lint notices

**Cause.** Two mechanical classes, both mine:

- **`require_trailing_commas`, 24 occurrences** — all in the two new test files. Every
  one was a multi-line `expect(actual, matcher, reason: '…')` whose closing `)` sat on
  the same line as the final string, so there was no trailing comma to trigger the
  formatter's expansion. They were concentrated in exactly the two files written last.
- **`prefer_const_constructors`, 3 occurrences** — all in `tools_screen.dart`: the
  header `Semantics(header: true, …)`, its `Text('Tools & Utilities', …)` child, and
  the standalone sub-heading `Text(...)`. All three are fully constant; the `const` was
  simply omitted on the first one, which then prevented the two nested ones from being
  const.

**Correction.** All 24 received a real trailing comma with the closing paren dedented to
match its opening call — not a comma crammed in front of the bracket. All 3 received
`const`. **No analyzer rule was suppressed, no `analysis_options.yaml` change was made,
and no exclusion was added.** The only `// ignore` comments in the new files are the
six `deprecated_member_use` import suppressions that mirror the pre-existing convention
in `lib/app.dart`, `app_theme.dart`, `home_screen.dart`, `empty_projects_card.dart` and
others, plus one `discarded_futures` on `handlePopRoute()` whose future cannot be
awaited in a test body. Those are pre-existing project policy, unchanged by this round,
and none of them hide anything this round introduced.

### C — the artwork optical test (1 of the 2 failures)

This is the substantive one, so it gets its own section. See §3.

---

## 3. Artwork normalisation — the actual arithmetic

**Reported failure:** expected deviation `< 0.06`, calculator actual `0.3325860493467222`.

I reproduced that number exactly (`-0.3325860493467220`; the sign differs only because
the test compares `abs()`), which pins the cause rather than leaving it a guess.

### What the test did

```dart
rendered.add(assets[m.id]!.mass * scale2);   // raw alpha count x scale^2
```

`_Asset.mass` is the **total** alpha sum of the decoded image. The test multiplied that
raw total by the square of the linear multiplier and compared across tiles.

### Three independent errors in that one line

1. **No source-dimension normalisation.** `Part Identifier` ships at 512²; the other
   five at 256². A total alpha count therefore carries a factor of four for that file
   before any rendering is considered. This is the dominant term: it is why the
   *same* assertion read **+166%** for Part Identifier and **≈ −33%** for every other
   tile. The mean was dragged upward by one 4×-oversized sample, so five tiles looked
   equally *light* and one looked enormously *heavy*.
2. **The multiplier was applied to the wrong quantity — partly.** Squaring the linear
   multiplier *is* right for an area, and the test did do that. But squaring a
   quantity that has not been normalised for source area just squares the error.
3. **The comparison basis did not match how the tile draws.** The tile uses
   `BoxFit.contain` into a **shared** square frame, so on screen every file covers the
   same frame area. That makes **coverage** — alpha mass per unit of source area — the
   correct apportionment basis, not raw pixel count. All six files also keep their
   transparent margin (nothing is cropped), so coverage rather than the ink's bounding
   box is the honest measure.

### The correct model

Rendered alpha area = `coverage × artworkScale²`, where
`coverage = sum(alpha)/255 ÷ (sourceWidth × sourceHeight)`.

Equivalently — and this is the form the six multipliers were originally derived from —
with a 256px source as reference:

```
rendered area ∝ (alpha mass / source area) × (artworkScale × sourceWidth / 256)²
```

I verified this against the shipped bytes:

| Tile | Native | Alpha coverage | Multiplier | Rendered area | Deviation |
|---|---|---|---|---|---|
| Calculators | 256² | 0.5014 | 0.923 | 0.427182 | **+0.10%** |
| Part Identifier | 512² | 0.4777 | 0.945 | 0.426611 | −0.03% |
| Fabrication Tools | 256² | 0.4086 | 1.022 | 0.426723 | −0.01% |
| Cutting Optimizer | 256² | 0.3954 | 1.039 | 0.426778 | +0.01% |
| Materials Library | 256² | 0.4498 | 0.974 | 0.426717 | −0.01% |
| 3D Viewer | 256² | 0.3544 | 1.097 | 0.426487 | −0.06% |

**Worst deviation 0.101%, against a 6% threshold.** The six multipliers were correct all
along; it was the measurement that was wrong. That is corroborated independently by
`batch-2-report.md` §5, which already tabulated exactly these coverage figures (50.1%,
47.8%, 40.9%, 39.5%, 45.0%, 35.4%) when the multipliers were derived — the test simply
failed to use them.

### What was changed, and what was not

- **Changed:** the test's model, from `mass × scale²` to `coverage × scale²`, with the
  reasoning written into the test so the next person cannot repeat it. The failure
  message now names the source width, the coverage and the multiplier.
- **Not changed:** all six `artworkScale` values. The `lessThan(0.06)` threshold. The
  six artwork files (still byte-identical; no regeneration). `_Asset` already computed
  `coverage` correctly and was left alone. `BoxFit.contain` in both
  `tool_tile.dart` and `tool_module_screen.dart`.

**Production and test now use the same normalisation,** which was the actual defect:
production applies `artworkScale` to a file fitted into a fixed frame — an area
operation on a coverage basis — and the test now measures precisely that.

---

## 4. Test count — why 127 was registered instead of 146

The owner saw **125 passed + 2 failed = 127 registered**. That number is not random; it
decomposes exactly:

| Component | Registered |
|---|---|
| Baseline suite (`core/` 11, `home/` 65, `shell/` 38) | 114 |
| `tools_artwork_test.dart` — loads and runs | 12 |
| **Total that can run** | **126** |
| `tools_screen_test.dart` — **fails to compile** (root cause A3) | 1 failure entry |
| **Total reported** | **127** |

`tools_artwork_test.dart` contributed **11 passing + 1 failing** (the optical test), and
the screen-test file contributed a single load-time error entry. 11 + 114 = **125
passed**; the optical test + the compile failure = **2 failed**. Every digit of the
owner's output is accounted for by the two defects above.

With A3 fixed, the screen file compiles and its **20** registrations return
(14 declarations, one of which sits inside a `for` over the six modules and expands to
6):

```
114 baseline  +  12 artwork  +  20 screen  =  146
```

All 32 new tests are retained. All 114 existing tests are untouched:
`git diff --stat` for this round shows changes to exactly 7 files, of which 2 are tests —
both new, both in `features/tools/`. No file under `test/core/`, `test/features/home/` or
`test/features/shell/` was modified.

---

## 5. Functional checks (item D)

### D1 — Home Diagnose card
Unchanged and correct. `home_screen.dart:53-54` maps the Diagnose card to
`context.pushNamed('diagnose')`, and `app_router.dart:155` registers name `diagnose` on
`AppRoutes.diagnose` → `NotAvailableScreen(title: 'Diagnose', …)`. It opens a truthful
unavailable destination, not a dead control and not a fake feature. This round did not
touch the Home feature at all.

### D2 — rights notes moved out of customer-facing UI
The owner's ruling superseded the `_ArtworkNote.text` provenance line that Batch 2 had
put at the foot of **every** module screen. That line is now deleted, along with the
private class.

A deletion alone would let the note drift back, so the absence is now **asserted**: the
per-module navigation test in `tools_screen_test.dart` reads every `Text` widget on the
screen and requires that no rendered copy contains "rights". The helper walks built
widgets rather than matching a fixed phrase, so re-wording the note on the documentation
side cannot silently reintroduce it.

The gate itself is preserved, in three documented places:

- `toolArtworkProvenance` in `tool_module.dart` — kept in code because it is a release
  gate and must not be lost as dead prose; its doc comment now states explicitly that it
  is internal and not UI copy, and a test asserts it still says "rights",
  "before public release" and "not rendered".
- `docs/final-design/tools-tiles/README.md` §"Outstanding gates" — now names the exact
  locations and records that the on-screen line was removed in this round.
- this report.

### D3 — six Tools routes and back navigation
Verified by inspection, and cross-checked mechanically for id → sub-path → route-constant
consistency:

| Module id | Sub-path | Full path | Route constant | |
|---|---|---|---|---|
| `calculators` | `calculators` | `/tools/calculators` | `toolCalculators` | OK |
| `part-identifier` | `part-identifier` | `/tools/part-identifier` | `toolPartIdentifier` | OK |
| `fabrication` | `fabrication-studio` | `/tools/fabrication-studio` | `toolFabrication` | OK |
| `cutting-optimizer` | `cutting-optimizer` | `/tools/cutting-optimizer` | `toolCuttingOptimizer` | OK |
| `materials` | `materials-library` | `/tools/materials-library` | `toolMaterials` | OK |
| `viewer3d` | `3d-viewer` | `/tools/3d-viewer` | `toolViewer3d` | OK |

The route name is always `tool-<id>` and the tile always calls
`context.pushNamed('tool-${module.id}')`, so the mapping cannot drift. All six are nested
under `/tools` inside the `ShellRoute`; the three-way back path (app-bar arrow
`tool-module-back`, inline `tool-module-back-button`, platform pop) falls through
`canPop() ? pop() : go(AppRoutes.tools)` so a cold-start deep link still lands on the
dashboard.

---

## 6. Preservation

| Requirement | State |
|---|---|
| Approved Home and Tools visual design | Preserved. No spacing, size, colour or type token was altered except removing the duplicate constant; the module screens' only visual change is the removal of the provenance line the owner ordered removed. |
| All 114 existing tests | Untouched — no file under `test/core/`, `test/features/home/`, `test/features/shell/` was modified. |
| All 32 new tests | Retained. Two corrected (the optical model, the rights-gate wording), the rest unmodified except for trailing commas. |
| No fake functionality | None added. Nothing renders a calculation, a result or a control that does nothing. |
| No artwork regeneration | None. The six WebP files are byte-identical to `b249509`. |
| No dependency / Gradle / Android change | None. `pubspec.yaml`, `analysis_options.yaml` and `android/` are untouched by this round. |
| No new batch or phase | None. Phase 02 not started. |
| No Flutter run in Arena | None. Analysis, tests and builds were not executed. |

### Files changed in this round (7)

```
app/lib/core/theme/app_spacing.dart                         token moved to AppSpacing
app/lib/features/tools/domain/tool_module.dart              provenance note re-documented
app/lib/features/tools/presentation/tool_module_screen.dart  provenance line removed
app/lib/features/tools/presentation/tools_screen.dart        3 const constructors
app/test/features/tools/tools_artwork_test.dart              optical model + commas
app/test/features/tools/tools_screen_test.dart               arity fix, commas, absence test
docs/final-design/tools-tiles/README.md                      gate locations recorded
```

---

## 7. Static verification performed here

I cannot run `flutter analyze`, so I substituted targeted source audits. Each one is
written to fail loudly and was re-run to zero after the corrections:

| Check | Before | After |
|---|---|---|
| Bracket/brace balance (string- and comment-aware lexer, stack-matched) | balance OK — **the check that missed A3** | 0 problems |
| `test`/`testWidgets`/`group` **argument arity** (leading string-literal count) | **1 defect at line 434** | 0 |
| `require_trailing_commas` (multi-line arg list, last token not a comma) | **24** | 0 |
| `prefer_const_constructors` (all args literal/static-const) | **3** | 0 |
| `Class.member` validity for every `App*.member` reference | **3 invalid** (`AppSpacing.toolTileGap`) | 0 |
| Duplicate token definitions | `toolTileGap` on two classes | 1 definition |

The arity check is the important addition: it is the first audit here that would have
caught A3 before the owner did.

---

## 8. What remains unverified, and the gates

**Nothing below has been executed. Treat all of it as untested until you run it.**

- `flutter analyze` — expect **0 issues**. If a `prefer_const_constructors` survives,
  it will be on a widget whose arguments I classified as literal but are not; the line
  number will be in the output.
- `flutter test` — expect **146**. If the count differs, tell me the number and whether
  it is a pass/fail split or a load failure; those have different causes (§4).
- The two artwork tests that decode real WebP need an engine with image support. If
  decoding fails, the message names the file.

**Open gates, unchanged by this round:**

| Gate | State |
|---|---|
| Asset rights review on all six files | **outstanding — blocks public release.** Visual approval ≠ rights clearance. |
| Owner device verification, 320dp and 412dp at 200% text | not performed |
| 1024px masters for Fabrication Tools and Materials Library | do not exist |
| 3D Viewer artwork is an illustration, not a model | recorded in copy; must stay so |
| `maxLines` removal changes shipped truncation behaviour | accepted deliberately, but worth a device look |

Owner command:

```
cd app && flutter pub get && flutter analyze && flutter test
```
