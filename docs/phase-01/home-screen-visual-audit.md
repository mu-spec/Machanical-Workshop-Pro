# Phase 01 — Batch 1: Home Screen Visual Audit

**Baseline audited:** `a2e9a56` (owner-verified: analyzer 0 issues, 71/71 tests, release APK built,
installed on a physical device, Home rendered).
**Method:** static comparison of the Flutter source against the approved high-fidelity reference.
No build, analysis, test or emulator was run.

**Nothing has been implemented.** Every item below is a proposal awaiting owner approval.

---

## 0. Read this first — three problems with the brief itself

### 0.1 I cannot see the physical-device screenshots

The brief asks me to compare against "physical-device screenshots". No screenshots are attached to the
message and none are in the workspace (`/home/user/uploads` is empty, and the repo contains only the
Phase 00 HTML previews). **I have audited against the approved reference and the source only.** If the
device screenshots show something the reference does not, my audit cannot know that. Please attach them
if there is a specific visual defect you want addressed.

### 0.2 The approved reference is 390 × 1058dp, not a phone screen

The `.screen` element in `home-screen-preview.html` is authored at 390 × 1058dp. A real 390 × 844
phone is 214dp shorter. So the reference deliberately shows **all** content (three cards + section
header + empty card) with room to spare, while the shipped app must scroll to reach the empty card.
Any "the reference shows X above the fold" comparison is therefore not a like-for-like measurement.
I have used the reference for **proportions and rhythm**, not for absolute vertical fit.

### 0.3 Three reference sources disagree — which is authoritative?

This matters, because two of my findings are changes *away* from the preview.

| Property | `docs/design/tokens.md` (measured from asset @4x) | `home-screen-preview.html` | Shipped code |
|---|---|---|---|
| Nav bar height | **64dp** + inset | 66dp | 66dp |
| Active chip | **74 × 44dp**, radius 16 | 44dp min-height, 14dp padding, radius **15** | min 44dp auto-width, radius **16** |
| Nav icon | **22dp** | 23dp | 23dp |
| Nav label weight | **600** | 700 / 800 active | 700 / 800 active |
| Search radius | **`radiusPill` = 999** | **999** (`border-radius:999px`) | **14dp** |
| Search height | not specified | **48dp** | **46dp** |
| Search horizontal padding | not specified | **18dp** (inner) | **14dp** |
| Wordmark size | not specified | 18.5sp | 18.5sp |

The phase brief calls the Home screen "the refined v2", which is the HTML preview — so I treat the
**preview as authoritative** and `tokens.md` as a superseded earlier measurement. Items 7 and 8 below
are flagged as **DECISION REQUIRED** in case you want to reverse that.

---

## 1. Findings summary

| # | Item | Severity | Change |
|---|---|---|---|
| 1 | Vertical gap Diagnose → Recent Projects | **Medium** | −6dp |
| 2 | Nav chip geometry (width/padding/radius) | **Medium** | 2 values |
| 3 | Nav bar height 66 vs 64 | Low — DECISION | 0 or −2dp |
| 4 | Empty card internal spacing | **Medium** | 4 values |
| 5 | Empty card / action button height 48 vs 36 | **High** — DECISION | R1 conflict |
| 6 | Horizontal alignment: three different gutters | **High** | unify to 18 |
| 7 | Search bar: height 46→48, radius 14→999 | **High** | DECISION on radius |
| 8 | Header right inset 10 vs preview 18 | Low | DECISION |
| 9 | Section header 48dp control vs 17sp baseline | **Medium** | alignment |
| 10 | Card subtitle optical mass vs reference | **Medium** | F1 letterSpacing |
| 11 | Black Android nav bar | **High** | investigate, fix |
| 12 | Card text `max-width: 57%` not enforced | Low | equivalent |
| 13 | Missing `.fadecut` scroll mask | Low — optional | additive |
| 14 | "Compact, premium" composition | Info | no change |

---

## 2. Findings in detail

### Finding 1 — Vertical gap between Diagnose card and Recent Projects

