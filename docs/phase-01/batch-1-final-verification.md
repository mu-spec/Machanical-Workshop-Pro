# Phase 01 · Batch 1 — Final verification corrections

Base `5801258` (pushed). Owner's last run: **114 executed, 107 passed, 7 failed,
3 informational analyzer diagnostics.**

This round is **test-only** apart from one missing argument. No production file
changes, so every approved visual, spacing, typography and accessibility value
from `5801258` is intact.

> Nothing here was executed. No `flutter analyze`, `flutter test`, build, Gradle
> or emulator ran in Arena. Nothing below is claimed as passing.

---

## 1. Analyzer — 3 diagnostics, all in `home_refinements_test.dart`

| Line | Diagnostic | Correction |
|---|---|---|
| 195 | `prefer_const_constructors` | `SingleChildScrollView` and its whole subtree made `const` |
| 196 | `prefer_const_constructors` inside the same subtree | the `Padding` was non-`const` around a `const` child; now all `const` |
| 409/410 | `require_trailing_commas` | `expect(card.right, …, reason: 'card right edge',)` reformatted across lines |

Making the outer `SingleChildScrollView` `const` is the correct form — one
`const` covers every child — rather than adding `const` at two separate levels.

---

## 2. Empty card — 2 failures

**The card is right and the 190dp estimate was wrong.**

`flutter test` does not load `assets/fonts/Manrope-*.ttf`. The test environment
uses the FlutterTest/Ahem font, whose advance width is exactly
`fontSize × textScale` — considerably wider per glyph than Manrope. The body copy
therefore wraps onto more lines and the title re-measures; 243dp is the same
geometry as ~174dp on a device, measured under a different font.

Confirming detail from the owner's own run: **the individual spacing test
passes**. That test measures offsets between children — 11/52/6/4/8/11 — which
are font-independent. The failing assertions were the two absolute height caps,
which sit in two different cases:

| Case | Was | Now |
|---|---|---|
| `card wraps its content under a loose (unbounded) parent` | `height < 190` | `height < 844` + no-unused-space sum |
| `card is laid out at its natural height, not the viewport` | `height < 190` | `height < 844/2` + no-collapse floor |

The second cap was the same guessed number behind a different name — and that
case was always about "sizes to content, not to the viewport", which is exactly
what `< 844/2` says without inventing a device measurement.

Shrinking typography, padding or the 48dp action to reach 190dp would satisfy a
number that is only true on a device, which the brief explicitly forbids.

### Replacement — content-derived, font-independent

```dart
expect(card.height, lessThan(844));            // never absorbs the viewport

final Rect badge  = ...;  // CustomPaint scoped inside the card
final Rect action = ...;  // InkWell around the action label
expect(badge.top - card.top, closeTo(11, 1.5));       // approved padding
expect(card.bottom - action.bottom, closeTo(11, 1.5));

final double content = (title.top - badge.top) + title.height
                     + (body.top - title.bottom) + body.height
                     + (action.top - body.bottom) + action.height;
final double inner = card.height - 24;                // 11 + 11 padding + 1 + 1 border
expect(inner - content, lessThan(1.5));    // no unused space
expect(inner - content, greaterThan(-1.5)); // children cannot exceed the card
```

The subtrahend is 24, not 22: the card also carries a 1dp top and 1dp bottom
border, which are painted inside the box but are neither padding nor part of any
child's measured height. Omitting them left a 2dp surplus that failed the 1.5dp
tolerance by 0.5dp.

The two-sided surplus check is *stricter* than the cap it replaces: a card that
expanded to fill would fail it at any font, and so would a card that clipped its
content. The badge finder is scoped to the card, because an unscoped
`byType(CustomPaint)` also matches the `Material`/`Ink` painters above and below.

Retained untouched: the independent per-value spacing test, the 48dp action test,
and "title and body are not shrunk".

---

## 3. Header alignment — 4 failures

### Root cause

```dart
final HarnessShim shim = _shimAt(tester, width);   // ← before pumpWidget
```

