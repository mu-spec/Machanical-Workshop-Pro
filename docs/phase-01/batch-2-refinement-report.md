# Phase 01 · Batch 2 — Physical Device Refinement

**Status:** refined, awaiting owner re-verification. No Flutter analysis, tests or
builds were run in the authoring workspace. **I am not claiming any test passes.**

Baseline for this round: `42c871e` — owner-verified at 0 analyzer issues,
146/146 tests, APK installed, mechanical artwork approved.

---

## 1. What changed, and why each change was necessary

| # | Refinement | Files |
|---|---|---|
| 1 | Vertical spacing inside tile cards reduced 10.8% | `app_spacing.dart`, `tool_tile.dart` |
| 2 | Artwork files, proportions and optical balance preserved | nothing touched |
| 3 | Titles and descriptors aligned across each row | `tool_tile.dart` |
| 4 | Readability at increased text scales preserved | `tool_tile.dart`, `app_spacing.dart` |
| 5 | Android navigation strip contrast raised | `app_system_ui.dart`, `app_bottom_nav.dart` |
| 6 | No attempt to force six cards into one viewport | — |
| 7 | Home preserved | nothing touched |

---

## 2. Item 1 — compaction, measured rather than guessed

### Where the height actually goes

A reference card at 390dp was **186.8dp** for a two-line descriptor. Its budget:

| Element | dp | share |
|---|---|---|
| padding 12 + 12 | 24.0 | 12.8% |
| **artwork slot 92 × 1.10** | **101.2** | **54.2%** |
| artwork → name gap | 8.0 | 4.3% |
| name, 1 line at 14/1.22 | 17.1 | 9.1% |
| name → descriptor gap | 3.0 | 1.6% |
| descriptor, 2 lines at 12.5/1.34 | 33.5 | 17.9% |

The artwork slot is more than half the card. **Trimming gaps alone therefore cannot
reach 10-15%:** taking padding 12→10 and both gaps in (8→6, 3→2) yields only **3.7%**,
and pushing to the absolute limit (padding 8, gaps 4/2) reaches just **7.0%** while
starting to look cramped. Reporting that as an achieved 10-15% would have been false.

### What was done instead

A small spacing reduction **combined with a uniform reduction of the artwork frame**:

| Token | Was | Now | |
|---|---|---|---|
| `toolTilePadV` | 12 | **10** | new named token |
| `toolTileArtGap` | 8 | **6** | new named token |
| `toolTileNameGap` | 3 | **2** | new named token |
| `toolArtwork` | 92 | **80** | frame, not a file |
| `toolArtworkCompact` | 78 | **68** | same ratio |
| `toolTileHeight` | 172 | **158** | see below |
| `toolTileHeightCompact` | 160 | **146** | same ratio |

**Result at 390dp: 186.8 → 166.6dp = 10.8%.** At 320dp compact: 171.4 → 153.4 = **10.5%**.
Both inside the requested band.

### Why reducing the frame is not "reducing the artwork"

- The six WebP files are **byte-identical**. `git diff --quiet -- app/assets/` is clean.
- All six `artworkScale` multipliers are **unchanged**. Optical balance is a *ratio*
  relationship: scaling every frame by the same factor leaves the relationship between
  the six illustrations exactly as approved.
- Nothing is resampled downward. A 256px source drawn into an 80 × 1.10 = 88dp frame at
  3x is 264 device pixels, i.e. 0.29 native scale, versus 0.33 before. `FilterQuality.high`
  gains headroom rather than losing it.
- The Part Identifier, the one 512px file, still receives its `0.945` multiplier and its
  relative weight in the grid is untouched.

### The floor that would have silently cancelled the whole refinement

`toolTileHeight` was 172dp — **above** the refined natural two-line card of 166.6dp. Left
alone it would have bound the content, and the card would have measured 172dp on the
device while every new spacing token read as correctly changed. The visible result would
have been "no change", with the diff looking right. It is now **158 / 146**, sitting just
under the natural height, so the tile remains content-driven and the floor only guarantees
a sane minimum for a short one-line card.

A test now asserts `minTileHeight < 166.6` for exactly this reason.

---

## 3. Item 3 — row alignment, with the root cause identified

### The defect

The two columns are stretched to the taller tile, and the copy block inside was
**centred** (`Alignment.center`). The six descriptors do not all wrap to the same number
of lines. Measured with Manrope advance widths at each supported width:

| Descriptor | 320 | 360 | **390** | 412 |
|---|---|---|---|---|
| Calculators | 2 | 2 | **2** | 2 |
| Part Identifier | 2 | 2 | **2** | 2 |
| Fabrication Tools | 2 | 2 | 1 | 1 |
| Cutting Optimizer | 2 | 2 | 1 | 1 |
| Materials Library | 2 | 2 | **2** | 1 |
| 3D Viewer | 2 | 1 | **1** | 1 |

At 390dp, **Materials Library wraps to two lines while 3D Viewer fits on one** — which is
exactly the pair the owner named. With a centred block, the two-line tile's text sat about
8dp higher than its partition's. At 412dp the same effect hits rows 1 and 3.

### The fix

The copy block is now **top-aligned** (`Alignment.topCenter`) instead of centred. In a
stretched row every tile then shares one title baseline and one descriptor baseline; the
leftover height falls *below* the copy where there is nothing to misalign. This also
removes a second, subtler inconsistency: the name-to-descriptor gap was previously
measured from the visual centre of each block rather than from the text itself.

The fix is alignment, **not** text mangling — no descriptor was shortened, hyphenated,
re-worded or re-punctuated to force uniform wrapping. Each still wraps naturally.

### Verified visually

Rendered from the six real artwork files at 3x with the true frame sizes and type
metrics (`.analysis/render_row3.py` → `.analysis/row3.png`): before, Materials Library's
title sits ~8dp above 3D Viewer's; after, both titles share a baseline and both
descriptors share a baseline. Row height 186.8 → 166.6dp with no clipping.

A regression test asserts this at 390dp **and** 412dp across all three rows.

---

## 4. Item 5 — Android navigation strip contrast

### What was actually wrong

Measured, not assumed:

| Pair | Contrast |
|---|---|
| system icons (**already near-black**) on bar | **20.1:1** |
| bar bottom gradient on icons | 19.7:1 |
| navigation-bar divider `#DCE4EE` on bar | **1.23:1** |

The **icons were never the problem** — at 20:1 they are far past WCAG AAA. The problem was
the *surface*: the strip was `#F9FAFD`, identical to the bar above it and only 1.04:1 from
white, so the control area dissolved into the page and its one separation line was
effectively invisible at 1.23:1.

### The change

- **The app now paints the icon-bearing inset.** Under enforced edge-to-edge (Android 15+,
  which `targetSdk 36` triggers) the platform ignores `systemNavigationBarColor` and shows
  whatever the app paints. `AppBottomNav` previously painted its inset with
  `AppColors.surface50` — the same colour as the bar — so on a modern device there was no
  distinction at all. It now paints the dedicated `appNavigationBarColor`.
- **One colour, both paths.** `systemNavigationBarColor` and the painted inset are the same
  constant (`#EDF2F9`), so the strip cannot change shade depending on whether the platform
  honours the colour or defers to the app.
- **The strip is delineated.** The divider is `#C7D3E2` (from `#DCE4EE`), and a hairline is
  painted at the bottom of the inset region.
- **Guarded against a stray line.** The hairline is drawn *only* when the inset is
  non-zero, so gesture navigation (or a device reporting no inset) does not get a pointless
  line under the bar.

The bar's own 66dp geometry, gradient, divider, chips, icon masks and labels are
**untouched**, so `app_bottom_nav_test.dart` and `home_refinements_test.dart` — which
measure `navBarHeight` and the exact content/inset split — are unaffected.

---

## 5. Items 4 and 6 — readability and text scale

Nothing in this refinement reduces legibility:

- **No font size changed.** `toolTileTitle` stays 14/800, `toolTileTitleCompact` 12.5/800,
  `toolTileDescriptor` stays 12.5/600 — still at `bodyFloor`.
- **No `maxLines`, no ellipsis, no `softWrap: false`** was introduced anywhere.
- **The card still grows rather than clips.** `toolTileHeight` remains a *minimum*, and the
  growth term `(textScale - 1) × 46` is unchanged.
- **The artwork still yields** to text: `artScale = (1/textScale).clamp(0.72, 1.0)`, floored
  at 56dp, untouched.
- **Six cards are NOT forced into one viewport.** The grid remains inside a
  `CustomScrollView`; at 200% text the rows get taller and the page scrolls. Row height at
  390dp with a two-line descriptor goes 186.8 → 166.6dp, so at a typical 844dp viewport
  roughly four to five cards are visible and the rest scroll — the requested trade of
  compactness for readability, taken in the safe direction.