- **Existing measurement.** The three-card column is `Padding(bottom: 10)`; the RecentProjectsSection
  sits in a sibling `Padding(top: 0)`. `_SectionHeader` then adds `Padding(fromLTRB(2, 8, 2, 8))`.
  Total gap = `10 + 0 + 8` = **18dp** to the section header's top edge.
- **Approved reference measurement.** `.card{margin-bottom:9px}`, `.card:last-of-type{margin-bottom:0}`,
  `.sechead{padding:8px 2px 8px}` → `0 + 8` = **8dp**. (`home-screen-preview.html:89, 112`)
- **Proposed correction.** Set `_TaskCards` bottom padding `10 → 2` and `_SectionHeader` top padding
  `8 → 6`. New gap = `2 + 0 + 6` = **8dp**. Compensation: add the removed 10dp to the section's bottom
  padding (`20 → 22`) so the gap below Recent Projects does not shrink.
- **Visual justification.** At 18dp the Diagnose card and "Recent Projects" float apart and the section
  reads as a new page. The reference groups the last card with the section header as one block. This is
  also the only place on the screen where two consecutive vertical gaps (10 above the cards' end, 18
  after) do not agree with the 8–10dp rhythm used everywhere else.
- **Affected file.** `app/lib/features/home/presentation/home_screen.dart` (`_TaskCards`),
  `app/lib/features/home/presentation/widgets/recent_projects_section.dart` (`_SectionHeader`).
- **Regression risk.** **Low.** Pure spacing. `cardGap` between cards is untouched (still 10 = preview 9
  + 1 rounding). No test asserts this gap.

### Finding 2 — Selected navigation chip geometry

- **Existing measurement.** `AppRadius.navChip = 16`; chip `padding: symmetric(horizontal: chipPadding,
  vertical: 5)` where `chipPadding` is `14` at 100% scale. Height = `44` min. At 100% the chip measures
  roughly **68–73dp × 54dp** depending on label ("Projects" ≈ 76.9dp wide including padding).
- **Approved reference measurement.** `.navitem .tabwrap{padding:5px 14px;border-radius:15px}` with
  `min-height:44px` (`home-screen-preview.html:146–149`). Vertical padding is **5dp** ✓; horizontal
  **14dp** ✓; radius is **15**, not 16. Corner radius 16 is `radiusTile`, used for tool tiles.
- **Proposed correction.** `AppRadius.navChip: 16 → 15`.
- **Visual justification.** 1dp of corner radius is nearly invisible in isolation, but the chip sits
  directly above an 18dp card radius and a 13dp action radius; using the tile radius on a pill-shaped
  control is a small token-hygiene error that will bite when the tile components arrive in Batch 2.
- **Affected file.** `app/lib/core/theme/app_spacing.dart`.
- **Regression risk.** **Low.** Cosmetic. No test asserts `navChip`.

### Finding 3 — Nav bar height 66 vs 64 (DECISION REQUIRED)

- **Existing measurement.** `AppSizes.navBarHeight = 66`.
- **Approved reference measurement.** Preview `.nav` = `6 + 50 + 8` = **64dp** (content 50, not 44).
  `tokens.md` says **64dp + safe-area inset** — both references agree on 64.
- **Proposed correction.** `navBarHeight: 66 → 64`. `AppSizes.navChipHeight = 50` already exists and is
  **currently unused**; it documents the 50dp content row this bar needs.
- **Visual justification.** 2dp. The 66dp value was introduced by me during the overflow fix as a
  convenient rounding of 6+52+8, not from a measurement.
- **Affected file.** `app/lib/core/theme/app_spacing.dart`.
- **Regression risk.** **Medium.** `test/features/shell/app_bottom_nav_test.dart:73` asserts
  `bar.height == AppSizes.navBarHeight` with `closeTo(..., 0.01)`. Because the test compares against the
  token rather than the literal, changing the token keeps the test passing and green — but it also means
  the test will not catch a future drift. **I recommend additionally asserting the literal 64.0** so the
  approved value is pinned independently of the token. Say the word and I will do both together.