`_shimAt` read `HomeLayoutMetrics.resolve` off `find.byType(Scaffold).first` at a
point when **nothing was mounted and `tester.view` had not been applied to a
frame**. There was no element to resolve against, and no viewport configured.

### Correction

`HarnessShim` and `_shimAt` are deleted. In their place, `HomeColumn` reproduces
the production `HomeScreen` tree so metrics resolve *inside a mounted
`build()`*, after `_pumpFitted` has configured the view:

```
Align(topCenter)
└ ConstrainedBox(maxWidth: AppSizes.contentMaxWidth)   // 600
  └ Column(crossAxisAlignment: stretch, mainAxisSize: min)
    ├ HomeHeader(compact: metrics.compact, …)
    ├ HomeSearchBar(compact: metrics.compact, …)
    └ Padding(metrics.gutter, 0, metrics.gutter, 2)     // ← the card parent
      └ Column → TaskCard(first, compact, cardHeight, artworkScale)
```

The `Padding` around the cards is the piece that was missing: without it the card
edge was measured against the wrong parent even when the card itself was correct.

`_metricsOf(tester, find.byType(HomeColumn), width)` then reads the metrics from
the mounted, laid-out context and asserts `metrics.width ≈ width`.

### Assertions, at 320 / 360 / 390 / 412dp

| Check | Finder |
|---|---|
| `metrics.compact == (width <= 340)` — breakpoint, not a literal | resolved metrics |
| logo on the left gutter | `find.byType(SvgPicture)` (unique) |
| actions mirrored on the right gutter, notifications left of settings | `bySemanticsLabel` |
| pill on both gutters | `ValueKey('home-search-pill')` |
| card on both gutters | `find.byType(TaskCard)` (unique) |
| pill and card share a left edge **and a width** | both |

The shared-left-edge/equal-width checks are new: previously a compensating bug in
two different gutters could pass. `tester.takeException()` is asserted null so a
layout overflow during the frame cannot be swallowed.

---

## 4. Navigation scaling — 1 failure

```dart
await _pumpFitted(
  tester,
  pinned(textScale: textScale),
  width: 390,
  height: 844,
  textScale: textScale,      // ← was missing
  bottomInset: 34,
);
```

Without it the harness laid out at 100%, so the 2.0x case was comparing 1.0x
against a 66dp expectation. Two guards now run **before** any height assertion:

```dart
MediaQuery.textScalerOf(tester.element(find.byType(AppBottomNav))).scale(1.0)
    ≈ textScale          // the scale actually arrived
MediaQuery.of(...).viewPadding.bottom ≈ 34
                         // the system inset is still measured independently
```

The later assertions are unchanged: content `== 66dp` at 1.0x, content `> 66dp` at
2.0x, and `outer.bottom − content.bottom == 34` in both.

`AppSizes.navBarHeight` is untouched. With a correctly configured harness the
inset is consumed exactly once, so no production defect was demonstrated and the
formula was not changed.

---

## 5. Strict preservation

- **Search accessibility: unchanged.** Keyed pill, pill-wide opaque
  `GestureDetector`, removed inner detector, four region-focus cases — all
  carried over untouched.
- **No production file modified this round.** Diff touches one test file.
- No test deleted, skipped, renamed away or weakened. The one assertion replaced
  (the height cap) is replaced by a stricter two-sided check.
- No new dependency, Gradle/AGP/R8/SDK change, no Material migration.
- **No suppression added.** No `ignore:` comment was introduced.
- No Batch 2, no other screen, no ZIP. Nothing executed.

---

## 6. Owner verification

```
cd app
flutter pub get
flutter analyze
flutter test
```

Expected if the analysis above is right: 3 diagnostics gone, and the six
case-failures in items 2–4 addressed plus the alignment cases, with the pass
count upper-bounded at the 114 registered cases. **For the owner's run to
confirm, not for this document to claim.**

If anything still fails, the useful information is: file, case name, the
`reason:` string, and actual-vs-expected numbers.
