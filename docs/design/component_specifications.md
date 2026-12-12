# Component Specifications — Flutter

> **CORRECTED 2026-12-12** per owner review: typography sizes raised (input value 16, label 14,
> unit 13, body 15, subtitle 14, nav label 12, result 28), and the bottom navigation respecified
> from the actual reference — solid blue active tab containing **both** icon and label in white,
> inactive text `#2A3A50`. Previous nav spec was wrong and is replaced, not amended.

Reusable widget contract for every screen. Derived from the approved reference.
Nothing here is implemented yet — this is the build specification for Phase 01 onward.

> **Rule:** every screen is composed from this list. A screen that needs a component not in
> this file triggers a specification update and owner approval — not a one-off widget.

---

## 1. Naming & organisation

```
lib/ui/components/
  brand/        logo_mark, wordmark, header_actions
  cards/        task_card, tool_tile, project_card, match_card, stat_card, list_card
  controls/     primary_button, secondary_button, icon_button, segmented, chip,
                search_field, measure_field, unit_selector, dropdown_field
  feedback/     empty_state, error_state, loading_skeleton, status_banner
  navigation/   app_bar, bottom_nav, sheet_scaffold
  imagery/      hero_render, ghost_render, blueprint_ground, asset_image
  technical/    dimension_overlay, cut_layout_painter, pattern_painter
```

All components consume tokens from a single `MwpTheme` — no widget reads a raw hex value.

---

## 2. Component catalogue

### 2.1 C001 — `TaskCard` (dashboard hero card)

| Property | Type | Notes |
|---|---|---|
| `title` | String | **24/800 white** (owner-approved) |
| `subtitle` | String | **14/400** white 82%, max 2 lines |
| `artwork` | `AssetImageRef` | Transparent cut-out render |
| `onTap` | VoidCallback | Required — no dead cards |

Geometry: height 132dp (scales to 118dp at 320dp width), radius 18, padding 16,
artwork 112×112 anchored right, overflowing past the right edge and clipped.
Background: 135° gradient `#0667C3 → #024C91 → #00306B`.
Shadow: `card`. Text column max width = card width − artwork − 24.

**Implementation notes**
- Use `ClipRRect` + `Stack`; the artwork is positioned with `Positioned(right: -8)`.
- Artwork must be an optimized WebP with alpha. Never a JPEG (no alpha).
- Semantics: one node, label `"$title. $subtitle"`, button role.

### 2.2 C002 — `ToolTile` (2-up grid)

Height 116, radius 16, white, 1px border, `tile` shadow, padding 12.
Icon slot 44dp (custom pictogram preferred; Material Symbol fallback while pending).
Label **16/700** navy, centred, max 2 lines, 8dp below icon.
Tap target = whole tile.

### 2.3 C003 — `PrimaryButton`

Height 52, radius 14, full width minus margins, 180° gradient, label 15/700 white,
optional leading icon 18dp with 8dp gap.
States: default / pressed (scale 0.99 + 6% black overlay) / disabled (canvas bg, ink400 label)
/ loading (label replaced by 18dp spinner, button width fixed).

### 2.4 C004 — `SecondaryButton`

Height 52, radius 14, white, 1px `borderStrong`, label 15/700 `blue700`, optional icon.

### 2.5 C005 — `SearchField`

Height 52, radius pill, white, 1px border, leading search icon 20dp `ink400`,
placeholder 14/400 `ink400`. Read-only in Phase 01 (opens the search screen) to avoid
a keyboard trap on the dashboard.

### 2.6 C006 — `MeasureField` (the core input of the whole app)

The most important component. Every measurement in the app uses it.

```
┌──────────────────────────────────────────────────────┐
│ d   Inner Diameter            [  20        │ mm ⌄ ]  │
└──────────────────────────────────────────────────────┘
```
| Property | Notes |
|---|---|
| `dimensionLetter` | Bold navy letter (d, D, B, L …), 13/800, fixed 16dp column |
| `label` | **14/500** `ink500` |
| `value` | **16/600** navy, tabular, right-aligned in field |
| `unit` | **13/500** `ink500` + chevron, inside a right segment with a 1px left divider |
| `onUnitTap` | Opens a unit sheet — never a free-text unit |
| `error` | Red border + 12px message beneath + error icon |

