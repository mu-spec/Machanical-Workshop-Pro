# Phase 01 — Batch 1: Acceptance Corrections (Final)

**Baseline:** `a2e9a56` + local `b392e99`.
**Evidence type:** static inspection, source arithmetic, real Manrope font metrics.
**No Flutter analysis, test, build, Gradle or emulator was executed.** Everything marked "expected" is
unverified by me. Nothing has been pushed.

---

## 1. Search bar accessibility

| | Before | After |
|---|---|---|
| Height, normal | 48dp | 48dp |
| Height, **compact** | **46dp** | **48dp** |
| Interactive region | the `TextField`'s text column only | **the whole remaining width of the pill** |
| Geometry | fixed `SizedBox` | `ConstrainedBox(minHeight: 48)` wrapping it |

Three changes:

1. `AppSizes.searchHeightCompact: 46 → 48`. The reference's 46dp compact override is **not** used,
   because R1 is a floor and takes precedence over a visual measurement — which is exactly the
   precedence rule in §1 of the brief.
2. Added `AppSizes.searchMinTouchTarget = 48`, and the field is now wrapped in
   `ConstrainedBox(minHeight: searchMinTouchTarget)` **around** the `SizedBox`. So the field is a
   minimum of 48dp at every width *and* may grow with the text scaler rather than being pinned — a
   fixed 48dp would clip at 200%.
3. **The whole field is now interactive.** Previously only the `TextField` focused on tap, so the
   region right of the hint text (and the vertical slack) did nothing — the field *looked* 48dp tall
   but responded only in the middle. A `GestureDetector(behavior: HitTestBehavior.opaque,
   onTap: _focusNode.requestFocus)` now wraps the field inside the `Expanded`.

Pill shape preserved: radius and clipping still come from the single `AppSizes.searchRadius` value.

**Test changes:** the compact test now asserts `>= 48.0` (was `closeTo(46.0)`); the 320dp test became
an 8-case loop over 320/360/390/412 × compact/normal asserting `>= 48.0`; and a new test taps 6dp
inside the field's right edge and asserts the field takes focus.

**File:** `home_search_bar.dart`, `app_spacing.dart`.

---

## 2. Header responsiveness

### The defect, measured with real font metrics

The tagline is a single unbreakable line. Against the available brand-block width:

| width | brand block | tagline @100% | @150% | @200% |
|---|---|---|---|---|
| 320 | 153dp | 139.9 | **209.8** | **279.7** |
| 360 | 176dp | 153.5 | **230.2** | **306.9** |
| 390 | 206dp | 153.5 | **230.2** | **306.9** |
| 412 | 228dp | 153.5 | 230.2 | **306.9** |

**8 of the 12 requested combinations overflowed**, by up to **131dp** at 360dp/200%. The wordmark also
overflows at 200% (120.5dp needed × 2 = 241dp). Only 100% was ever safe — so this was a real,
pre-existing defect that the brief's new coverage request correctly flushed out.

### Correction — reflow, not shrink

`HomeHeader` is now a `LayoutBuilder` that measures the tagline with a `TextPainter` and chooses:

- **Inline** (brand block fits it with ≥1dp slack): the approved single-line layout, unchanged.
- **Own line** (it does not): the tagline moves to a full-width line beneath the
  logo + wordmark + actions row. **Nothing is shrunk, truncated or hidden** — the header simply gets
  taller, which the scroll view absorbs.

Verified over all 12 combinations: 100% stays inline at every width (approved appearance preserved),
and at 150%/200% the tagline gets 292–384dp against a 209.8–306.9dp requirement — it fits with 75dp to
spare in the worst case.

Also retained from the previous round: the rigid `SizedBox(width: 96)` around the two actions, so the
48×48dp targets can never be compressed by a reflowing brand block.

While reworking this I introduced, and then fixed, a literal `\n` bug in the wordmark string (it had
become `'Mechanical\\nWorkshop Pro'`, which would have rendered as two visible backslash-n characters).
Both source and test literals now carry a real escape, and I verified that byte-for-byte.

**File:** `home_header.dart`.

---

## 3. System navigation area

**No production change** — the 66dp content / inset separation from the previous round is kept
unchanged, as instructed.

The regression tests were **strengthened**, because the previous version could have passed vacuously:

| Previous | Now |
|---|---|
| asserted `SizedBox.height ≈ 66` | asserts the **content Padding is exactly 66dp** |
| asserted total `≈ 66 + inset` | asserts **`bar.bottom − content.bottom == inset`** — the inset's position, which catches double-counting (would be `2×`) and omission (would be `0`) |
| inset only via `MediaQueryData` | adds a **guard that the harness really delivered the inset** (`MediaQuery.viewPadding.bottom == inset`), so a broken harness fails loudly instead of passing |
| 4 inset cases | 4 insets (0/24/34/48) **×** 2 text scales (1.0/2.0), plus a test that the inset region is painted `surface50` (not `canvas`), which is the gesture-nav darker-strip defect |

**On the black strip: it is NOT claimed as resolved.** The `NormalTheme` omission is a proven defect
and the most likely cause, but per instruction this remains **unverified pending physical-device
confirmation**. If it persists, the remaining candidate is Android 15+ enforced edge-to-edge at
`targetSdk 36` ignoring `navigationBarColor`; in that case the app's own inset (now `surface50`) is
what shows and should still read light.

---

## 4. Preserved

Recent Projects 8dp gap, compact empty-state card, all typography, the three artworks, gradients,
colours, navigation design (66dp, 16dp chip radius, existing icons and label weights), the 48dp Create
Project button, card spacing and subtitle typography — **untouched**. No additional visual change was
introduced.

---

## 5. Test suite

| File | Tests |
|---|---|
| `core/id_test.dart` | 2 |
| `core/layout_metrics_test.dart` | 4 |
| `core/theme_tokens_test.dart` | 5 |
| `features/home/home_layout_test.dart` | 4 |
| **`features/home/home_refinements_test.dart`** | **15** |
| `features/home/recent_projects_test.dart` | 3 |
| `features/home/task_card_test.dart` | 4 |
| `features/home/task_card_unbounded_test.dart` | 6 |
| `features/shell/app_bottom_nav_test.dart` | 7 |

**82 tests.** No test was deleted, skipped or weakened. `home_layout_test.dart` is untouched (your
`ensureSemantics()` + single-`finally` disposal is preserved). The one existing test in
`app_bottom_nav_test.dart` that needed a finder change (divider moved `Container → DecoratedBox`) keeps
an identical assertion.

**Every `ensureSemantics()` in the new file has a matching `handle.dispose()` in a `finally` — 4 and 4.**

### Two test-authoring errors I found and fixed while checking

- Three `find.ancestor(...SizedBox).first` finders resolved to the wrong box (the field's box is the
  *last* ancestor `SizedBox`; the three spacer `SizedBox`es sit deeper). Changed to `.last`.
- Two assertions compared `HomeHeader`/`HomeSearchBar` rects for gutters — but both are full-bleed, so
  their rects start at x=0 and the gutters live on their children. Rewritten to measure the logo and
  the Settings semantics rect, which are what actually align on screen.

---

## 6. Static verification performed

- Whole-tree reparse of all **42** Dart files: **0 syntax errors**; each changed file reparsed
  individually: clean.
- Escape sequences in the changed string literals checked at byte level.
- No `const` / trailing-comma / constant-set regressions; no `BorderRadius.circular` in a `const`
  context; no new diagnostic suppressions (the 22 scoped `material` ignores are untouched).
- Imports audited in every touched file (added `flutter_svg` and `app_colors` to the test; no unused
  imports, no ordering violations).
- Header reflow validated by arithmetic across all 12 width × scale combinations.
- `ensureSemantics` / `dispose` pairing counted: 4 / 4.

**Not verified:** anything requiring execution. I have **not** run `flutter analyze`, `flutter test`,
any build or an emulator, so I cannot claim 82/82 pass.

---

## 7. Unresolved concerns

1. **The black navigation strip needs your device.** No claim is made either way.
2. **The header is now taller at 150%/200%.** It reflows to a second line, adding ~20–34dp. That is
   intentional and within the scroll view, but it is a visible layout change at large text scales that
   you should look at on device.
3. **Header at 320dp / 200% is the tightest case**: the tagline gets 292dp against 279.7dp needed —
   12dp of slack. It fits, but there is no margin for a future gutter increase.
4. **The tap-region test asserts focus, not a visual state.** If a future change routes taps through a
   different focus mechanism the test would need revisiting; it is deliberately testing behaviour, not
   widget structure.
5. **Compact search is now visually 48dp**, i.e. 2dp taller than the reference's compact still. That is
   the direct consequence of "48dp at all supported widths" — flagged so it is a known, accepted
   deviation from the reference rather than an oversight.
