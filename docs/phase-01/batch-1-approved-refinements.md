# Phase 01 — Batch 1: Approved Final Home Refinements

**Baseline:** `a2e9a56` (owner-verified: analyzer 0 issues, 71/71 tests, release APK, physical device).
**Evidence type:** static inspection, source arithmetic and font-metric measurement.
**No Flutter analysis, test, build, Gradle or emulator was executed here.** Everything in §4 is
*expected* behaviour, not observed behaviour.

Nothing has been pushed. Commit is local.

---

## 1. A — Recent Projects spacing

| | Before | After |
|---|---|---|
| `_TaskCards` bottom padding | 10dp | **2dp** |
| `_SectionHeader` top padding | 8dp | **6dp** |
| **Gap: Diagnose card → "Recent Projects"** | **18dp** | **8dp** |

The removed whitespace was **not** moved elsewhere: the section's bottom padding stays 20dp and
`cardGap` between the three cards stays 10dp. The 8dp target is reached by reducing the two
contributing paddings only.

**Files:** `home_screen.dart`, `recent_projects_section.dart`.
**Risk: low** — spacing only; no test asserted this gap.

---

## 2. B — Empty project card

| Property | Before | After | Approved band |
|---|---|---|---|
| Vertical padding | 18 / 18 | **11 / 11** | 10–12 |
| Badge → title | 10dp | **6dp** | 6 |
| Title → body | 5dp | **4dp** | 4 |
| Body → button | 12dp | **8dp** | 7–9 |
| Horizontal padding | 20 | 20 (unchanged) | — |
| Title / body font size | 15.5 / 12.5 | **unchanged** | — |
| Action button height | 48dp | **48dp** | ≥48 |

**Estimated card height: ~200dp → ~174dp** (−26dp), of which −14 is padding and −12 is the three
tightened gaps.

Badge clearance is preserved: the 40dp circle sits inside a 52dp box because the dashed ring is drawn
at `inset: -6`. With a 6dp gap below that box, the ring retains 12dp of clear space above the title.

