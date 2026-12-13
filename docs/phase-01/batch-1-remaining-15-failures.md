# Phase 01 · Batch 1 — Resolving the remaining 15 test failures

Branch `main`, base `0567447`. Round 4 of Batch 1. **Implementation not approved**
until the owner runs the suite locally.

> **No result in this document is a test result.** Nothing here was executed:
> `flutter analyze` and `flutter test` were not run in Arena, per the standing
> restriction. Everything below is static reasoning plus edits. The counts are
> *registered cases*, not passes.

---

## 1. What was actually wrong

The owner's local run after `0567447` reported **`flutter analyze` = 0 issues,
61 passed / 15 failed** out of 104 registered cases.

Each of the 15 traces to one of five causes. Four are defects in the *tests*
(they asserted against a harness that was not laying out the way the test
claimed); one is a genuine production defect.

| # | Cause | Kind |
|---|-------|------|
| A | `TextScaler` was supplied by a `MediaQuery` wrapped **around** `MaterialApp` | test harness |
| B | The text scale and the viewport it was applied to were never asserted from inside the widget | test harness |
| C | Alignment test passed `compact: false` at every width and never mounted a card | test harness |
| D | Search tests measured the inner `TextField` while the requirement is about the outer pill | test harness (finder) |
| E | `EmptyProjectsCard`'s `Column` had the default `MainAxisSize.max` | **production** |
| F | The leading-icon test was named for focus behaviour but asserted only that a field exists | test (vacuous) |

---

## 2. Failure → correction map

### A. Text scaling discarded by `MaterialApp` (the largest single cause)

`MaterialApp` installs `MediaQuery.fromView` below itself. A `MediaQuery`
wrapped *around* it is replaced before any route is built, so
`TextScaler.linear(1.5)` and `.linear(2.0)` were silently discarded and the
"150%"/"200%" cases laid out at 100%. This is the same class of bug as the
round-2 viewport defect, one layer up.

`TextScaler` is now applied **inside** `MaterialApp`, via `builder`, which runs
below MaterialApp's own `MediaQuery` and above `home`:

```dart
return MaterialApp(
  theme: AppTheme.light(),
  builder: (BuildContext context, Widget? routeChild) {
    final MediaQueryData mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(textScale)),
      child: routeChild ?? const SizedBox.shrink(),
    );
  },
  home: ...,
);
```

The `copyWith` **preserves** size, DPR, padding and viewPadding from the real
view, so no viewport configuration is lost. Applied in both
`home_refinements_test.dart` (`_wrap`) and `app_bottom_nav_test.dart` (`_host`).

### B. The scale is now asserted, not assumed

A scale that never arrives makes a "no overflow at 200%" assertion a 100%
assertion that cannot fail. Both suites now assert the scaler *from inside the
tested widget*, before any layout assertion:

```dart
expect(MediaQuery.textScalerOf(tester.element(find.byType(HomeHeader))).scale(1.0),
    closeTo(scale, 0.01), reason: 'text scaler did not reach the widget under test');
```

- Home: `_expectTextScale(tester, find.byType(HomeHeader), scale)` at the top of
  all 12 responsiveness cases.
- Nav: inline in `_pumpHost`, so every nav case inherits it.
- Both still assert the viewport (`tester.view.physicalSize.width / dpr ≈ width`)
  and the resulting `MediaQuery.sizeOf` width, as before.

### C. Header alignment test (`compact: false` at every width)

The test passed `compact: false` at 320/360/390/412 yet expected the compact
14dp gutter at 320 — it was grading the widget against a configuration the
widget was never told about. A new shim resolves the real
`HomeLayoutMetrics` and feeds its values to the widgets, matching production
`HomeScreen`:

```dart
HarnessShim _shimAt(WidgetTester tester, double width) {
  final HomeLayoutMetrics m = HomeLayoutMetrics.resolve(
    tester.element(find.byType(Scaffold).first));
  expect(m.width, closeTo(width, 0.5));
  return HarnessShim(compact: m.compact, gutter: m.gutter,
      cardHeight: m.cardHeight, artworkScale: m.artworkScale);
}
```

The test now also **mounts a real `TaskCard`** — the previous version claimed
to check card alignment but never built one — and asserts its left and right
edges against the same gutter.

