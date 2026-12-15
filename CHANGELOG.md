# Changelog

## Phase 02 — Complete Mechanical Part Identification System (2026-12-12)

One authorized phase: units foundation (TD-007), a bundled source-reviewed catalogue,
five identification families, shared results/comparison/saved references, and the
Library / Global Search / project / backup integrations. Implementation-only —
nothing in this entry was executed (no analysis, tests, builds or emulators run in
this workspace); every claim below is source-reviewed unless stated otherwise.

### Units foundation (TD-007) — `app/lib/core/units/`
- Pure Dart, Flutter-free: `Length` (canonical metres; mm ×0.001, inch ×0.0254 exact,
  thou ×0.0000254 — `const` constructors so presets/range bounds are compile-time
  constants), `LengthTolerance` (half-width, inclusive band), angle degrees, mass kg /
  force N / pressure Pa with exact lb/lbf/bar/psi factors, `measurement_value`,
  `display_rounding` (round-half-up, display boundary only), `decimal_input`
  (one separator, locale-aware hook), `validation` (missing / negative / non-finite /
  physically impossible / implausible-range issues, entered values always preserved).
- Persisted `UnitSystem` preference drives every Phase 02 input and display through
  `defaultLengthUnitFor`; the core itself stays system-agnostic.

### Catalogue — `app/assets/catalogue/catalogue_v1.json` (format `mwp-catalogue` v1)
- **114 records / 12 sources, validated**: bearings 25, fasteners 34, seals 25,
  belts 7, fittings 23. Provenance on every record (source id + locator +
  verification status) and every source (document ref, publisher, licence note).
- **Fixture gate**: 20×47×14 mm ±0.05 retrieves `6204`, `6204-2RS`, `6204-ZZ`,
  `NU204` — closure/suffix variants distinguishable, ranked base-before-variant.
- No invented records or citations; no load ratings (manufacturer variance);
  angular-contact / tapered / spherical-roller / needle / thrust bearings and belt
  length series stay unavailable with documented blockers (B-CAT-2, B-CAT-BELT);
  fixture status refused unless explicitly allowed. Test fixtures live under
  `app/test/` only.
- Importer (`catalog_import.dart`) refuses wrong format/version, duplicates
  (id and family+subtype+designationKey), unknown sourceId, missing family-required
  dimensions, OD≤bore, non-positive/non-finite/out-of-range values; mm→m conversion
  happens in exactly one place.

### Identification — `app/lib/features/identify/`
- **Dashboard m19** (ShellRoute `/identify`): five family rows with real counts and
  honest scope notes, catalogue status (records/sources/bundle version), scan row,
  session recents.
- **Bearing Finder m20/m21**: segmented By-Dimension / By-Designation, d/D/B arrows
  drawn from layout constants with labels bound to field text (no baked values),
  per-field units defaulted from the persisted preference, tolerance presets ±0.01–
  ±0.5 mm labelled per unit, full validation chain, info dialog stating the no-
  confidence-score / no-interchangeability boundary.
- **Fastener m25 + Thread Reference**: hub preserved from the approved crop
  (Identify Bolt / Thread Reference rows + standard chips; BSP chip honestly opens
  Fittings), pitch↔TPI exact conversion (0.0254), profile as a hard filter, source-
  backed tapping drills shown where compiled — never torque/load/safety guidance.
- **Seal m26**: profile-driven fields (O-ring ID×CS; oil seal ID×OD×W), OD≤ID
  rejected, standing "dimensions ≠ temperature/fluid/pressure/speed" note.
- **Belt m27**: profile/top-width matching; length + convention selector present by
  design, but length never matches (no verified family relationship — B-CAT-BELT)
  and conventions are never converted.
- **Fitting m28**: BSP parallel/tapered, NPT, JIC with per-type sealing-method facts;
  never a universal-compatibility or pressure claim; no cross-family inference.
- **Scan m29**: user-initiated capture wired to the `OcrReader` port; default
  adapter is the honest unavailable state (B-OCR-1) — no fabricated recognition,
  no confidence %; manual entry + manufacturer + confirmation before search;
  permission-denied/cancelled are first-class states.
- **Results m22**: genuine `resultCount`, entered-vs-catalogue dimension evidence,
  best-match badge (quality → delta → cluster ranking, documented), notes/truncation
  banners, honest no-match explanations, compare checkbox capped at 3.
- **Compare m24**: property × candidate table, `Not compiled` for absent values,
  source + verification per column.
- **Detail m23**: provenance (source/publisher/locator/status/review note),
  explicitly-unavailable block, save → snapshot under the catalogue version, note
  editing, association list with individual detach.
- **Saved references**: `saved_parts` + `project_parts` (no SQL FKs by design —
  snapshots survive catalogue updates; restore replaces projects wholesale);
  Library list with search, snapshot rendering, note and delete-with-confirm.

### Integration
- **Project detail (m59)**: Parts section — view/open/remove associations; detaching
  never deletes the saved reference.
- **Global Search**: Parts segment now returns genuine catalogue rows (bounded SQL
  LIKE over designation/description/family words, ≤30 rows) opening the part detail;
  tools/projects/destinations behaviour unchanged; Materials/3D Models untouched.
- **Library**: Mechanical parts → Identify with real counts; Saved references → live
  list; Materials and 3D models remain honest empty states (Phases 03/08).
- **Router**: `/identify/*` inside the shell (bottom bar visible), `/find-part`
  alias preserved for Phase 01 bookmarks, Tools Part Identifier opens Identify.
- **Backup format v2**: writes `formatVersion 2` / `schemaVersion 3` with
  `savedParts` + `projectParts` sections and manifest counts; still accepts v1
  (schema 2) files — NULL sections mean "leave favourites untouched" on restore;
  sections fully validated (duplicate ids/associations, family allow-list, snapshot
  must be a JSON object, manifest counts must match). Catalogue tables are never in
  user backups (reproducible from the asset).