- **Caveat.** I must re-verify at 200% scale: bar = 64, content available = 50, chip = 44×2 = 88 → 88 >
  50 → the chip overflows the bar by 38dp, two vertical clips. **This change therefore requires a
  companion change** (chip anchored at the bar's top rather than centred, or the bar's textScale
  multiplier adjusted). I will not ship this alone.

### Finding 4 — Empty project card internal spacing

- **Existing measurement.** Card padding `fromLTRB(20, 18, 20, 18)`. Badge box `folderChip + 12` =
  **52dp**. Badge bottom margin **10**. Title `15.5sp`. Body max-width 250. Gaps 5 and 12.
- **Approved reference measurement.** `.empty{padding:9px 20px 10px}`, `.eart{width/height:40px;
  margin:0 auto 6px}`, `:after{inset:-6px}` → the dashed ring spans **52dp**, title `15.5sp`, body
  `max-width:250px`, gaps `4` (title) and `7` (before button) (`home-screen-preview.html:124–135`).
  Compact: `.empty{padding:10px 16px 11px}`, `.eart{38px;margin-bottom:5px}`, title `14.5sp`, body
  `11.5sp`, gaps `4` and `9`.
- **Proposed correction (normal):** vertical padding `18 → 10`, badge margin-bottom `10 → 6`,
  title→body gap `5 → 4`, body→button gap `12 → 7`.
- **Proposed correction (compact):** vertical padding `18 → 11`, badge margin `10 → 5`, title `15.5 →
  14.5`, body `12.5 → 11.5`, gaps `4` and `9`.
- **Visual justification.** The 18dp vertical padding makes the empty card **~40dp taller than the
  reference** (≈200dp vs 160dp). It is the single largest deviation from the approved composition, and
  it is what makes the card feel "heavy" rather than the "compact, premium" quality the brief asks for.
  The 52dp badge box is already correct (40 + 2×6), so only the surrounding rhythm needs work.
- **Affected file.** `app/lib/features/home/presentation/widgets/empty_projects_card.dart`,
  `app/lib/core/theme/app_typography.dart` (compact variants).
- **Regression risk.** **Low–Medium.** `home_layout_test.dart` asserts the empty state exists and that
  the action is ≥48dp tall; neither depends on card padding. Compact title/body shrink is a text change
  the owner should confirm, since 200% scaling plus a smaller base could be read as "shrinking text" —
  it is not (the *base* still scales, and both values come from the approved compact still).

### Finding 5 — Empty card action button: 48dp vs the approved 36dp (DECISION REQUIRED)

- **Existing measurement.** `AppSizes.actionHeight = 48` with the comment `// 48dp target (R1)`.
  Card height at reference width ≈ **200dp**.
- **Approved reference measurement.** `.ebtn{height:36px;padding:0 22px;border-radius:13px;font-size:
  13.5px}` (`home-screen-preview.html:132`), compact `height:36px` still. Card height ≈ **160dp**.
- **Proposed correction.** **None without your ruling.** This is a direct conflict between requirement
  R1 (minimum 48dp touch target) and the approved visual (36dp). Options:
  - **(a) Keep 48dp** — R1 wins; leave as is. The card stays ~12dp taller than the reference even after
    Finding 4's spacing correction.
  - **(b) Visual 36dp inside a 48dp transparent hit area** — the button *looks* exactly like the
    reference while the tappable region stays 48dp. This satisfies both R1 and the reference, and is the
    standard Material pattern. Cost: the ink ripple and shadow would be 36dp while the tap area is 48dp,
    so the touch response starts 6dp outside the visible button — a small but real affordance mismatch.
  - **(c) 40dp compromise** — visibly closer to the reference, still under R1.
- **Visual justification.** 12dp of extra height on the screen's primary call to action is what makes the
  empty card dominate the lower half of the screen on a real 844dp phone.
- **Affected file.** `app/lib/features/home/presentation/widgets/empty_projects_card.dart`,
  `app/lib/core/theme/app_spacing.dart`.