Rules: unit is always visible; keyboard is numeric with a decimal separator matching locale;
the field never accepts text; range validation happens on blur, not per keystroke.

### 2.7 C007 — `Segmented`

Pill container `surface100`, height 40, active segment solid `blue600` with white 13/700 label,
inactive transparent with `ink500`. Animated pill 180ms. Used for By Dimension/By Designation,
All/Active/Draft/Completed.

### 2.8 C008 — `StatusChip`

Height 24, radius 8, padding 0 8, label 10.5/700 + optional 12dp icon.
Variants: `info`, `success`, `warning`, `neutral`, `error` — each mapped to the tinted pair in
`tokens.md` §1.3. Never colour-only: always text.

### 2.9 C009 — `MatchCard`

72dp transparent render left, title 17/800, description 12.5/500, spec row of three
label/value pairs (10/500 above 12.5/700). Radius 18, white.
Selected variant: 1.5dp `blue400` border + `blue50` tint + "Best Match" pill straddling the
top-left corner.
Trailing chevron on non-selected cards only.

### 2.10 C010 — `StatCard`

Radius 18, white, padding 14, label 11.5/500 `ink500` above value 27/800 navy with 13px unit
suffix. Three-up row with 12dp gutters; stacks 2+1 below 340dp.

### 2.11 C011 — `ProjectCard`

64dp render thumbnail left, title 15/700, `StatusChip` beneath, date 12/500 `ink500`.
Radius 16, white, `tile` shadow.

### 2.12 C012 — `ArtefactRow` (project detail)

Icon 22dp `blue600` in a 36dp rounded tile, label 15/700, value right-aligned
(number, chip, or an em dash when not yet produced), chevron.
Rows are 56dp, separated by 1px `border`, grouped in one white card with radius 18.

### 2.13 C013 — `BottomNav` (corrected)

Measured from `references/nav-active-state@4x.png`. The earlier spec was wrong: it described an
icon-only pill with a coloured label and a far-too-light inactive colour.

| Property | Value |
|---|---|
| Bar height | 64 + safe area, background `#F9FAFD`, 1dp top border `#DCE4EE` |
| Items | exactly 4, equal flex: Home · Tools · Projects · Library |
| Item layout | icon 22dp above label 12sp/600, 3dp gap, vertical centre |
| **Active tab** | filled rounded rect **74 × 44dp**, radius 16, gradient `180° #076DD1 → #0359AF`, **white icon + white label** |
| **Inactive** | no background, icon and label `#2A3A50` |
| Motion | tab position 180ms easeOutCubic; colour cross-fade |
| Semantics | each item exposes `selected` + 48dp min hit area |
| Never | icon-only pill, light-grey inactive state, underline indicator, 5th item, colour-only state |

### 2.14 C014 — `AppBar`

Height 56. Leading 24dp back chevron where applicable, title 26/800 navy (or 19/800 when
scrolled), trailing actions 24dp. Optional `ghostArtwork` — a mechanical render at 6–10% opacity
anchored to the top-right, clipped by the bar. Never obscures text.

### 2.15 C015 — `HeroRender`

Displays a transparent cut-out render with an optional soft elliptical contact shadow beneath.
Provides: aspect lock, `BoxFit.contain`, `cacheWidth` derived from layout width × devicePixelRatio
to prevent decoding a 1600px master into a 112dp box.

### 2.16 C016 — `BlueprintGround`

The faint technical-drawing texture used behind photographic areas. Implemented as one
tileable 256×256 WebP at 4–6% opacity over `canvas`, **not** as a per-screen image.

### 2.17 C017 — `DimensionOverlay`