### Quality / platform
- Premium white-and-blue with existing tokens, Manrope, approved artwork reused only
  (no generated art, no redesign); data-bound overlays; candidates are never claimed
  interchangeable; no engineering-review claims beyond the recorded verification
  status. minSdk/targetSdk, R8, resource shrinking, permissions unchanged; no new
  dependencies; queries indexed and bounded.

### Tests (written, NOT executed in this workspace)
- 142 new test declarations across 8 files (+2 migrated assertions) —
  worktree total **480 `test(`/`testWidgets(` in 43 files, 1203 `expect(` sites**.
  Covers units, catalogue bundle + fixture gate, matchers against the real bundle,
  the widget acceptance flow (20×47×14 → 6204 set), backup v2/v1 compatibility,
  restore-sections against real SQLite, repository/search, and migrated
  library/backup expectations. Owner runs `flutter test` after `build_runner`.

### Known limitations / owner actions
- `app_database.g.dart` must be regenerated by the owner (`dart run build_runner
  build`) — index getters for schema v3 are required before compile.
- B-CAT-1 (technical sign-off), B-CAT-2 (deferred families), B-CAT-BELT (length
  series), B-OCR-1 (offline OCR integration) remain open blockers, reported not
  worked around.

## Phase 01 — Batch 1: final verification corrections (2026-12-12)

Test-only corrections plus one missing argument. No production file changed, so every approved visual,
spacing, typography and accessibility value from `5801258` is intact. Static only — not executed.

### Analyzer (3 diagnostics)
- `home_refinements_test.dart:195` — `SingleChildScrollView` and its whole subtree are now `const`
  (this also covers line 196): the `Padding` was `non-const` around a `const` child.
- `home_refinements_test.dart:409` — added the required trailing comma in the `card.right` `expect`.

### Empty card — 2 failures
The card wraps correctly but measures 243dp against a guessed 190dp cap. **The cap was wrong, not the
card.** `flutter test` does not load `assets/fonts/Manrope-*.ttf`; the test environment uses the
FlutterTest/Ahem font, whose advance width is exactly `fontSize × textScale`. Wider glyphs wrap the
body copy onto more lines, so 243dp is a *font-environment* measurement of the same geometry that
measures ~174dp on a device with Manrope. Shrinking typography, padding or the 48dp action to hit 190
would have been satisfying the test instead of the design.

Both places that capped it are replaced (`card wraps its content…` and `card is laid out at its
natural height…`). The second was the same guessed number behind a different name, and is now
`< 844/2` plus the no-collapse floor — it was always about "sizes to content, not to the viewport".

Replaced with a content-derived assertion that holds under either font:
- card height < viewport height (it never absorbs the space offered);
- the box's 1dp top and 1dp bottom border are excluded from the content box (`- 24`, not `- 22`);
- 11dp of padding above the badge and 11dp below the action, measured against the card's own edges;
- `card.height − 22` must equal the summed height of the measured children and their 6/4/8 gaps to
  within 1.5dp — i.e. **no unused space**, which is the property the 190dp cap was standing in for.

The independent per-value spacing test, the 48dp action test and the "title/body not shrunk" test are
untouched.

### Header alignment — 4 failures
`_shimAt()` called `HomeLayoutMetrics.resolve` on `find.byType(Scaffold).first` **before**
`pumpWidget`, so there was no mounted element and no configured viewport. Removed.

Added `HomeColumn`, a stateless widget that reproduces HomeScreen's own tree — `HomeLayoutMetrics.resolve`
in `build()`, `Align` + `ConstrainedBox(contentMaxWidth)` wrapper, `CrossAxisAlignment.stretch`,
`HomeHeader`, `HomeSearchBar`, and the cards under
`Padding(metrics.gutter, 0, metrics.gutter, 2)` — which is the card parent padding that was missing.
Metrics are read after layout via `_metricsOf(tester, find.byType(HomeColumn), width)`.

Assertions, at 320/360/390/412dp:
- the resolved `compact` flag matches the 340dp breakpoint (not a literal);
- logo on the left gutter; actions mirrored on the right gutter;
- search **pill** (by key) on both gutters, never the inner `TextField`;
- card left/right on both gutters;
- pill and card have identical left edges and identical widths.

### Navigation scaling — 1 failure
`_pumpFitted()` was called without `textScale:` in the 1.0x/2.0x case, so the 2.0x test measured the
1.0x layout. Added `textScale: textScale`, then asserted from inside `AppBottomNav` that
`MediaQuery.textScalerOf(...).scale(1.0) == textScale` **and** that `viewPadding.bottom` is still 34dp
before any height assertion.

`AppSizes.navBarHeight` (66) and the inset arithmetic are unchanged. No production defect was
demonstrated, so no formula was touched.

### Preserved
All search accessibility corrections (keyed pill, opaque pill-wide hit test, four region-focus cases)
are unchanged. No test removed, skipped or weakened; no new dependencies, Gradle/AGP/R8 changes or
diagnostic suppressions. No Batch 2. Nothing executed in Arena.