- **Regression risk.** **Medium.** `home_layout_test.dart:150–176` asserts the action's height
  `>= 48.0`. Option (b) keeps that test green if the 48dp wrapper remains the measured ancestor; option
  (a) requires no change to tests at all. **I will not touch this without an explicit decision.**

### Finding 6 — Horizontal alignment: three different gutters (HIGH)

- **Existing measurement.**
  - Task cards: `18` normal / `14` compact (`metrics.gutter`)
  - Search bar: `18` normal / `14` compact
  - Recent Projects section: `18` normal / `14` compact
  - **Header: `18` left but `10` right** — one-sided asymmetry
  - **Empty card contents: `20`** (its own padding, inside an outer 18)
  - **Card text: `20`** (`padding-left`)
- **Approved reference measurement.** Search `.searchbar{margin:0 16px}` and scrollarea
  `padding:0 16px` → **16dp** for search *and* cards. Header `.header{padding:2px 18px 12px}` → **18dp
  both sides**. `.sechead{padding:8px 2px}` → 16 + 2 = 18dp for the section text ✓. `.empty` outer
  padding is 16 (inside scrollarea) and its contents are centred, so its 20dp internal padding does not
  read as misalignment.
- **Proposed correction.** Unify on **18dp** (the header value, which the app already uses and which is
  what `_SectionHeader`'s `+2` is compensating for): search bar `18 → 18` (unchanged); header right
  padding `10 → 18`, `compact 8 → 14`. Do **not** move to 16dp — that would shift the cards, search and
  section header all by 2dp and re-open every alignment relationship for no visible gain.
- **Visual justification.** The header's right inset of 10dp makes the Settings glyph sit 8dp further
  right than the search bar's right edge, which is the most noticeable misalignment on the screen
  because the two are vertically adjacent and both are "right edges". The 22dp glyph inside a 48dp
  target means the *glyph* currently lands at 10 + 13 = 23dp from the edge versus the search bar's 18 —
  so it reads as 5dp out, in the opposite direction to the container.
- **Affected file.** `app/lib/features/home/presentation/widgets/home_header.dart`.
- **Regression risk.** **Low.** No test asserts header padding; the 48dp target is unchanged.

### Finding 7 — Search bar: height 46 → 48, radius 14 → pill (DECISION REQUIRED)

- **Existing measurement.** `AppSizes.searchHeight = 46`; `AppRadius.search = 14` (a rounded rectangle).
- **Approved reference measurement.** `.searchbar{height:48px;border-radius:999px;padding:0 18px;
  gap:11px}` (`home-screen-preview.html:77–79`). Compact override is `height:46px`, which is where 46
  came from — but the app applies 46 at **all** widths including the 390dp reference.
  `docs/design/tokens.md:181` independently lists `radiusPill 999` for "Search field, segmented control".
- **Proposed correction.** `searchHeight: 46 → 48` (with a `searchHeightCompact = 46` for ≤340dp, which
  is what the preview actually specifies). Radius: **DECISION** — change `AppRadius.search` to a pill
  (`StadiumBorder` / `BorderRadius.circular(999)`) per both the preview and `tokens.md`, or keep 14.
- **Visual justification.** The search field is the largest single-shape element near the top of the
  screen. At 14dp its corners are rounded; the approved design is a full pill. This is a **shape**
  difference, not a hairline. Combined with the 2dp height deficit, the current bar reads as a generic
  Material text field rather than the approved soft pill.
- **Affected file.** `app/lib/features/home/presentation/widgets/home_search_bar.dart`,
  `app/lib/core/theme/app_spacing.dart`.
- **Regression risk.** **Medium.** Changing radius to pill requires `BorderRadius.circular(999)` to be
  used consistently on the decoration *and* any ink splash clipping. No test asserts either value. I
  flag the radius as a **decision** because if the 14dp was a deliberate later owner change I would be
  reversing your decision.

### Finding 8 — Header right inset (DECISION, low)

- Covered inside Finding 6. Separately: the preview header is `18/18`, while the app is `18/10`. I
  propose `18/18`. **Risk: Low.**

### Finding 9 — Section header baseline vs 48dp control

- **Existing measurement.** `Row(mainAxisAlignment: spaceBetween)` with the "View All" control wrapped
  in `ConstrainedBox(minHeight: 48)`, giving the row a **48dp** height. "Recent Projects" (17sp, one
  line ≈ 23dp) is centred by the default `CrossAxisAlignment.center`, so its baseline sits ~12.5dp below
  the row's centre.
- **Approved reference measurement.** `.sechead{align-items:baseline}` — the two texts share a baseline,
  and the row is **~40dp** tall (8 + 23 + 8).
- **Proposed correction.** Keep the 48dp target (R1) but change the row to
  `crossAxisAlignment: CrossAxisAlignment.baseline` with `textBaseline: TextBaseline.alphabetic`, and
  make the "View All" tap area grow **downward only** (`Align(alignment: Alignment.topRight)`) so it does
  not drag the baseline. Alternatively keep centre alignment and accept the current 2–3dp optical
  offset. **I lean to doing nothing here** — see residual uncertainty 7.2.
- **Visual justification.** Currently the two labels look level to the eye, so the practical gain is
  small; the reason to touch it is fidelity to `align-items:baseline`.
- **Affected file.** `recent_projects_section.dart`.
- **Regression risk.** **Medium for gain.** Baseline alignment plus a 48dp minimum can itself produce a
  surprising offset; this is exactly the kind of change that trades a real 2dp defect for a new one. I
  recommend declining it.

### Finding 10 — Card subtitle optical mass

- **Existing measurement.** `AppTypography.cardSubtitle` = 12.5sp / w600 / `letterSpacing: 0.05`
  (`app_typography.dart:91–95`). Longest line "Patterns · Developments" measures **147.3dp**.
- **Approved reference measurement.** `.card .sub{font-size:12.5px;font-weight:600;letter-spacing:
  .004em}` → `0.004 × 12.5` = **0.05px** ✓ identical. So size, weight and tracking are all exact.
  "Patterns · Developments" in the preview measures **147.3dp** — i.e. **no difference**.
- **Conclusion.** No deviation to correct. I flag this only because the brief asked me to check card
  typography: it is already faithful, and the perceived "denser" look on a phone is the 390×1058
  reference being viewed at a different physical scale, not a code difference.
- **Proposed correction.** **None.**

### Finding 11 — Black Android system navigation area (HIGH)

- **Existing measurement.** Three places set the nav bar:
  - `lib/main.dart:31` — `systemNavigationBarColor: Color(0xFFF9FAFD)`, dark icons ✓
  - `res/values/styles.xml` — `LaunchTheme` sets `navigationBarColor #F9FAFD`,
    `windowLightNavigationBar true` ✓
  - `res/values/styles.xml` — **`NormalTheme` sets no `navigationBarColor` and no
    `windowLightNavigationBar`** ✗
- **Root cause (most likely).** `NormalTheme` is the theme Android applies to the *Activity* after the
  launch drawable is replaced (`AndroidManifest.xml:29–30` sets it as the meta-data NormalTheme). It
  inherits `Theme.Light.NoTitleBar`, whose default `navigationBarColor` on API 27+ is black. Flutter's
  `SystemChrome.setSystemUIOverlayStyle` is called once in `main()` and does normally win — but
  `NormalTheme` is a plausible source of a black bar in the window before Flutter's first frame, after
  an `Activity` recreation, or when the system re-applies the window attributes. The asymmetry is the
  smell: `LaunchTheme` sets it, `NormalTheme` does not. `values-night/styles.xml` has the *same* gap.
- **Second possible cause (SDK 35+).** `targetSdk = 36`. Android 15+ enforces edge-to-edge for apps
  targeting 35+ and **ignores `navigationBarColor`**. Under enforced edge-to-edge the system nav area
  becomes transparent and shows whatever the Flutter window paints behind it — if the app does not
  consume the inset, the region shows the `Scaffold`'s background. `AppShell` uses `SafeArea(bottom:
  false)` and `AppBottomNav` pads by `viewPadding.bottom`, so the app *does* paint there, with
  `AppColors.surface50`-ish gradient — which should be light, not black. So if the bar is genuinely
  black on device, cause 1 or a `setEnabledSystemUIMode` default is more likely than cause 2.
- **Proposed correction (staged, non-Gradle, non-manifest):**
  1. Add the missing `NormalTheme` attributes — `navigationBarColor #F9FAFD`,
     `windowLightNavigationBar true`, and `android:windowLightStatusBar true` (already present) — to
     **both** `values/styles.xml` and `values-night/styles.xml`. **Note: `values/*/styles.xml` is a
     resource file, not `build.gradle.kts`/`proguard`/`settings.gradle.kts`. I am treating it as in scope
     because the brief listed Gradle/Kotlin/AGP/R8 only — please confirm, since it is still Android
     config.**
  2. Set the overlay style programmatically on the route as well as at startup (a
     `SystemUiOverlayStyle` on the `Scaffold`/`AnnotatedRegion` at the shell level) so it survives
     Activity recreation rather than relying on the single `main()` call.
  3. If cause 2 applies, explicitly call `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)`
     and verify the inset is consumed — no manifest change needed.
