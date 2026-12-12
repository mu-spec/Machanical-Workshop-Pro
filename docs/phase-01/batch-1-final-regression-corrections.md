# Phase 01 — Batch 1: Final Regression Corrections

**Baseline:** owner-measured on Windows — 53 tests, 50 passed, 3 failed, 10s. Analyzer: 0 errors,
0 warnings, 9 trailing-comma informational.
**Evidence type:** static inspection and arithmetic only. No `flutter analyze`, `flutter test`, build,
Gradle or emulator was executed in this workspace, per standing instruction. The figures below are
derived from source and from the shipped Manrope font metrics, not from a test run.

---

## 1. SemanticsHandle active at end of test

**File:** `test/features/home/home_layout_test.dart`

### Root cause

The handle was acquired with `tester.ensureSemantics()` and released only through
`addTearDown(handle.dispose)`. Flutter asserts that no `SemanticsHandle` is still active when the
test body finishes; that check can run before all tear-down callbacks have been drained, so a
tear-down-only release is not a guarantee — it is a race that happened to lose.

There is a second, quieter contributor. `find.bySemanticsLabel` internally builds a `SemanticsNode`
lookup that can acquire its own handle, so even disposing the outer handle in `finally` is not by
itself sufficient on every Flutter version. The explicit disposal is therefore placed inside the
test body **and** the tear-down fallback is kept, because `SemanticsHandle.dispose` is idempotent.

### Correction

```dart
final SemanticsHandle handle = tester.ensureSemantics();
addTearDown(handle.dispose);

try {
  await tester.pumpWidget(...);
  ...                                     // every assertion, unchanged
} finally {
  handle.dispose();                       // released before the body returns
}
```

**Every accessibility assertion is preserved verbatim** — the ≥48dp width and height checks for
Notifications and Settings, and the ≥48dp check on the empty-state action. Production semantics were
not touched for this item.

---

## 2. Motor artwork clamped to 120dp

**File:** `app/lib/features/home/presentation/widgets/task_card.dart`

### Root cause

The artwork slot was `Positioned(top: 0, bottom: 0, right: offset)`. Supplying **both** `top` and
`bottom` makes the positioned child's height **tight** at the card's height. A tight constraint
overrides whatever the child asks for, so `_Artwork`'s `SizedBox(height: 122)` was compressed to the
120dp card: 122 → 120. My previous comment claiming `top: 0, bottom: 0` gives a "loose vertical
constraint" was simply wrong — loose requires a single edge, and a single edge cannot also centre.

### Correction

An `OverflowBox` scoped to the artwork subtree, with the constraint pinned to the measured frame:

```dart
Positioned(
  top: 0, bottom: 0, right: data.artworkRightOffset,
  child: OverflowBox(
    alignment: Alignment.centerRight,
    minWidth: 0, maxWidth: artHeight,
    minHeight: 0, maxHeight: artHeight,   // releases the card's tight height
    child: Align(
      alignment: Alignment.centerRight,
      widthFactor: 1,
      child: _Artwork(data: data, height: artHeight),
    ),
  ),
)
```

This is the controlled overflow the brief asked for, and it is deliberately narrow in scope:

* `maxHeight` is pinned to the asset's own measured frame, so the overflow can equal the frame and
  nothing more — it cannot be hijacked by a different child to grow unboundedly.
* `minHeight: 0` lets `Align` shrink-wrap, so a frame *shorter* than the card (bearing 109dp) is
  still centred rather than stretched.
* `alignment: centerRight` makes the release symmetric, so the overhang is `(frame − card) / 2` top
  and bottom — 1dp each way for the motor — which is the approved composition.
* Clipping at the card boundary is unchanged: the enclosing `ClipRRect` with `AppRadius.card` still
  rounds and clips. Nothing escapes the card visually.

Standard frame heights are untouched at **109 / 119 / 122**; the test's 122dp expectation was not
altered, and the 120dp card was not enlarged.

---

## 3. Navigation bar measured 67dp instead of 66dp

**File:** `app/lib/features/shell/presentation/app_bottom_nav.dart`

### Root cause

Not padding, and not a measurement-scope error — the extra dp was real. The tree was:

```
Container(decoration: border top 1dp)   ← no height of its own
└─ SizedBox(height: 66)
```

A decorated `Container` **insets its child by the border's dimensions**, so the inner `SizedBox(66)`
was placed below a 1dp border and the rendered height was `1 + 66 = 67`. The approved specification
is "66dp bar with a 1dp divider", i.e. the divider belongs *inside* the 66, not on top of it.

### Correction

The `Container` now owns the height and the intermediate `SizedBox` is gone:

```dart
Container(
  height: barHeight,                     // 66.0 at 100%
  decoration: ...Border(top: 1dp)...,    // painted inside that budget
  child: Padding(fromLTRB(barSide, 6, barSide, 8), child: ...),
)
```

`BoxDecoration.border` is painted, not laid out, so it adds no height once the Container is the
sized widget. `getSize(find.byType(AppBottomNav))` therefore reports the bar including its divider:
exactly 66.0 at 100%, and `66 + (scale − 1) × 34` at larger scales. The expected value was **not**
changed to 67.

**Caveat, stated plainly:** the safe-area inset is *not* part of this number. It is applied as bottom
padding and the tests run with `viewPadding.bottom == 0`. On a device with a gesture pill the widget's
outer height legitimately exceeds 66; that is the inset, not the bar.

---

## 4. Navigation labels overlapping at narrow widths / large text

This one was a genuine defect, and the previous round's "passing overflow tests" were not evidence
of anything. Arithmetic from the shipped Manrope files:

| width | cell | "Projects" @200% (w800) | fits? |
|---|---|---|---|
| 320 | 76 | 99.0 | no, by 23 |
| 360 | 86 | 99.0 | no, by 13 |
| 390 | 93.5 | 99.0 | no, by 5.5 |
| 412 | 99 | 99.0 | marginal |

Total glyph demand at 200% is **313.5dp** against **304dp** of bar interior at 320dp — a 9.5dp
deficit even with **zero** chip padding. It was also marginal at 100%: "Projects" is 48.9dp of glyphs
against a 48.0dp budget inside the 14dp chip padding.

### Why no exception was raised

The labels use `softWrap: false`, so `Text` lays out at its full intrinsic width regardless of the
cell it is given. The `Row`/`Expanded` happily places the wider chip; nothing overflows, but the
glyphs of adjacent destinations overlap. `takeException()` returning null was never a proof of
visual correctness — which is exactly the point in the brief.

### Correction — three changes, in order of how much they give up

1. **Chip padding yields to the label.** `chipPadding = clamp((cellWidth − labelWidth) / 2, 0, 14)`.
   At 100% this is exactly 14 everywhere, so the approved chip is unchanged. At 200%/320dp it drops
   to ~1dp. The label is never scaled, truncated or hidden.
2. **Bar side padding tapers** from the approved 8dp at 100% to 0 by 150%, returning 16dp of width.
3. **Cells become proportional to their labels** — but *only when equal quarters cannot hold every
   label with at least 2dp of padding*. Above that threshold the cells stay equal quarters, because
   proportional cells would shift the 100% label centres by 6–9dp and change the approved look.

Cell widths are computed once as exact doubles (the last cell takes the remainder so they sum to the
available width exactly) and the same numbers are handed to `_NavTab` for its padding decision.
`Expanded(flex:)` was rejected here: integer flex weights are distributed with rounding, so the width
a tab receives can differ from the width used to size its padding — precisely the drift that creates
an invisible overlap.

### Simulated across all 16 configurations

Computed from the Manrope `hmtx`/`cmap` tables at 12sp with the −0.14 tracking:

| width | 1.0 | 1.3 | 1.5 | 2.0 |
|---|---|---|---|---|
| 320 | equal, pad 14 | equal, pad 14 | equal, pad 3.7 | prop, pads 1.1–1.8 |
| 360 | equal, pad 14 | equal, pad 12.8 | equal, pad 8.7 | prop, pads 5.2–8.0 |
| 390 | equal, pad 14 | equal, pad 14 | equal, pad 12.4 | prop, pads 8.3–12.8 |
| 412 | equal, pad 14 | equal, pad 14 | equal, pad 14 | equal, pads 2.9–14 |

Zero overlaps, and no label crosses the bar edge, in every case. Gap between labels is ≥ 0 by
construction (`chipPadding ≥ 0` ⇒ inner chip width = label width ⇒ the chip cannot exceed its cell).

### Geometric regression coverage added

`test/features/shell/app_bottom_nav_test.dart`, 4 widths × 4 scales:
* every label's `right` ≤ the next label's `left` (+0.01 tolerance for subpixel), with the measured
  values named in the failure reason;
* every label rect inside the bar rect;
* plus a touch-target group at 1.0 and 2.0 asserting each destination's cell is ≥48dp wide at 320dp.

These are the assertions that would have caught the original visual defect, which the exception-only
tests could not.

---

## 5. Files modified

| File | Change |
|---|---|
| `app/lib/features/shell/presentation/app_bottom_nav.dart` | Container owns bar height (divider inside the 66); label-driven chip padding; tapering side padding; label-proportional cells with equal-quarters-first; `_labelWidth` TextPainter helper; `_NavTab.cellWidth`/`labelWidth` |
| `app/lib/features/home/presentation/widgets/task_card.dart` | `OverflowBox` around the artwork slot, pinned to the measured frame |
| `app/test/features/home/home_layout_test.dart` | `try/finally` disposal of the `SemanticsHandle`; assertions untouched |
| `app/test/features/shell/app_bottom_nav_test.dart` | 66dp height scoped and documented; 16 label-separation cases; touch-target at 1.0/2.0; unused `flutter_svg` import removed |

No dependency, SDK, Gradle, manifest or Android change. No Material migration. No `const` or
trailing-comma regressions introduced; whole-tree reparse of all 39 Dart files is clean. All 50
previously passing tests are untouched — the three changed files are the two production widgets and
one harness.

---

## 6. Remaining uncertainties

1. **The 4dp equal-cell threshold is a judgement call.** I chose 4dp of slack (2dp padding per side)
   as the point where proportional cells take over. It sits between 1.5 and 2.0 at 320/360/390dp, so
   no supported configuration changes appearance at 100%. If the owner prefers equal quarters to hold
   to 200% even with ~0 padding, the threshold is a one-line change — but the labels would then be
   touching.
2. **Proportional cells at 200% on 320dp** place the four labels 71/66/101/83dp wide. Separation is
   guaranteed but the bar will look visibly uneven at that extreme. This is the cost of keeping 12sp
   labels readable without truncation; there is no option that satisfies all four constraints
   (approved 100% layout, 12sp minimum, no truncation, no overlap) at 320dp/200%.
3. **The motor now overhangs the card by 1dp top and bottom** before clipping. That is the approved
   composition and matches the frame arithmetic, but it is the one place where the artwork crosses
   the card boundary and is worth an eyeball on device.
4. **Not verified at runtime.** I have not run the tests. If any of the three still fails, the
   arithmetic in this report is wrong and I want the exact failure message verbatim.