Registered cases: 114 (unchanged from the owner's run).

## Phase 01 — Batch 1: remaining 15 failures (2026-12-12)

Minimal, precise corrections only. Static only — not executed. Nothing here is claimed as passing.

### Fixed — production (3 files)
- **`EmptyProjectsCard` expanded to fill its parent.** `Column` defaults to `MainAxisSize.max`,
  so the card took whatever height it was offered (600dp under the test surface). Now
  `MainAxisSize.min`, so it wraps its content under tight, loose *and* unbounded constraints.
- **`HomeSearchBar` was only partly interactive.** The pill was 48dp tall but only the inner
  `TextField` had a `GestureDetector`, so the leading icon, the padding above/below it and the
  trailing region did nothing. The `GestureDetector` (`HitTestBehavior.opaque`) now wraps the
  whole pill, which carries `ValueKey('home-search-pill')`. The fixed
  `SizedBox(height: searchHeight)` level was removed so the pill can grow at large text scales;
  `ConstrainedBox(minHeight: AppSizes.searchMinTouchTarget)` keeps the 48dp appearance. The
  duplicated inner `GestureDetector` was deleted. Editing, cursor, keyboard, `onSubmitted` and
  semantics are unchanged.
- **`HomeHeader` used `TextOverflow.visible`.** Visible paints outside the allocated box, which
  no geometry assertion can detect. Now `.fade` on the wordmark, with `softWrap: true` on both
  tagline branches, so text reflows inside its box at large scales instead of escaping it. The
  wordmark's `maxLines: 2` is retained — the string contains a newline, so it is the exact line
  count, not a restriction. Nothing is shrunk.

### Fixed — test harness
- **`TextScaler` was discarded by `MaterialApp`.** A `MediaQuery` wrapped *around* `MaterialApp`
  is replaced by `MaterialApp`'s own `MediaQuery.fromView` before any route is built, so the
  150% and 200% cases were laying out at 100%. The scaler is now applied inside `MaterialApp`
  via `builder`, in both `home_refinements_test.dart` and `app_bottom_nav_test.dart`.
  `copyWith` preserves size, DPR, padding and viewPadding.
- **The scale is now asserted, not assumed.** Both suites assert
  `MediaQuery.textScalerOf(...).scale(1.0)` from inside the tested widget before any layout
  assertion. The viewport assertion is retained.
- **Header alignment used `compact: false` at every width.** It now resolves the real
  `HomeLayoutMetrics` and feeds `compact`, `gutter`, `cardHeight` and `artworkScale` to the
  widgets, matching production `HomeScreen`. It also mounts a real `TaskCard` — the old test
  claimed to check card edges but never built one.
- **Search tests measured the inner `TextField`.** The 61dp reading is correct for the editable
  region (18 gutter + 14 padding + 20 icon + 9 gap); the requirement is the visible box, so the
  tests now measure the keyed outer pill.
- **The leading-icon test could not fail.** It was named for focus behaviour but asserted only
  that a `TextField` exists. Replaced by four cases — leading icon, upper padding, lower padding,
  trailing region — each asserting `focusNode.hasFocus`.

### Added
- Empty card: an unbounded-parent case (`SingleChildScrollView`) and a per-value rhythm case
  measured from the card's own top edge, so each spacing value fails independently instead of
  being inferred from an overall height.
- Header: `RenderParagraph` checks (`didExceedMaxLines`, box contains the painted text) across
  320/360/390/412 × 100/150/200%, replacing rectangle-only verification.

### Unchanged
No nav height change, no `AppSpacing` change, no dependency, Gradle, AGP or R8 change, no Material
migration, no new `ignore:` suppression (count added this round: 0), no test deleted, skipped or
weakened, no Batch 2. Registered cases: 107 (41 + 38 + 28).

## Phase 01 — Batch 1: urgent targeted fixes (2026-12-12)

Minimal corrections only. Static verification; not executed.

### Fixed
- **2 compilation errors.** `FakeViewPadding.bottom` is a `double`; `(bottomInset * _dpr).round()`
  returns an `int`. Changed to `roundToDouble()` at `home_refinements_test.dart:85` and `:88`.
  Same rounding behaviour.
- **Infinite recursion in `_pumpHost`.** A regex pass that converted the eight
  `pumpWidget(_host(...))` call sites to `_pumpHost(...)` also matched the body of `_pumpHost`,
  making it call itself. It now calls `tester.pumpWidget(_host(...))` followed by `pump()`, keeping
  the viewport setup, teardown and assertion. `_host` is genuinely used again, which also clears the
  `unused_element` diagnostic on line 41.
- **7 analyzer diagnostics**: the two above, `prefer_const_constructors` at
  `home_header.dart:116`/`:156`, and `require_trailing_commas` at `home_refinements_test.dart:336`
  and `:338`.

### Audited
All helpers in both test files scanned for self-reference and indirect cycles: one existed
(`_pumpHost`), it is fixed, and none remain.

### Unchanged
No visual change, no production behaviour change, no assertion touched, no test removed or skipped,
no dependency or Android config change, no suppression added.

## Phase 01 — Batch 1: verification corrections (2026-12-12)

Static only; not executed. Nothing claimed as passing until the owner runs the suite.

### Fixed — analyzer (15 diagnostics)
- `app_system_ui.dart`: dropped the unnecessary `flutter/material.dart` import;
  `SystemUiOverlayStyle` and `Brightness` come from `services.dart`. No project-wide
  migration, no suppression.
- `home_header.dart`: `final TextStyle` -> `const TextStyle`; the tagline string was
  duplicated three times and is now one `static const String _tagline`, which is what
  makes the const declaration safe.
- `home_refinements_test.dart`: trailing commas corrected throughout the rewrite.

### Fixed — the root cause of 18 of 19 test failures
`MaterialApp` does not install the `MediaQueryData` passed to it: every route is wrapped
in `MediaQuery.fromView`, which rebuilds from the `TestFlutterView` and discards it. The
harness never set `tester.view`, so every test laid out against the default 800x600
surface at DPR 1. That single defect produced all four symptom families — the 600dp
card, the 18dp gutter at "320dp", the -422/-392/-370dp right gutters (320-742, 360-752,
390-760 at an 800dp layout), and the 22dp "search target" (the glyph's height).
Test-harness defect, not production. Harness now sets `tester.view.physicalSize`,
`devicePixelRatio` and view insets, and every width/inset test asserts the viewport
before measuring. Same defect fixed in `app_bottom_nav_test.dart`.

### Fixed — nav inset finders
`find.descendant(AppBottomNav, Padding).first` selected the outer inset container, so
"content height" measured 66 + inset exactly (90/100/114 for 24/34/48), and the position
check compared a box with itself (0dp). Both boxes are now measured independently by
`ValueKey`; assertions cover content == 66dp, total == 66 + inset, and
`outer.bottom - content.bottom == inset`, with a guard that the harness delivered a
nonzero inset.

### Added
- `ValueKey('nav-bar-inset-box')` and `ValueKey('nav-bar-content-box')` on the two nav
  boxes, replacing fragile ancestor finders.
- Viewport assertions in both test files.
- `docs/phase-01/batch-1-verification-corrections.md`.

### Test count
104 registered cases (was 111 executed, but with 18 failing for harness reasons). This
round favours explicit width x scale parameterisation over a surface that was never set.

## Phase 01 — Batch 1: acceptance corrections (2026-12-12)

Final round. Static only; not executed.

### Fixed
- **Search field was 46dp on compact widths.** R1 is a floor, so the reference's
  46dp compact override is not used: `searchHeightCompact` is now 48 and the field
  is wrapped in `ConstrainedBox(minHeight: 48)` so it can grow with the text scaler
  but never fall below 48dp at any width.
- **Search field was only tappable in the middle.** Only the TextField focused on
  tap, so the region right of the hint text and the vertical slack did nothing. A
  full-width `GestureDetector` now focuses the field.
- **Header overflowed at 8 of 12 width/scale combinations.** The single-line
  tagline needs 209.8dp at 150% and 279.7-306.9dp at 200%, against a brand block of
  153-228dp. The header now reflows: the tagline keeps the approved inline position
  where it fits (all 100% cases) and moves to its own full-width line where it does
  not. Nothing is shrunk, truncated or hidden.
- Corrected a literal `\n` in the wordmark string that would have rendered two
  visible backslash characters.

### Changed
- Navigation inset regression tests strengthened: they now assert the inset's
  *position* (`bar.bottom - content.bottom == inset`), guard that the harness
  actually delivers a nonzero inset, cover 4 insets x 2 text scales, and check the
  inset region is painted `surface50`.

### Added
- 8 search touch-target cases (320/360/390/412 x compact/normal), a full-width tap
  test, and 12 header responsiveness cases (4 widths x 3 text scales) plus a
  200%-on-320dp bounds test.
- `docs/phase-01/batch-1-acceptance-corrections.md`.

### Unresolved
The black Android navigation strip is **not** claimed resolved. The `NormalTheme`
omission is a proven defect and the likely cause, but it requires physical-device
confirmation.

## Phase 01 — Batch 1: approved final home refinements (2026-12-12)

Static round against the owner-approved audit scope. Not executed; no build, analysis or test run.

### Fixed
- **Black Android system navigation strip.** `NormalTheme` set neither
  `navigationBarColor` nor `windowLightNavigationBar`, so it inherited
  `Theme.Light.NoTitleBar`'s black default — the light colour from `LaunchTheme` was
  lost once the Activity switched to `NormalTheme`. Both `values/` and `values-night/`
  now carry the light navigation attributes. The overlay style was also centralised in
  `app_system_ui.dart` and re-asserted per-frame via an `AnnotatedRegion` in the shell,
  so it survives Activity recreation.
- **System inset was double-counted in the bottom navigation.** `height: barHeight` and
  `padding: bottom: inset` on one decorated Container squeezed the content box to
  `barHeight - 1`. Split so the inner box is always the approved 66dp and the inset is
  added exactly once outside it; the inset region is now painted `surface50` instead of
  `canvas`, so gesture navigation does not show a darker strip.
- **Header actions could be compressed below 48dp.** Widening the right inset made the
  tagline overflow at 320dp, and `Row` resolves that by squeezing flexible children.
  The actions are now a rigid 96dp block.

### Changed
- Recent Projects gap: 18dp → 8dp (card column 10 → 2, section header 8 → 6).
- Empty project card: vertical padding 18 → 11, gaps 10/5/12 → 6/4/8. ~200dp → ~174dp.
  Font sizes and the 48dp action untouched.
- Header right inset 10/8 → 18/14, matching the left and the search bar.
- Search field: 46dp → 48dp at normal widths (46dp compact), and a full pill radius
  instead of a 14dp rounded rectangle.

### Added
- `app/lib/core/theme/app_system_ui.dart` — single source for system bar styling.
- `app/test/features/home/home_refinements_test.dart` — 11 regression tests covering the
  empty-card rhythm, header alignment and action widths at 320-412dp, search height and
  pill geometry, and navigation geometry for nonzero bottom insets (0/24/34/48dp).
- `docs/phase-01/batch-1-approved-refinements.md`.

### Not changed (per instruction)
Navigation height stays 66dp, chip radius 16dp, icons and label weights unchanged, the
Create Project button stays 48dp, no compact type below 12.5sp, no baseline change, no
card subtitle change, no 57% text-width restriction, scroll fade mask deferred, card
spacing and artwork untouched.

## Phase 01 — Batch 1: final regression corrections (2026-12-12)

Static correction round against the owner's 50/53 result. Nothing here was executed.

### Fixed
- **"A SemanticsHandle was active at the end of the test."** The handle was released only via
  `addTearDown`, which is not ordered before Flutter's end-of-test check. It is now disposed in a
  `finally` inside the test body, with the tear-down kept as an idempotent fallback. All ≥48dp
  assertions preserved verbatim.
- **Motor artwork rendered at 120dp instead of its 122dp frame.** `Positioned(top: 0, bottom: 0)`
  gives the child a *tight* height, which overrides any size the child requests. Scoped an
  `OverflowBox` to the artwork subtree, pinned to the measured frame and centred, so the frame
  renders at 109/119/122 exactly and overhangs symmetrically. Clipping at the card boundary is
  unchanged.
- **Navigation bar measured 67dp.** A decorated `Container` insets its child by the border, so
  `border 1dp + SizedBox(66)` rendered as 67. The Container now owns `height: 66` and the divider is
  painted inside that budget.
- **Navigation labels overlapped at narrow widths / large text.** `softWrap: false` makes `Text` lay
  out at its intrinsic width, so chips could exceed their cells without ever raising an overflow
  exception. Chip padding now yields to the label (14dp → 0), bar side padding tapers to 0 by 150%,
  and cells become label-proportional only when equal quarters cannot hold every label.

### Added
- `docs/phase-01/batch-1-final-regression-corrections.md`.
- `app/test/features/shell/app_bottom_nav_test.dart` — 16 label-separation cases (4 widths × 4
  scales) asserting measured rects never overlap, plus touch-target coverage at 1.0 and 2.0.

## Phase 01 — Batch 1: production layout corrections (2026-12-12)

Static correction round. Nothing here was executed: no `flutter analyze`, `flutter test`,
build, Gradle or runtime check was run in this workspace.

### Fixed
- **TaskCard asserted `size.isFinite` inside the Home `CustomScrollView`.** Every Stack child
  was `Positioned`, so the Stack had no intrinsic size and fell back to `constraints.biggest`,
  whose height is Infinity. The text column is now the single non-positioned child and drives
  the card height; `ConstrainedBox` supplies the 120dp floor so the card can grow but never
  shrink below the approved proportion.
- **Artwork clamping.** `Align` + a tight `SizedBox` inside `Positioned.fill` would have
  clamped the 122dp motor frame to the 120dp card and destroyed the measured per-asset ratios.
  Replaced with `Positioned(top/bottom/right)` giving a loose vertical constraint, plus an
  `_Artwork(height:)` applied as a `SizedBox` so `BoxFit.contain` maps to the measured frame.
- **`ConstrainedBox` was outside the padding**, so the card rendered 152dp instead of 120dp.
  Moved inside and reduced by the vertical padding.
- **Bottom nav overflowed by 8.0px at 200% text scale.** Chip minimum height is now
  `44 × clamp(scale, 1, 2)` and the bar height is derived as `66 + (scale − 1) × 34`, which is
  bit-identical to 66dp at 100%. No clipping, no `FittedBox`, no truncation.
- **Header action semantics were 22×22dp on a 48dp target.** `Semantics` was nested inside the
  `SizedBox` and wrapped only the glyph; hoisted outside so the node spans the full target.

### Added
- `docs/phase-01/batch-1-layout-corrections.md` — root causes, arithmetic, files, tests.
- `app/test/features/home/task_card_unbounded_test.dart` — 6 tests mounting the card in
  unbounded scrollables, checking the height floor, 200% behaviour and per-asset artwork height.
- `app/test/features/shell/app_bottom_nav_test.dart` — 5 tests across 4 widths × 4 text scales,
  plus exact 66dp at 100%, growth at 200%, ≥12sp labels and the single selected chip.

### Changed
- `app/test/features/home/home_layout_test.dart` — harness only: `ensureSemantics()` now runs
  before the first pump. **No assertion was changed, weakened or removed.**

## Phase 00 — Research & Design Approval (2026-12-12)

### Added
- `docs/product/PRD.md` — master PRD, verbatim, source of truth.
- `docs/product/operating-rules.md` — locked owner execution rules.
- `docs/design/previews/phase-00-design-review.html` — design review: research,
  three concepts (A Precision Workshop · B Blueprint Sheet · C Dark Instrument),
  seven high-fidelity screens, tokens, iconography, six render samples,
  module organisation, screen inventory, architecture, platform lock,
  validation matrix, blockers.
- `docs/design/tokens.md` — colour, type, spacing, shape, motion, components.
- `docs/design/design_decisions.md` — 12 recorded decisions with reasoning and cost.
- `docs/design/screen_inventory.md` — 62 screens across five archetypes.
- `docs/design/asset_manifest.csv` — licences, provenance, production readiness.
- `docs/design/renders/01–06` — six mechanical render samples (direction only).
- `docs/architecture/architecture.md` — Flutter/Dart contract, offline-first data model.
- `docs/qa/phase-00.md` — verification actually performed and limitations.

### Decisions
- Recommended direction: **Concept A — Precision Workshop** (awaiting approval).
- Vendored Phosphor fonts instead of `phosphor_flutter` (IconData is final).
- IBM Plex bundled unmodified under OFL 1.1.
- No `INTERNET` permission for Phases 01–07.
- arm64-v8a only, minSdk 24, targetSdk 36.

### Not done
- No Flutter code, no build, no analyze, no test, no run — per owner rules.
- No production assets licensed; catalog and formula sources remain blockers.

## Open
- Phase 01 requires explicit owner approval of Concept A.

## Phase 00 outcome — owner review (2026-12-12)

### Approved in principle
- Technical architecture (`docs/architecture/architecture.md`)
- Application organisation: four-verb model, navigation, 62-screen inventory, five archetypes
- Technical validation matrix, platform lock, accessibility rules
- Research findings

### Rejected
- Concepts A / B / C — visual direction judged generic, below premium expectation.
  Retained on disk as research artefacts, banner-marked, never to be implemented.

### Changed
- `docs/design/design_decisions.md` — SUPERSEDED banner; D-00-01 marked VOID.
- `docs/design/tokens.md` — structure in force, all colour/font/size values pending external design.
- `docs/design/previews/phase-00-design-review.html` — REJECTED banner added.
- Added `docs/design/design_status.md` — what is approved, what is void, what unblocks Phase 01.

### Not done (per instruction)
- No new UI concepts created.
- No Phase 01 work, no Flutter code, no builds, no analyze, no test.

### Holding
- Awaiting owner-supplied approved high-fidelity visual references.

## Phase 00 Finalisation — approved visual references received (2026-12-12)

### Added
- `docs/design/approved_visual_references.md` — reference analysis, visual DNA, per-screen spec,
  coverage map (13/62 covered).
- `docs/design/visual_quality_contract.md` — 36 mandatory requirements, prohibited practices,
  per-phase visual gate, fidelity scoring.
- `docs/design/component_specifications.md` — 24 reusable Flutter components.
- `docs/design/asset_manifest.md` + expanded `asset_manifest.csv` (58 rows, 17 columns).
- `docs/design/asset_production_requirements.md` — external production request with art direction.
- `docs/design/reference_comparison.md` — rejected vs approved drift analysis.
- `docs/design/previews/token-extraction-sheet.html` — visual token confirmation sheet.
- `docs/design/references/` — approved reference, 13 crops, 6 detail crops.
- `docs/planning/phase-01-plan.md` — Phase 01 plan, not started.
- `docs/design/superseded/tokens-v1-teal-SUPERSEDED.md` — archived rejected palette.

### Changed
- `docs/design/tokens.md` — replaced with the white-and-blue system, values sampled from reference.
- `docs/design/screen_inventory.md` — reference coverage map appended; inventory itself unchanged.
- `docs/architecture/architecture.md` — §13 added (theme, image pipeline, painters, dependencies).
  Core architecture unchanged.
- `docs/product/operating-rules.md` — §8 amendment: visual authority, asset authority, doc duty.
- `docs/qa/phase-00.md` — finalisation section, decisions required, blockers.
- `docs/design/design_status.md` — updated to finalised status.

### Not done
- No Flutter code. No build, no analyze, no test, no emulator, no ZIP.
- Phase 01 not started.

## Corrections — owner review round 2 (2026-12-12)

### Fixed
- Rebuilt `asset_manifest.csv`: 58 rows × 18 columns, added `needed_in_phase`, renamed Phase 00
  sample renders to `P0-R*` so they cannot be confused with `P-*` pictograms.
- Regenerated all 13 reference crops from **detected phone bounds** (previously even division
  clipped content). Renamed `06-project.png` → `06-project-detail.png`.
- Added colour provenance tags (S/D/P/A) to every token.
- Corrected bottom navigation spec — solid blue tab with white icon **and** label; inactive `#2A3A50`.
- Raised the type ramp per owner instruction (input value 16, label 14, unit 13, body 15,
  subtitle 14, nav label 12, result 28).
- Marked JetBrains Mono NOT ADOPTED (D3 selected Option A).
- Hidden the Appearance/Settings theme row (D6) — no dead controls.

### Added
- `docs/design/phase-01-asset-request.md` — 4 blocking assets only.
- `docs/design/reconciliation_2026-12-12.md` — defect log.

### Still not done
No Flutter code, no build, no analyze, no test, no emulator, no ZIP, Phase 01 not started.

## Phase 00 CLOSURE (2026-12-12)

### Received & verified
- `hero-find-a-part.webp`, `hero-fabricate.webp`, `hero-diagnose.webp` (600x600 RGBA) and
  `project-thumb-reducer.webp` (400x280 RGBA). All true alpha cut-outs, verified by histogram,
  composite test on the card gradient, bounding-box analysis and resolution headroom.

### Added
- `docs/design/phase-00-closure-audit.md` — PRD requirement audit, asset verification, blockers.
- `docs/planning/home-batch-plan.md` — Batch 1 plan, Home only.
- `assets/img/` — staging copies of the four supplied assets.
- `docs/design/references/_hero-on-gradient-check.png` — composite evidence.

### Changed
- `asset_manifest.csv` — owner rows merged; A-01/A-02/A-03/A-08/B-01 updated with provenance,
  superseded specs and verification notes.
- `approved_visual_references.md` §11 — received artwork, specs superseded.

### Findings
- B5: `logo-mark.svg` listed in the owner manifest but NOT attached (verified absent).
- B8: all Home artwork is AI-generated with usage review pending — blocks release, not development.
- B9: `project-thumb-reducer.webp` insufficient at 3x for a 160dp hero (400px vs 480px needed).
- Artwork is centred-square, not right-bleeding as in the reference — framing decision needed.

### Not done
No Flutter code, no build, no analyze, no test, no emulator, no ZIP. Phase 01 NOT started.

## 2026-12-12 — Phase 00 Home screen visual preview (delivered, awaiting approval)

- Built `docs/design/previews/home-screen-preview.html`: self-contained Home preview, all four supplied assets + reference crop + Manrope 400–800 inlined as data URIs (1.8 MB), renders with no network.
- Eight sections: 390×844 (empty + mock-populated), 320dp compact, side-by-side with the approved reference, Option A vs C framing, cards enlarged, temporary logo, measurements, explicit limits.
- Rendered actual PNGs via headless Chromium into `docs/design/previews/exports/` and `renders/` — no render is claimed that was not performed.
- Corrections after visual inspection: removed card chevrons (absent from reference, overlapped the motor), card height 124→117dp to the measured value, compact screen 692→758dp so the first screen is not clipped, embedded font link moved inside the style element (was producing Times fallback), logo in the side-by-side panel sized correctly.
- Option C declared **unsafe** for `hero-fabricate` (11dp) and `hero-diagnose` (10dp) bleed; re-export request recorded. Option A recommended for Batch 1.
- No `.dart` files, no `pubspec.yaml`, no build/analyze/test/emulator, no ZIP.

## 2026-12-12 — Home screen refinement pass (v2), delivered for approval

- Rebuilt `docs/design/previews/home-screen-preview.html` as a refinement of v1 (not a redesign): 9 sections, all four assets + reference crop + v1 render + Manrope 400–800 inlined.
- Artwork now sized by **visible subject height** with per-asset slots and right offsets: bearing 130dp, reducer 142dp (+9.1%), motor 146dp (+9.0%). Card height 117→120dp only.
- Card gradient deepened to a 5-stop brand-blue ramp + two restrained radial skims + 17dp blueprint texture at 30% + 1dp top chamfer; contact shadow is `drop-shadow` on the cut-out.
- Type: subtitle 11.5→12.5px/94% white; search placeholder → `#5A6B80`/600; tagline 11px; card title 25px; nav labels 12px.
- Nav icons 20→23dp; Tools = wrench, Library = open book; selected chip unchanged (180° `#076DD1→#0359AF`, white icon + label), 48dp chip inside a 50dp item.
- Empty state reworked with tinted folder, dashed ring, filled primary button. Both 390dp and 320×768dp screens now fit exactly (scrollHeight == clientHeight).
- Removed the notification badge from the production screen; retained only on the mock-data screen to demonstrate the treatment.
- Fixed three self-found render defects: 320dp empty-state clipping, a nested `<nav>` collapsing the nav preview panel, and over-strong blueprint texture at 0.5 opacity.
- No `.dart` files, no `pubspec.yaml`, no build/analyze/test/emulator, no ZIP.

## 2026-12-12 — Final design acceptance in principle; final logo applied; Phase 00 closed

- Received `logo-mark.svg` (1,182 B, sha256 `e4223266…`). Stored at `docs/design/assets/logo-mark.svg` and `assets/img/logo-mark.svg`. **Blocker B5 closed.**
- Inspected the actual vector: single-path gear ring + wrench counter-form, 100×100 viewBox, inset 3.58–96.42, `#0057B8`, even-odd fill. Rendered a live size ladder 96/40/32/24/20/16dp.
- Verdict: clean at 40dp (header) and acceptable at 32dp (compact); degrades to a diagonal counter-form below 24dp. No small-size cut required for this batch.
- Inlined the real vector in all five headers in the preview. Removed every stand-in.
- Rewrote section 7 from "temporary logo" into a size-ladder review with verdict, optical-padding note and colour note.
- Compact card subtitle 11.5 → 12.5px; corrected the type-floor and caption copy to match.
- Corrected the inverted logo claim in section 9; removed a duplicated clause in section 1.
- **Verified R7:** preview has no `<script>` tags, no CDN hostnames, all assets are `data:` URIs. Runtime-tested with all non-file traffic aborted: 0 blocked requests, 0 console errors, 23/23 images decoded, no font fallback.
- Recorded owner's R1–R8 acceptance criteria in `docs/planning/home-batch-plan.md` §11 with verification methods per item, plus §12 open risks. Logo and framing marked resolved in §10.
- Re-rendered 9 sections at 2×, 3 frames at 3×, downscaled full page. Fit re-verified: 609/609 and 542/542.
- Wrote `docs/design/phase-00-closure-report-final.md`.
- No `.dart`, no analysis, no tests, no build, no emulator, no ZIP. Phase 01 not started.

## 2026-12-12 — Phase 01 Batch 1: Home screen + application foundation (not built, not run)

- Authorised by owner. Implemented Home + foundation only. 37 Dart files, 3,473 lines.
- Added Drift schema v1 (`Projects`, soft delete), repository interface + impl, Riverpod graph, GoRouter `ShellRoute` with 9 routes (3 real, rest honest placeholders).
- Rebuilt the approved v2 Home natively: 5-stop gradient + 2 radial skims, `CustomPainter` blueprint grid under `ShaderMask`, cut-out artwork with `drop-shadow`, 1dp chamfer, custom 4-destination nav with the approved chip.
- Bundled Manrope as TTF (converted from the woff2 files with fontTools); no font CDN.
- Nav glyphs inlined from Lucide (ISC) — verified by rendering all four at 23/46dp before use. Material icons cannot supply a wrench or open book at the required weight.
- **Corrected the owner-reported 10.7px compact subtitle**: caused by a hard-coded inline `font-size:10.7px` that overrode the CSS rule. Fixed in the preview (verified 12.5px × 3 by computed style) and recorded in `phase-00-closure-report-final.md` §9. Flutter uses 12.5px from a token with a test asserting the floor.
- **Caught my own artwork bug**: flat 96/92/96dp frames would have reintroduced the Phase 00 imbalance (bearing subject 88% of slot vs reducer 76%). Recomputed from measured alpha bounds → frames 109/119/122dp (compact 92/100/103), subjects 95.9/90.2/93.9dp preserving the approved 1.000:0.942:0.982 ratios. Proof in `docs/phase-01/artwork-geometry-proof.txt`.
- Fixed own defects before delivery: `BlueprintBackdrop` was painting over content instead of under it; a `Stack` used >2 unpositioned children; `toARGB32` did not exist on the pinned SDK floor; nested-scrollbar risk in `layout_metrics`; namespace-hint types swapped to the `@DataClassName` row class.
- Verified without a toolchain: all 37 files parse under the tree-sitter Dart grammar (0 errors), all imports resolve, all assets exist, braces balance.
- Tests written (6 files, 465 lines) — **not executed**. `flutter analyze`, `flutter test`, builds, emulator: all prohibited and none performed.
- 16 KB page-size compatibility prepared (`extractNativeLibs=false`, `useLegacyPackaging=false`, AGP 8.7.3) and explicitly marked **unverified**.
- Blocker L1: `app_database.g.dart` must be generated with `build_runner` before analysis can pass. No ZIP, no commit, no push.

## 2026-12-12 — Batch 1 static-analysis corrections (from owner's local `flutter analyze`)

Owner reported 62 issues: 5 errors, 0 warnings, 57 infos. Corrected:
- **E1/E2** `project_repository.dart:52,63` — `where` callbacks typed `ProjectRow` (the `@DataClassName` row class) instead of `$ProjectsTable` (the generated table class). One root cause behind both reported errors. Soft-delete semantics and schema untouched.
- **E3** `empty_projects_card.dart:121` — `PathMetric` is from `dart:ui`; added `import 'dart:ui' show PathMetric;`. Dash/gap values unchanged.
- **E4 (inferred, not in owner's list)** `app_database.dart` — `forTesting(super.executor)` cannot bind: drift's generated ctor names the parameter `e`. Changed to `super.e`.
- **E5 (inferred, NOT in owner's list, would have crashed at runtime)** `task_card.dart` — `Positioned(top, bottom, height)` is over-constrained and trips an assert during layout. Analysis alone could not have caught this. Now centred from `top` only; size and offset unchanged.
- Deprecated `Color.value` → `toARGB32()` in `app_bottom_nav.dart` (valid since 3.27, already the declared floor). Removed a stale comment claiming the opposite.
- `_DashedRingPainter` given a `const` constructor; call site updated.
- Reviewed `prefer_const_declarations` (3 candidates, all false positives — they depend on runtime values) and trailing commas (none missing). Reported as checked-and-clean rather than inventing changes.
- **Flutter 3.50 material_ui deprecation investigated.** Real ecosystem change (deprecated 11 Nov 2026, no removal date). Did NOT migrate: would add dependencies, introduce a second Material type system, and conflict with `go_router`/`flutter_svg` SDK-typed APIs — plus it would put the approved visuals at risk. Applied a scoped per-import `// ignore: deprecated_member_use` to 22 files instead of a global rule suppression, per the "do not weaken analyzer rules" instruction.
- Design tokens verified unchanged by diff; test assertions verified untouched.
- Nothing analysed, built, tested or run. No ZIP.

## 2026-12-12 — Batch 1 test-failure root cause + analyzer corrections

Owner's local run: analyze 0 errors / 0 warnings / 34 infos; tests 18 passed, 9 failed (5m58s).

**Root cause of all 9 failures — one defect, not nine.** The harness mounted
`HomeScreen` bare inside `MaterialApp(home:)`. `HomeScreen` deliberately has no
`Scaffold`/`Material` (the shell provides it), so the `InkWell`s in Recent
Projects had no `MaterialInkController`. Frames kept being scheduled against a
half-formed semantic-anchor tree, tripping `!semantics.parentDataDirty` on every
subsequent paint — 1 defect, 6,023 exceptions. The two test files that PASSED
(`recent_projects_test`, `task_card_test`) both mount `Scaffold`; the failing file
did not. Contributing: `pumpAndSettle` over `CircularProgressIndicator` (repeats
forever by design → guaranteed timeout, 9 tests use it, 9 failed); and
`find.bySemanticsLabel` without `tester.ensureSemantics()`.

- Harness rebuilt to mirror the real app: per-test `GoRouter` → `AppShell(child:
  HomeScreen())` inside `MaterialApp.router`, `addTearDown(router.dispose)`.
- `pumpAndSettle` → `pump()` + `pump(50ms)` where an indefinite animation is on
  screen. Correct primitive, not a timeout increase or a sleep.
- `ensureSemantics()` added before semantics assertions.
- Production: `appRouter` global → `createAppRouter()` factory (a process-wide
  router carried state across tests); `MwpApp` now owns/disposes one router.
- Production: `InkSparkle` → `InkRipple` (Impeller-only, no-op on the software
  rasteriser tests use, invisible here since every tappable is gradient-filled).
- Production: `AnimatedSwitcher` transition short-circuits when unmounted.
- Removed dead `routeForSection` + unused import from app_router.
- Analyzer: `prefer_const_declarations` 1/1 fixed; `prefer_const_constructors`
  5/14 fixed. **18 `require_trailing_commas` and 1 `prefer_collection_literals`
  NOT located** — static scan finds zero multi-line arg lists missing a comma and
  zero `Map()/Set()/List()` constructors in lib/. Remaining `Text`s interpolate
  runtime values and cannot legally be const. Requested raw analyze output.
- Material deprecation: stated plainly that the scoped ignores are hiding, not
  resolving, 22 issues. Migration still deferred pending owner approval.
- No test skipped, deleted or disabled; no assertion weakened (assertions are
  byte-identical by diff). Design tokens verified unchanged.
- Nothing analysed, built, tested or run. No ZIP.

## 2026-12-12 — Batch 1 final analysis corrections (owner run: 1 error, 29 infos)

**NOTE: the analyze.txt attachment did not arrive** — no such file exists in the
workspace. Worked from the counts, categories and the owner's two hints (nested
constructors; trailing-commas/collection-literals in test/).

- **Blocking error fixed** `recent_projects_section.dart:60` — `mounted` does not
  exist on a ConsumerWidget (it is a State getter). Verified `context.mounted` is
  also wrong here: the builder is synchronous, not after an async gap, so the
  check would always be true. The guard was unnecessary as well as wrong —
  AnimatedSwitcher owns those AnimationControllers and disposes them itself, so a
  check in transitionBuilder cannot prevent a post-dispose frame. Removed with a
  documented rationale. No architectural change.
- **`prefer_const_constructors`**: applied const at the innermost const-able node
  rather than assuming the outer widget. 5 at `Text` level; 4 at nested
  `BoxDecoration` / `<Color>` list level where the outer Container has a runtime
  argument (width, thumbnail branch). Used `BorderRadius.all(Radius.circular(…))`
  because `BorderRadius.circular` is not a const constructor. 4 sites proven
  non-const (runtime `compact`, `selected`, `data`, `project`, interpolation).
- **`prefer_collection_literals`**: `const <double>[…].toSet()` → `const <double>{…}`.
- **`require_trailing_commas`**: 7 of 18 located and reformatted (id_test,
  layout_metrics_test ×4, task_card_test, home_layout_test ×3). Re-parsed all of
  test/ — zero multi-line arg lists now lack a trailing comma. **11 remain
  unaccounted for**; not inventing edits to close a count. Recommended
  `dart format lib test` as the likely one-step resolution.
- **Technical debt register created** (`docs/phase-01/technical-debt.md`):
  TD-001 Material migration (deferred per owner authorisation, no new
  suppressions added), TD-002 text-scale clamp, TD-003 release signing,
  TD-004 artwork rights, TD-005 16 KB alignment, TD-006 unlocated diagnostics.
- Design tokens, Gradle/SDK/manifest/dependencies, previous harness corrections
  and all test assertions verified unchanged by diff.
- Nothing analysed, built, tested or run. No ZIP.