`CustomPainter` drawing measurement lines, arrowheads and labels over a render.
Receives a `DimensionSet` (list of `{from, to, label, side}`) in **normalised image
coordinates**, so it stays correct across screen sizes and when values change.
Labels are rendered as Flutter text, never baked into the asset.

### 2.18 C018 — `CutLayoutPainter`

Draws an optimiser result: stock rectangles, placed pieces (`#BCDBFD` fill, blue border,
letter label), offcut regions (amber, dashed), and unplaced warnings.
Input is the optimiser's immutable DTO. The painter performs no layout logic.

### 2.19 C019 — `PatternPainter`

Draws flat-pattern geometry (true scale), bend/reference lines, labelled dimensions and the
print frame. Input is the geometry engine's DTO. Separate from the DXF export path, which
consumes the same DTO.

### 2.20 C020 — `EmptyState`

Ghosted line-art object 96dp at 8% opacity, heading 17/700, one line of copy 13/500, one
`SecondaryButton`. Exactly one action.

### 2.21 C021 — `LoadingSkeleton`

Skeleton blocks in `surface100` matching the exact geometry of the card they replace.
No spinners on cards. Animation: 1200ms opacity pulse, disabled under reduced-motion.

### 2.22 C022 — `SheetScaffold`

Bottom sheet, radius 24 top corners, drag handle, title 17/700, max 60% height, scrollable body,
primary action pinned. Used for unit selection, filters, overflow menus, confirmations.

### 2.23 C023 — `ResultPanel`

Label 10/500 uppercase-ish `ink500`, value 34/800 navy tabular, unit 14/500 suffix,
optional secondary values row, optional "Details" disclosure.
Used on every calculator result.

### 2.24 C024 — `IconTile`

40dp rounded square (radius 12), `blue100` background, 22dp `blue600` icon.
Used in Settings rows, action rows, artefact rows — one visual language for "a thing you can open".

---

## 3. Component state matrix

Every interactive component must define: `default · pressed · focused · disabled · loading(where
applicable) · error(where applicable) · selected(where applicable)`.

| Component | States required |
|---|---|
| TaskCard | default, pressed |
| PrimaryButton | default, pressed, disabled, loading |
| SecondaryButton | default, pressed, disabled |
| MeasureField | default, focused, filled, error, disabled |
| Segmented | selected, unselected, disabled |
| StatusChip | five variants × optional icon |
| MatchCard | default, selected |
| BottomNav | per-item active/inactive |
| SearchField | default, focused |

Unspecified states are a defect, not an oversight to invent at build time.

---

## 4. Responsive rules

| Component | 320dp | 360dp | ≥390dp |
|---|---|---|---|
| TaskCard | height 118, artwork 96 | 132 / 112 | 132 / 112 |
| ToolTile | 2-up, 108h | 2-up, 116h | 2-up, 116h |
| StatCard row | 2+1 stack | 3-up | 3-up |
| MeasureField | label wraps under 128dp col | label col 44% | label col 44% |
| HeroRender (finder) | 160dp | 200dp | 220dp |
| BottomNav | labels always shown | same | same |

No component may horizontally overflow at 320dp. No card may be compressed below its
minimum readable height to fit a viewport.

---

## 5. Accessibility contract (per component)

- Every component exposes a single semantic node where it acts as one control.
- Icons that are decorative are excluded from semantics; icons that carry meaning have labels.
- Contrast: text ≥4.5:1, large text ≥3:1, non-text UI ≥3:1 against its own background.
- Touch target ≥48dp — enforced by `ConstrainedBox`, never by visual padding alone.
- Focus order follows visual order.
- At 200% text scale: cards grow vertically, labels wrap, no clipping, no ellipsis on
  primary information.

---

## 6. What is explicitly NOT a component

- Screen-specific one-off layouts (`Stack`s inside a screen) — must be promoted or rejected.
- Decorative dividers, blobs, gradients outside the two approved ones.
- Any widget that embeds a bitmap of a UI element (i.e. a button drawn as an image).
- Static screenshot slices used as backgrounds. **Prohibited by owner instruction.**