**The 61dp reading is solved and not a bug.** The inner `TextField` starts at
18 (gutter) + 14 (pill padding) + 20 (icon) + 9 (gap) = **61dp**. That is
correct for the *editable region*. The requirement is about the visible box, so
the test now measures the **outer pill** by its stable key
`ValueKey('home-search-pill')` and expects `gutter` (18, or 14 compact) on both
edges.

### D. Search target: measured the wrong box, and was only partly interactive

Two distinct problems.

**Production.** The outer pill was 48dp tall but only the inner `TextField` was
wrapped in a `GestureDetector`, so the leading icon, the padding above and below
the field, and the trailing region were painted as part of the pill but did
nothing when tapped. The pill is now one interactive surface:

```
Padding
└ ConstrainedBox(key: 'home-search-pill', minHeight: 48)   ← no fixed height
  └ GestureDetector(behavior: opaque, onTap: requestFocus)
    └ DecoratedBox(pill)
      └ Row(icon, 9, Expanded(TextField), 12)
```

- The fixed-height `SizedBox(height: searchHeight / searchHeightCompact)` level
  was **removed**. R1 is a floor, not a ceiling, so the pill can grow with the
  text scaler instead of being pinned at 48. `ConstrainedBox(minHeight: 48)`
  keeps the normal 48dp appearance because at 1.0 scale the content is shorter
  than 48.
- The redundant inner `GestureDetector` was deleted: the pill-level opaque
  detector already covers that region, and keeping both put two competing tap
  recognisers in the arena for the same gesture.
- Text editing, cursor placement, keyboard behaviour, `onSubmitted` and the
  `Semantics` wrapper are untouched.

**Tests.** Every search assertion now measures the keyed pill. The four
region-tap cases replace the single vacuous one and actually assert focus:

| Region | Tap point | Assertion |
|---|---|---|
| leading icon | `pill.left + 20` | `focusNode.hasFocus` is true |
| upper padding | `pill.center.dx, pill.top + 3` | `focusNode.hasFocus` is true |
| lower padding | `pill.center.dx, pill.bottom − 3` | `focusNode.hasFocus` is true |
| trailing region | `pill.right − 6` | `focusNode.hasFocus` is true |

The per-width target test additionally asserts the editable field's corners lie
**inside** the pill, so "48dp" is about the surface a finger hits, not a
decorative box around a smaller target.

### E. Empty card (the one production bug)

`Column`'s default `MainAxisSize.max` made the card expand to whatever vertical
space it was offered — the 600dp reading. `mainAxisSize: MainAxisSize.min` is
now set, so the card wraps its content under tight, loose **and** unbounded
constraints.

Three tests, each independent of the others, instead of one estimated height:

1. **Unbounded parent** (`SingleChildScrollView`, the shape Home gives it):
   no exception, card height 120–190dp and strictly less than the viewport.
2. **Per-value rhythm**, measured from the card's own top edge so a change to
   any single value fails on its own: `11` padding → `52` badge box → `6` gap →
   title → `4` → body → `8` → action → `11` padding.
3. **Untouched assertions** retained: action target ≥ 48dp, title ≥ 15.5sp,
   body ≥ 12.5sp.

### F. Header accessibility — paragraph layout, not rectangles

`TextOverflow.visible` paints outside the allocated box, and no rectangle
assertion can detect it. All three `Text` sites changed:

| Site | Before | After |
|---|---|---|
| Wordmark | `maxLines: 2, softWrap: false, visible` | `maxLines: 2, softWrap: false, **fade**` |
| Tagline, inline branch | `maxLines: 1, softWrap: false, visible` | `**softWrap: true**, fade` |
| Tagline, own-line branch | `maxLines: 1, softWrap: false, visible` | `**softWrap: true**, fade` |

`maxLines: 2` on the wordmark is not a restriction — the lockup contains a
newline and is two lines by construction — so it is retained, with `softWrap:
false` to prevent a third line.

The responsiveness test now inspects the `RenderParagraph` rather than only its
rectangle:

```dart
final RenderParagraph tagPara = tester.renderObject<RenderParagraph>(tagline);
expect(tagPara.didExceedMaxLines, isFalse);        // nothing was clipped
expect(tagPara.size.height,
    greaterThanOrEqualTo(tagPara.textSize.height - 0.5)); // box holds the lines
expect(tagPara.size.width, lessThanOrEqualTo(width + 0.5));
```