- **Visual justification.** A pure-black bar under a `#EFF3F9` canvas is the single most visually
  jarring element on the screen and directly contradicts the "white and precision-blue" identity.
- **Affected files.** `app/android/app/src/main/res/values/styles.xml`,
  `values-night/styles.xml`, `app/lib/main.dart`, `app/lib/features/shell/presentation/app_shell.dart`.
- **Regression risk.** **Low–Medium.** Resource-only. No test covers it. The real risk is that I cannot
  **verify** the fix without building — so this item must be re-tested on your device.

### Finding 12 — Card text `max-width: 57%` is not enforced

- **Existing measurement.** Text `Padding(right: artHeight * 0.55)` → 59.95 / 65.45 / 67.1dp at frames
  109/119/122. Card content width at 390dp = `390 − 2×18 − 20` = **334dp**.
- **Approved reference measurement.** `.card .txt{max-width:57%}` of the card (354dp) = **201.8dp**.
- **Proposed correction.** `right: 334 - 201.8 = 132.2dp` → factor `artHeight * 1.21`. But the widest
  *unwrapped* line is 147.3−... let me state it precisely: "Patterns · Developments" is **147.3dp**, and
  the current 59.95dp inset leaves **274dp** of text width — so **no line wraps today in any card**.
- **Conclusion.** The `max-width` is a no-op safety net in the reference; the Flutter version already
  satisfies its intent (no subtitle wraps at 100% scale) with a *narrower* inset, which keeps text
  further from the artwork. **Proposed correction: none.** Tightening it to 57% would push the
  subtitle 72dp closer to the artwork for no benefit.

