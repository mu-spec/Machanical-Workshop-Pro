# Phase 01 — Batch 1: Production Layout Corrections

**Scope:** fix the P0 layout defects that remained after the owner's analysis round at `c82da7e`.
**Evidence type:** static inspection only. No `flutter analyze`, `flutter test`, build, Gradle or runtime
verification was executed in this workspace, per standing instruction. All measurements below are derived
from source; none are runtime results.

**Baseline (owner-measured on Windows at `c82da7e`):** `flutter analyze` — No issues found.
`flutter test` — 18 passed, 9 failed, 12s. All nine failures were in `test/features/home/home_layout_test.dart`.

---

## 1. Summary of defects and fixes

| # | Defect | Severity | Root cause | Status |
|---|--------|----------|-----------|--------|
| 1 | `RenderStack` `size.isFinite` assertion in Home | P0 | All Stack children `Positioned` → no intrinsic size | Fixed |
| 2 | `RenderFlex overflowed by 8.0 px` in bottom nav | P0 | Fixed 44dp chip holding a scale-dependent Column | Fixed |
| 3 | Artwork shrinking to the card's height | P0 (latent, found during #1) | `Align` + tight `SizedBox` clamps the 122dp motor frame | Fixed |
| 4 | `find.bySemanticsLabel('Notifications')` found nothing | P1 | `Semantics` nested inside the 48dp `SizedBox`, wrapping only the 22dp glyph | Fixed |
| 5 | Semantics not enabled before the first pump (test harness) | P1 | Handle registered after `pumpWidget` | Fixed (harness only) |

---

## 2. P0 #1 — TaskCard inside a vertically unbounded parent

### Root cause

`task_card.dart` built a `Stack` in which **every** child was `Positioned`. A `Stack` sizes itself from its
non-positioned children; with none, `RenderStack` falls back to `constraints.biggest`. The Home screen mounts
the card inside a `CustomScrollView`, whose scrolling **main axis is unbounded**, so
`constraints.biggest.height` is `Infinity`, and `RenderStack` asserts `size.isFinite` during layout.

The `ConstrainedBox(minHeight: widget.height)` that wrapped the `Stack` did not help: a minimum constraint
places no ceiling on the parent's maximum, so the Stack still had no finite height to adopt. This is why the
card passed in every existing test (each supplied a bounded `Scaffold`/`SizedBox`) and failed only on the
real screen.

Reported constraints at 320dp — `BoxConstraints(0.0 <= w <= 292.0, 104.0 <= h <= Infinity)` — match this
diagnosis exactly: a finite width from the padding, an infinite height from the scroll view.

### Fix

The text column is now the **single non-positioned child**, so it drives the card height from its own
intrinsic height. Everything decorative stays positioned and therefore contributes nothing to size.

```
ClipRRect
└─ Stack
   ├─ Positioned.fill  _CardGradient
   ├─ Positioned.fill  BlueprintBackdrop
   ├─ Positioned(top:0, bottom:0, right: offset)  → Align(centerRight) → _Artwork(height: artHeight)
   ├─ Padding                                        ← the one non-positioned child
   │  └─ ConstrainedBox(minHeight: height − verticalPadding)
   │     └─ Align(centerLeft, heightFactor: 1)
   │        └─ Column(mainAxisSize: min)  title + subtitle
   └─ Positioned.fill  _TopChamfer
```

Design decisions worth recording:

* **`Align(heightFactor: 1)`** shrink-wraps to the text column but still honours the incoming `minHeight`, so
  the card is never shorter than the approved 120dp (104 compact) yet is free to grow. That is what preserves
  the approved vertical centring while satisfying "no rigid height that clips at 200%".
* **`mainAxisSize: MainAxisSize.min`** replaces `MainAxisAlignment.center`. Centring is now the `Align`'s job;
  keeping the Column minimal is what lets the height be content-driven.
* **`ConstrainedBox` moved inside the `Padding`** and its `minHeight` reduced by the vertical padding
  (`28` compact / `32` normal). Previously the minimum was applied outside the padding, so the padding was
  *added* to it and the card rendered at 152dp instead of 120dp. This is a real visual correction, not a
  refactor.
* **`Positioned.fill` + `Align`** replaces `Positioned(top: (height − artHeight) / 2)`. The old expression
  centred against `widget.height`, which is only the *minimum*; once the card can grow, that would drift.
  Centring against the resolved height is correct at every scale.

### P0 #3 — artwork clamping, found while implementing #1