Same check on the wordmark. The suite still covers **320/360/390/412 ×
100/150/200%** (12 cases) and still asserts no exception, both 48dp actions, a
non-zero tagline at ≥ 10sp, and no overlap between the tagline and either
action. Nothing is shrunk, hidden or clipped — text reflows instead.

### G. Navigation — not touched

The nav height formula (`content = 66dp`, total `66 + inset`) is unchanged. No
case required a change: with a correctly configured harness the inset is
consumed exactly once (`66 + inset`, never `66 + 2×inset`), which round 2
already established arithmetically. Only the harness `TextScaler` fix and the
scale assertion were applied to this suite.

---

## 3. The exact diff

`git show` after commit. Production files touched: three.

### `lib/features/home/presentation/widgets/empty_projects_card.dart`

```diff
       ),
       child: Column(
+        // MainAxisSize.min so the card wraps its content instead of expanding
+        // to fill the vertical space it is offered. The default, .max, made the
+        // card take the full height of a loose parent — 600dp under the test
+        // surface — and would do the same anywhere the constraint is unbounded
+        // or loose rather than tight.
+        mainAxisSize: MainAxisSize.min,
         children: <Widget>[
           const _FolderBadge(),
```

### `lib/features/home/presentation/widgets/home_header.dart`

```diff
               style: compact
                   ? AppTypography.wordmarkCompact
                   : AppTypography.wordmark,
+              // ... two lines by construction; .visible paints outside the box.
               maxLines: 2,
               softWrap: false,
-              overflow: TextOverflow.visible,
+              overflow: TextOverflow.fade,
             ),
             SizedBox(height: compact ? 3 : 4),
             if (inline)
               const Text(
                 _tagline,
                 style: taglineStyle,
-                maxLines: 1,
-                softWrap: false,
-                overflow: TextOverflow.visible,
+                softWrap: true,
+                overflow: TextOverflow.fade,
               ),
@@
                 const Text(
                   _tagline,
                   style: taglineStyle,
-                  maxLines: 1,
-                  softWrap: false,
-                  overflow: TextOverflow.visible,
+                  softWrap: true,
+                  overflow: TextOverflow.fade,
                 ),
```

### `lib/features/home/presentation/widgets/home_search_bar.dart`

```diff
       child: ConstrainedBox(
-        // A MINIMUM of 48dp, not a fixed height. R1 is a floor ...
+        // ONE interactive surface for the whole pill, 48dp MINIMUM, no fixed
+        // height.
+        key: const ValueKey<String>('home-search-pill'),
         constraints: const BoxConstraints(
           minHeight: AppSizes.searchMinTouchTarget,
         ),
-        child: SizedBox(
-          height: widget.compact
-              ? AppSizes.searchHeightCompact
-              : AppSizes.searchHeight,
+        child: GestureDetector(
+          behavior: HitTestBehavior.opaque,
+          onTap: _focusNode.requestFocus,
           child: DecoratedBox(
...
                 Expanded(
-                  child: GestureDetector(
-                    behavior: HitTestBehavior.opaque,
-                    onTap: _focusNode.requestFocus,
-                    child: TextField(...),
-                  ),
+                  child: TextField(...),
                 ),
```

---

## 4. What was deliberately **not** done

- No nav height change, no `AppSpacing` change, no new dependency, no
  Material migration, no `ignore:` comment (the diff adds **zero** new
  suppressions).
- No test deleted, skipped or relaxed. The vacuous leading-icon test was
  *replaced by four stricter ones*; the rest were corrected, not weakened.
- Nothing outside Home and the bottom nav was touched.
- No Batch 2. No ZIP. Nothing built, analyzed, tested or run.

---

## 5. Registered case count

| File | Cases |
|---|---|
| `test/features/home/home_refinements_test.dart` | **41** (was 38) |
| `test/features/shell/app_bottom_nav_test.dart` | 38 |
| 7 other files | 28 |
| **Total** | **107** |

Delta: +1 unbounded-card case, +1 per-value-rhythm case, +1 net from the
leading-icon test becoming four region cases.

The 15 failures are addressed by the 12 responsiveness cases (A, B, F), the 4
alignment cases (C), the 8 + 1 + 4 search cases (D), and the 3 card cases (E).
Which cases still fail is for the owner's run to say — **this document does not
claim they pass.**

---

## 6. Owner verification

```
cd app
flutter pub get
flutter analyze
flutter test
```

If any case still fails, the useful information is: file, case name, the
`reason:` string, and the actual-vs-expected numbers.