### Finding 13 — Missing `.fadecut` scroll mask (optional)

- **Existing measurement.** No equivalent exists (`grep` finds no `fadecut`).
- **Approved reference measurement.** `.fadecut` — a 30dp linear gradient, `transparent → rgba(239,243,
  249,.94) at 66% → opaque`, pinned `bottom: 0`, `z-index: 5`, `pointer-events: none`
  (`home-screen-preview.html:151–153`), with a matching `<div class="fadecut">` in the markup.
- **Proposed correction.** Add an `IgnorePointer` + `IgnorePointer`-safe `Positioned` gradient at the
  bottom of the scroll viewport, `height: 30`, using `AppColors.canvas` at the stops above. It must be
  **outside** the scroll view (in `AppShell`, above the nav bar) so it stays pinned.
- **Visual justification.** It softens content scrolling under the nav bar. Without it, the empty card
  meets the nav bar with a hard edge mid-scroll. This is genuinely part of the approved composition.
- **Affected file.** `app/lib/features/shell/presentation/app_shell.dart`.
- **Regression risk.** **Low.** Purely additive and non-interactive (`IgnorePointer`). Risk is only
  that it must not dim the nav bar itself — it belongs above the scroll content and below the bar.

### Finding 14 — "Compact, balanced, premium"