My first version of the artwork slot reused `Align(child: SizedBox(width: artHeight, height: artHeight))`.
That is wrong: `Positioned.fill` hands the `Align` a **tight** height (the card's resolved height), and a tight
constraint overrides a child's requested size. The 122dp motor frame would silently be clamped to 120dp, and
the 109dp bearing would be stretched to fill. Either way the measured per-asset ratios
(1.000 : 0.940 : 0.979) that make the three subjects look equal would be destroyed — exactly the kind of
silent artwork regression the brief forbids.

Corrected to `Positioned(top: 0, bottom: 0, right: offset)` with **no** height, giving the child a loose
`[0, availableHeight]` vertical constraint, and `Align(widthFactor: 1, child: _Artwork(height: artHeight))`.
`_Artwork` now takes the measured height and applies it as `SizedBox(height:)` around the `Image`, so
`BoxFit.contain` maps the file box to precisely the measured frame. The motor overhangs the 120dp card by 1dp
top and bottom, which is the approved composition, not a bug.

Child order is unchanged from the approved design: artwork paints *over* the text layer, and the text column's
`right` inset of `artHeight * 0.55` keeps titles clear of the subject.

---

## 3. P0 #2 — bottom navigation overflow

### Root cause

`app_bottom_nav.dart` put a `Column` of icon (23dp) + 3dp gap + label (12sp) inside a chip with a **fixed**
`44dp` minimum height, inside a bar with a **fixed** `66dp` height. The label style has `height: 1`, so at
100% it needs 12dp and the Column needs 38dp — fine. At 200% the label needs 24dp of *line box* but the glyph
ascender/descender at that size occupies ~34dp, so the Column needs `23 + 3 + 34 = 60dp` inside a 44dp box.
The reported `overflown by 8.0 pixels` with constraints `(0 <= w <= 48, 34 <= h <= 42)` is that arithmetic:
`60 − 44 = 16`, and the 42dp reported maximum is `52 − 10` interior after padding, i.e. the chip was being
squeezed from both ends.

### Fix

1. **Chip yields to the label:** `BoxConstraints(minHeight: 44 * chipTextScale)`, where
   `chipTextScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0)`. At 1.0 this is exactly
   44dp, so the approved chip is unchanged.
2. **Bar height derived from the same scaler:** `barHeight = AppSizes.navBarHeight + (textScale − 1.0) * 34.0`.
   At 1.0 it evaluates to exactly `66.0`, bit-identical to the approved proportion. At 2.0 it is 100dp, which
   is `60` (chip) `+ 14` (bar padding) `+ 6` headroom — the chip and the bar now agree by construction rather
   than by coincidence.

Deliberately **not** used: `FittedBox` (would shrink the text), `maxLines`+ellipsis (would truncate),
`ClipRect`/`overflow: hidden` (forbidden), `Expanded` around the label (would compress the icon). The four
destinations, the blue selected chip, the Lucide glyphs, the 12sp base label, the 48dp targets, safe-area
padding and the semantics wrapper are all untouched.

---

## 4. P1 — remaining failures reassessed

The nine reported failures reduced to **two** independent defects once #1 and #2 were fixed; both are in
production code, and neither is a test-masking change.

### 4a. Touch-target test could not find the Notifications label

Real accessibility defect, not a test artefact. `_HeaderAction` in `home_header.dart` read:

```
SizedBox(48×48) → Material → InkResponse → Semantics(label) → Icon(22)
```

`Semantics` wrapped only the 22dp glyph, so the accessibility node was **22×22dp** while the tap target was
48×48dp. `find.bySemanticsLabel` therefore returned an element whose `getSize` was 22dp, and the ≥48dp
assertion failed. A TalkBack user would also have been told the control is smaller than it is, so this was a
genuine defect that the test caught correctly.

Fixed by hoisting `Semantics` **outside** the `SizedBox`, so the node spans the full 48dp target. The other
three semantics wrappers were audited and left alone: `empty_projects_card.dart:154`,
`project_tile.dart:39` and `recent_projects_section.dart:115` already enclose their full target.

### 4b. Populated-state test could not find "Shop notes"

The harness enabled semantics *after* the first pump. Semantics must be enabled **before** `pumpWidget`,
otherwise the tree builds without a semantics owner and any semantics-build exception raised in that first
frame is consumed before the handle exists. The populated list arrives through an `AnimatedSwitcher` keyed on
`projects-list`, and a child of a non-initial `AnimatedSwitcher` transition is addressed correctly only once a
semantics owner is present from frame one.

Fixed in the harness only: `ensureSemantics()` + `addTearDown(handle.dispose)` now precede `pumpWidget`. **No
assertion was changed, weakened or removed.** `home_layout_test.dart` otherwise retains every original
assertion verbatim.

I considered and **reverted** a custom `layoutBuilder` on the `AnimatedSwitcher`. Flutter's default already
stacks previous-then-current and `ExcludeSemantics` only ever applies to the *outgoing* child, so the custom
builder was cargo-cult; the speculative comment was replaced with an accurate one.

---

## 5. Files modified

| File | Change |
|------|--------|
| `app/lib/features/home/presentation/widgets/task_card.dart` | Content-driven Stack; artwork via `Positioned(top/bottom/right)`+`Align(widthFactor:1)`; `_Artwork` gained a `height` field applied as a `SizedBox`; `minHeight` reduced by the vertical padding |
| `app/lib/features/shell/presentation/app_bottom_nav.dart` | `chipTextScale`; chip `minHeight: 44 × chipTextScale`; bar height derived as `66 + (scale − 1) × 34` |
| `app/lib/features/home/presentation/widgets/home_header.dart` | `Semantics` hoisted outside the 48dp `SizedBox` |
| `app/lib/features/home/presentation/widgets/recent_projects_section.dart` | Comment corrected to describe Flutter's actual `AnimatedSwitcher` behaviour (no behavioural change) |
| `app/test/features/home/home_layout_test.dart` | Harness: `ensureSemantics()` moved before `pumpWidget`. **No assertion changed.** |
| `app/test/features/home/task_card_unbounded_test.dart` | **New** — 6 tests |
| `app/test/features/shell/app_bottom_nav_test.dart` | **New** — 5 tests |

The owner's edits at `c82da7e` were preserved in full: the reformatted `test/core/layout_metrics_test.dart` is
untouched, and the five `const`-placement cleanups in `new_project_dialog.dart`, `empty_projects_card.dart`,
`home_search_bar.dart`, `recent_projects_section.dart` and `not_available_screen.dart` are retained. No
diagnostic suppression was added; no analyzer rule was weakened. A whole-tree reparse (39 Dart files) reports
zero syntax errors, and `BorderRadius.circular` was not introduced in any `const` context.

---

## 6. Regression tests added

### `test/features/home/task_card_unbounded_test.dart` (6 tests)

| Test | Guards |
|------|--------|
| in a `ListView` | the exact `size.isFinite` failure — unbounded main axis |
| in a `CustomScrollView` / `SliverToBoxAdapter` | the real Home composition |
| all three cards stacked in a `SingleChildScrollView` | the full Home stack, not one card |
| card height never below the design minimum | the approved 120dp floor survives |
| card yields height to the text at 200% | compares 100% vs 200% heights: 200% must be ≥ 100%, and the subtitle occupies real non-zero height. Deliberately does **not** assert strict growth — at 200% the subtitle wraps from 2 to 4 lines and the text may still fit inside 120dp, so "must grow" would be a false assertion |
| artwork keeps its measured frame height | `art.height ≈ d.heightFor(compactWidth: false)` per asset, and `art.right ≤ card.right`. This is the test that would have caught the `SizedBox` clamping described in §2 |

Every card in these tests is mounted in a **scrollable with an unbounded main axis**, which is the composition
the original suite never exercised.

### `test/features/shell/app_bottom_nav_test.dart` (5 tests)

| Test | Guards |
|------|--------|
| no overflow at 320/360/390/412 × scale 1.0/1.3/1.5/2.0 (16 cases) | `takeException() == null`; all four labels present; 4 `SvgPicture` glyphs |
| bar height is exactly 66dp at 100% | the approved proportion is untouched — `closeTo(66, 0.01)` |
| bar grows at 200% | it yields rather than clips |
| labels stay ≥ 12sp and are never scaled down | reads the `Text.style.fontSize` back |
| only the current destination carries the blue chip | exactly one `AnimatedContainer` has a non-null gradient, and it is the selected tab |

---

## 7. What is and is not verified

**Verified statically:** root causes traced to specific widgets and constraints; the arithmetic of both
overflows reproduced by hand from the design tokens; every changed file reparsed clean; no `const` or
trailing-comma regressions introduced; every pre-existing assertion retained.

**Not verified:** anything requiring execution. I cannot confirm the nine baseline failures now pass, because
`flutter test` is prohibited here. The analysis above explains each failure mechanically, but the owner must
re-run to confirm.

**Expected result after these changes:** 18 + 11 = **29 tests** (the 18 that passed, unchanged, plus 11 new),
with the 9 previously failing now passing. If any of the 9 still fails, the failure is real and the report
should be treated as incomplete rather than the test being adjusted.

---

## 8. Residual risk

1. **Nav bar at 200% takes 100dp** of an 844dp screen. Acceptable, but the owner may prefer a cap; capping
   would require truncation, which is forbidden, so the bar grows.
2. **Motor artwork overhangs the card by ~1dp** top and bottom. This is the approved composition (a 122dp
   frame on a 120dp card) and is unchanged from the baseline, but it is visible if the owner inspects the top
   edge closely. The alternative — clamping — shrinks the subject, which is worse.
3. **`AnimatedSwitcher` cross-fade**: for ~220ms after a project is added, the outgoing empty state is
   `ExcludeSemantics`d. Incoming content is never excluded, so this is not a blocker.
4. **Lowest supported width.** At 320dp each nav cell is (320 − 16)/4 = 76dp. "Projects" at 200% in an
   800-weight 12sp face is ~62dp, inside the chip's 14dp horizontal padding → 90dp, which exceeds 76dp. The
   label uses `softWrap: false` and `TextOverflow.visible`, so it will overhang its cell rather than overflow
   the Column; it will not throw, but it may visually crowd its neighbour at 320dp/200%. Worth an owner
   eyeball on a real 320dp device.

---

## 9. Deliberately not done

* No redesign of Home, no artwork regeneration, no dependency, Gradle, manifest or Flutter version change.
* No Material migration (TD-001 remains deferred; the 22 scoped `// ignore: deprecated_member_use` are
  retained as authorised debt).
* No test deleted, skipped or weakened; no assertion loosened.
* No push. Commits are local only — authorisation covers the initial push and `5480bb8` only.
* **No Batch 2 work started.**