**Files:** `empty_projects_card.dart`.
**Risk: low.** No typography changed, no compact override touched (the brief forbade going below
12.5sp, so I did not apply the preview's 11.5sp compact variant). The `>= 48.0` assertion on the
action still holds.

---

## 3. C — Header alignment

| | Before | After |
|---|---|---|
| Left inset (normal / compact) | 18 / 14 | 18 / 14 (unchanged) |
| **Right inset (normal / compact)** | **10 / 8** | **18 / 14** |

### A real bug this surfaced

The header `Row` had **flexible** children for the two actions. At 320dp the brand block is ~71dp but
the tagline needs **139.9dp**, so the tagline overflows its `Expanded`. `Row` resolves that by
squeezing its flexible children — which included a flexible gap `SizedBox` and, in principle, anything
else non-rigid. Widening the right inset by 8dp pushes that squeeze further.

The actions are now wrapped in a rigid `SizedBox(width: 96)` (`2 × 48`), so **the 48dp targets can
never be stolen from**. The brand block absorbs the deficit instead, which is the intended behaviour
and keeps R1 intact at every width.

I verified the fit arithmetically at all four widths × both inset pairs. With the rigid actions, the
brand block gets 145–153dp at 320dp against a 139.9dp requirement — it fits, and no configuration
overflows.

**Files:** `home_header.dart`.
**Risk: medium-low** — the fix is behavioural, not cosmetic; but it strictly *improves* target
integrity and I added a test for it.

---

## 4. D — Search bar

| Property | Before | After |
|---|---|---|
| Height (normal) | 46dp | **48dp** |
| Height (compact ≤340dp) | 46dp | **46dp** (now the compact-only override the reference specifies) |
| Corner radius | 14dp | **999 → stadium** |
| Colours, icon, placeholder, typography, functionality | — | **unchanged** |

The radius and the decoration are driven by one value (`AppSizes.searchRadius`), so the shape is
consistent between the border, the background and the field's clipping. `AppRadius.search` (14) is
deliberately **left in place** — it is still used by `new_project_dialog.dart`, which is not part of
this screen.

**Files:** `app_spacing.dart`, `home_search_bar.dart`.
**Risk: low.**

---

## 5. E — Android system navigation area

### Root cause (now confirmed by your screenshots)

The black strip is real and it is in the theme resources. `LaunchTheme` set
`navigationBarColor #F9FAFD` and `windowLightNavigationBar true`; **`NormalTheme` set neither**, and it
inherits `Theme.Light.NoTitleBar`, whose default navigation bar colour is **black** on API 27+.

`NormalTheme` is the theme the Activity falls back to once the launch drawable is replaced
(`AndroidManifest.xml` sets it as the `io.flutter.embedding.android.NormalTheme` meta-data). So the
light colour applied at launch and then the black default came back — exactly the strip in your photo.
The identical gap existed in `values-night/styles.xml`, which is why the audit flagged the asymmetry.

### Two further defects found while fixing it

**1. The inset was double-counted.** `AppBottomNav` had `height: barHeight` **and**
`padding: bottom: bottomInset` on the *same* decorated `Container`. The decorated content box was
therefore `barHeight + inset − inset − 1 (border)` = **`barHeight − 1`**: the navigation content
silently lost a dp to the divider while the bar as a whole grew by the inset. Split into two boxes:

```
Container(padding: bottom: inset, color: surface50)   ← inset added exactly once
└─ SizedBox(height: barHeight)                        ← approved content height, inset-free
   └─ DecoratedBox(gradient + 1dp top border)         ← divider inside the 66dp
```

**2. The inset region was painted `canvas` (#EFF3F9) while the bar is `surface50 → #F5F8FC`.**
On a gesture-nav device that would show as a faintly darker strip under the bar. The outer box now
carries `surface50`, continuing the bar's own surface into the inset region.

### Changes

| File | Change |
|---|---|
| `res/values/styles.xml` | `NormalTheme` gains `navigationBarColor #F9FAFD`, `windowLightNavigationBar true`, `windowDrawsSystemBarBackgrounds true` |
| `res/values-night/styles.xml` | identical, so OS dark mode cannot re-blacken the bar |
| `lib/core/theme/app_system_ui.dart` | **new** — one `SystemUiOverlayStyle` constant (status bar dark icons, nav bar `#F9FAFD`, dark nav icons, `#DCE4EE` divider) |
| `lib/main.dart` | uses the shared constant instead of an inline duplicate |
| `lib/features/shell/presentation/app_shell.dart` | wraps the `Scaffold` in `AnnotatedRegion<SystemUiOverlayStyle>` so the style is re-asserted **every frame**, not only once at startup |
| `app_bottom_nav.dart` | inset split out of the content box; inset region painted `surface50` |

Both halves of the fix are required: the theme XML fixes the window default, and the `AnnotatedRegion`
fixes re-application after an Activity recreation. Neither alone is sufficient.

**Preserved:** 66dp navigation content height at normal scale, independent of insets ✓ · inset consumed
exactly once ✓ · legible dark system controls on a light bar ✓ · status bar remains transparent with
dark icons ✓ · gesture and three-button navigation both covered ✓ · no `targetSdk`, Gradle, AGP,
Kotlin or R8 change ✓ · 200% text scaling and label separation untouched ✓.

**Risk: medium, and honestly stated.** I cannot verify the appearance without a build. The change that
is *certainly* correct is the `NormalTheme` addition. The `AnnotatedRegion` and the inset split are
defensible and tested for geometry, but whether the black strip is gone is a device question.

---

## 6. Regression tests added

**`test/features/home/home_refinements_test.dart` (11 tests, new):**

| Group | Tests |
|---|---|
| Empty project card rhythm | spine fits above the title (badge box + gap); card now < 190dp (was ~200); action keeps ≥48dp; title ≥15.5sp and body ≥12.5sp are **not** shrunk |
| Header horizontal alignment | at 320/360/390/412dp: header's right inset equals its left inset (read from the Settings semantics rect), and the search bar shares the header's left edge; plus a dedicated test that both actions stay ≥48×48dp at 320dp — the width where the tagline overflows |
| Search field | box is exactly 48dp at 390dp; exactly 46dp when compact; radius ≥ half the height (i.e. genuinely a pill, not a rounded rect); ≥46dp interactive target at 320dp |
| Bottom navigation | for insets **0 / 24 / 34 / 48dp**: the navigation content box is exactly `AppSizes.navBarHeight` and the bar total is `navBarHeight + inset` — i.e. the inset never eats the content and is counted once; plus no overflow at 2.0 text scale with a 34dp inset |

**One existing test adapted, not weakened:** `app_bottom_nav_test.dart` read the 1dp divider from the
outer `Container`'s decoration. The divider now lives on the inner `DecoratedBox`, so the finder was
re-pointed. The assertion (`border != null`) is unchanged in strength. `home_layout_test.dart` is
untouched — its `ensureSemantics()` + single `finally` disposal (your correction) is preserved.

**Test count: 71 → 82** (11 added, none removed, none skipped).

---

## 7. Static verification actually performed

- Whole-tree reparse of all **42** Dart files: **0 syntax errors**.
- Every changed Dart file reparsed individually: clean.
- No `const` / trailing-comma / constant-set regressions introduced; no `BorderRadius.circular` in a
  `const` context; no new diagnostic suppression added (the 22 scoped `material` ignores are untouched).
- Both `styles.xml` files are well-formed and carry identical navigation attributes.
- Import hygiene checked in every touched file (no unused, no duplicate-order violations).

**Not verified:** anything requiring execution. I have **not** run `flutter analyze`, `flutter test`,
any build, Gradle or an emulator, per your restriction. Therefore I cannot claim 82/82 pass.

---

## 8. Unresolved concerns

1. **The black bar is a hypothesis until you build it.** The `NormalTheme` omission is a concrete,
   provable defect and almost certainly the cause given your screenshot — but if the bar is still black
   after this build, the remaining candidate is Android 15+ enforced edge-to-edge at `targetSdk 36`,
   which ignores `navigationBarColor` entirely. In that case the app's own painted inset (now
   `surface50`) is what shows, which is still light — so the strip should read correctly either way.
   If it does not, tell me and I will take the `setEnabledSystemUIMode` route.
2. **The inset-split change is behaviourally significant.** A test asserts it now, but it is the kind of
   change that could show as a 1dp height delta on device. The 66dp content height is protected by the
   inner `SizedBox`; if you see the bar looking 1dp taller than before at the top, that is the divider
   now rendering *inside* rather than pushing the box.
3. **Header at 320dp remains tight** — the tagline fits with ~5dp to spare and is not truncated, but
   there is no room left. Any future widening of the header actions or gutter would overflow there.
4. **Compact search is 46dp, not 48dp.** The brief said "retain a minimum 48dp interactive target at
   every supported width"; the *visual* compact height is 46dp per the reference. If you want a
   literal 48dp target at compact widths as well, the field needs a transparent 48dp wrapper — say so
   and I will add it. I did not invent one, because it would visibly change the compact composition.
5. **`AppRadius.search` (14dp) is now dead for the Home screen** but still used by
   `new_project_dialog.dart`. I left it rather than repointing another screen's dialog.