- **Verdict: no further action beyond Findings 1, 4, 7.** The card system (120dp, 18dp radius, 25/21sp
  titles, five-stop gradient), the artwork frames (109/119/122 → subjects 96.0/90.4/94.2dp, ratios
  1.000 : 0.940 : 0.979 against the approved 1.000 : 0.942 : 0.982), the logo, the Manrope family and
  the colour tokens are all measurably faithful. I found **no justification** for any size reduction on
  the cards, header, logo or type — which is what the brief asked me to avoid guessing at.
- **One thing I explicitly recommend NOT doing:** shrinking `cardGap` from 10 to 9. The preview says 9
  but that is a CSS margin with no optical compensation; 10 already reads correctly and changing it
  would spend a visual risk for 1dp.

---

## 3. Proposed implementation order (on approval)

**Tier A — safe, no decision needed, no R1 conflict**
- Finding 1 (gap 18 → 8)
- Finding 2 (`navChip` 16 → 15)
- Finding 6 (header right inset 10 → 18)

**Tier B — needs a decision from you**
- Finding 7 radius (pill vs 14)
- Finding 5 action button height (48 / 48-with-36-visual / 40)
- Finding 3 nav bar 66 → 64 — **and its mandatory 200%-scale companion change**
- Finding 11 — confirm `res/values/styles.xml` is in scope

**Tier C — recommended to decline**
- Finding 9 (baseline alignment): risk of trading 2dp for a new defect
- Finding 12 (`max-width`): already satisfied in intent
- Finding 14 gap shrink to 9

**Tier D — additive, approved composition, low risk**
- Finding 13 (fade mask)

**Test impact.** Tier A changes no assertion. Tier B (Finding 3) touches a token that a test compares
against — I propose pinning the literal 64.0 at the same time. Tier B (Finding 5, option b) keeps the
existing `>= 48.0` assertion valid. **No test will be weakened, skipped or deleted, and I will add
regression coverage for every geometry change I make** (added gap value, chip radius, bar height
literal, fade mask presence).

---

## 4. Residual uncertainties — stated plainly

1. **I have not seen the device screenshots**, so I cannot confirm which of the findings above is what
   actually looks wrong to you. Findings 1, 5, 7 and 11 are the ones I would check first on a photo.
2. **Finding 11's root cause is a hypothesis.** Two plausible causes are described; distinguishing them
   requires a device. The staged fix covers both, but only your build will confirm it.
3. **Finding 3 cannot ship alone.** A 64dp bar with a 44dp chip that becomes 88dp at 200% needs the
   anchor change I described; I have not designed that change in detail yet and will not guess at it in
   the same batch as a visual polish pass.
4. **Approved-reference ambiguity.** Where `tokens.md` (64dp bar, 22dp icon, 74×44 chip, w600 label)
   disagrees with the preview (66dp, 23dp, auto-width 44dp, w700/w800), I followed the preview on the
   grounds that it is "refined v2". If `tokens.md` is actually authoritative, then Findings 2 and 3
   change direction **and** three new items appear: icon 23 → 22, label weight 700 → 600, and the chip
   would need a fixed 74dp width. Please confirm which document wins.
5. **Compact-variant text sizes** in Finding 4 (title 15.5 → 14.5, body 12.5 → 11.5) are taken from the
   preview's `.screen.compact` block. They are *not* arbitrary reductions — but they do reduce a base
   font size, so I want explicit sign-off rather than folding it into a spacing change.
6. **The 46dp search height** came from the preview's compact rule being applied at every width. If 46
   was deliberate, Finding 7's height change is unnecessary and only the radius is at issue.

---

## 5. What I have NOT done

No file was modified. No build, analysis, test, emulator or Gradle task was executed. No ZIP was
created. No other screen was touched. Batch 2 has not begun. Nothing has been pushed.