- The `48dp` touch target is comfortably met: the smallest tile is 172 × 167dp at 390dp.

The top-alignment change also *helps* at large text scales, because at 200% three of the
six names wrap to two lines and the descriptor line counts diverge further — the exact
condition that made centring look worst.

---

## 6. Test accounting

**148 registered** — up from 146, with nothing removed.

| | |
|---|---|
| Baseline suite (untouched) | 114 |
| `tools_artwork_test.dart` (untouched this round) | 12 |
| `tools_screen_test.dart` | 22 — was 20, +2 new |

Two regression tests were added because these two refinements are the kind that regress
silently:

1. **`names and descriptors share a baseline across each row`** — asserts, at 390dp and
   412dp, that both tiles in every row start their title at the same offset *and* their
   descriptor at the same offset. It first proves it is comparing a real row (both tiles
   share a top edge), so a future reorder cannot make it pass against the wrong pair.
2. **`card spacing is the refined compact rhythm, not the old one`** — locks the four
   spacing tokens, asserts `minTileHeight < 166.6` so the floor can never again cancel the
   compaction, and measures the rendered two-line row end-to-end to confirm it landed
   between 10% and 15% shorter than 186.8dp.

**Only geometry assertions were touched, and only where the approved refinement required
it:** the two new tests above. No existing assertion was modified, weakened, skipped or
deleted. `tools_artwork_test.dart`'s normalization logic, thresholds and multipliers are
untouched — those tests pass and must keep passing.

---

## 7. Preservation

| Rule | State |
|---|---|
| No visual redesign | Only the approved spacing, alignment and nav-strip refinements |
| No artwork changes | `git diff --quiet -- app/assets/` clean; six files byte-identical |
| No Home changes | `git diff --quiet -- app/lib/features/home` and the home tests: clean |
| No test removal or weakened assertion | 146 → 148; nothing modified except 2 additions |
| No analyzer suppressions | None added; no `analysis_options.yaml` change |
| No dependency / Android config change | `pubspec.yaml`, `android/` untouched |
| No Flutter run in Arena | None |
| Not starting Batch 3 | Not started |

Files changed: **5**.

```
app/lib/core/theme/app_spacing.dart                     3 spacing tokens, 4 size tokens
app/lib/core/theme/app_system_ui.dart                   nav strip colour + divider
app/lib/features/shell/presentation/app_bottom_nav.dart paints the inset, guarded hairline
app/lib/features/tools/presentation/widgets/tool_tile.dart top-align, new gap tokens
app/test/features/tools/tools_screen_test.dart          +2 regression tests
```

---

## 8. Static verification performed here

`flutter analyze` cannot run in this workspace, so four source audits were run and are
re-run to zero on every file touched:

| Check | Result |
|---|---|
| Bracket/brace balance, string-and-comment aware, stack-matched | 0 problems |
| `test`/`testWidgets`/`group` argument arity | 0 problems |
| `require_trailing_commas` on multi-line argument lists | 0 problems |
| `const X(` where X has no const constructor | 0 problems |
| Class.member validity for every `App*.member` reference | 0 invalid |

One note: the audit flags `app_bottom_nav_test.dart`, which this round did **not**
touch. The cause is a limitation of my lexer — that file has a `${...}` interpolation
spanning newlines inside a single-quoted string, which the scanner does not model. The
file is unmodified and already passes in the owner's 146/146 run. No project file was
changed to satisfy the tool.

---

## 9. What remains unverified

**Nothing below has been executed here.**

- `flutter analyze` — expect **0 issues**.
- `flutter test` — expect **148**.
- The two new tests measure real geometry; if either fails, the assertion message names
  the two offsets or the measured row height, which will locate it immediately.
- **Worth a device look:** the nav strip on the physical device with three-button
  navigation, to confirm `#EDF2F9` reads as a distinct surface and the hairline is
  visible but not heavy. That is a judgement only the device can settle.

Open gates, unchanged: asset rights review on all six files (blocks public release);
device verification at 320dp and 412dp at 200% text; no 1024px masters for Fabrication
Tools or Materials Library; the 3D Viewer artwork is an illustration, not a model.

```
cd app && flutter pub get && flutter analyze && flutter test
```
