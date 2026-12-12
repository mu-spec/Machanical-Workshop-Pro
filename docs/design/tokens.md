# Design Tokens — Mechanical Workshop Pro

**Status:** APPROVED by owner 2026-12-12 (decisions D1–D5). Corrections applied.
**Primary source of truth:** `docs/design/references/approved-reference-showcase.png` (owner-approved).
**Supersedes:** `docs/design/superseded/tokens-v1-teal-SUPERSEDED.md` (rejected direction).

---

## 0. Colour provenance — how every value was obtained

Every colour carries an explicit provenance tag. This distinction matters because sampled values
are evidence and derived values are judgement.

| Tag | Meaning |
|---|---|
| **`S` — SAMPLED** | Read directly from pixels of the approved reference PNG, using a median over a region to suppress antialias noise. |
| **`D` — DERIVED** | Computed from a sampled value: interpolated between two samples, or produced by a stated opacity/lightness shift. Not present in the reference. |
| **`P` — PROPOSED** | No counterpart in the reference; required by the design system (e.g. error state). Requires owner approval. |
| **`A` — APPROVED** | Explicitly approved by the owner as `P`. |

> Sampling caveat: the reference is a 1536×1024 composite in which each phone is ~244 px wide,
> then JPEG/PNG-compressed. Median sampling reduces but does not eliminate error, estimated at
> ±2–3 per channel. **Values tagged `S` are evidence, not pixel-exact truth.**

---

## 1. Colour

### 1.1 Brand blue ramp

| Token | Hex | Src | Sampled from / derivation |
|---|---|---|---|
| `blue900` | `#00306B` | S | Task-card gradient, darkest corner |
| `blue800` | `#013A78` | S | Task-card gradient, lower body |
| `blue700` | `#024C91` | S | Task-card gradient, upper body |
| `blue600` | `#0057B8` | S | Primary CTA button, mid fill |
| `blue500` | `#0667C3` | S | CTA top edge; card highlight |
| `blue400` | `#3B82D6` | D | Midpoint of blue500/blue200; used for selected borders |
| `blue300` | `#7FB4EC` | D | Lighter tint for chart fills |
| `blue200` | `#BCDBFD` | S | Cut-plan piece fill |
| `blue100` | `#DCEBFC` | S | Status "In Progress" chip background |
| `blue50` | `#F1F6FD` | D | 6% blue600 over white; selected-card wash |

**Approved gradients** (both `S` stops, direction read from the reference):

```
Task card      gradient 135°  #0667C3 0% → #024C91 45% → #00306B 100%
Primary button gradient 180°  #0667C3 0% → #0057B8 55% → #024C91 100%
```

### 1.2 Neutrals

| Token | Hex | Src | Notes |
|---|---|---|---|
| `navy900` | `#0A1930` | S | Headings. Sampled cores read near-black because the 800-weight glyph is dense; `#0A1930` is the median of the letter body, which is the correct value to reproduce. |
| `navy800` | `#12233D` | D | Slightly lifted for large-area text |
| `ink700` | `#25344D` | S | Body copy |
| `ink500` | `#5F6E85` | S | Subtitles, field labels |
| `ink400` | `#8A97A9` | D | Placeholder text only — **never** an inactive nav label |
| `navInactive` | `#2A3A50` | S | **Inactive navigation label and icon.** Sampled from "Tools/Projects/Library" labels. This replaces the previously proposed `ink400`, which was too light. |
| `white` | `#FFFFFF` | S | Card and sheet surfaces |
| `surface50` | `#F9FAFD` | S | List-row tint, nav bar background |
| `surface100` | `#F1F4F8` | S | Input fill, chip fill |
| `canvas` | `#EFF3F9` | S | App background |
| `border` | `#DCE4EE` | D | 1px outlines; derived by desaturating the observed field outline |
| `borderStrong` | `#BFCAD8` | S | Focused / secondary-button border |

### 1.3 Status pairs — tinted chips, never saturated fills

| State | Background | Foreground | Src |
|---|---|---|---|
| Info / in progress | `#DCEBFC` | `#0B4F9E` | S |
| Success / ready | `#DDF3E4` | `#1B7A45` | S |
| Warning / draft | `#FBEEDF` | `#8A5320` | S |
| Neutral / material tag | `#E9EEF6` | `#37475F` | S |
| Error | `#FBE7E6` | `#B42318` | **A** — approved D5, not present in reference |

### 1.4 Engineering diagram colours

For `CustomPainter` output only, never general UI.

| Token | Hex | Src | Usage |
|---|---|---|---|
| `dimLine` | `#1E63B0` | S | Dimension lines and arrowheads |
| `dimText` | `#0A1930` | D | Dimension labels |
| `partSteel` | `#8FA3B8` | S | Steel bodies in diagrams |
| `partAccent` | `#C9A227` | S | Brass cage / bronze elements (3D viewer) |
| `partSeal` | `#2B3A4D` | S | Seals, rubber |
| `gridLine` | `#E6ECF4` | D | Technical grid ground |

---

## 2. Typography

### 2.1 Family — Manrope (approved D2, D3)

| Property | Value |
|---|---|
| Family | **Manrope** |
| Licence | SIL Open Font License 1.1 — commercial bundling permitted; ship `OFL.txt` |
| Weights bundled | 400 · 500 · 600 · 700 · 800 |
| Numerals | **Option A approved (D3):** Manrope `FontFeature.tabularFigures()`. No mono face is bundled. |
| Bundling | TTFs in `assets/fonts/`, declared in `pubspec.yaml`, registered with `LicenseRegistry`. **`google_fonts` package is rejected** — it fetches over HTTP and would break offline-first. |

> Verification status: the family and its licence were confirmed from published sources. The font
> files themselves have **not** been downloaded, inspected, or rendered. Glyph coverage, tabular
> figure quality and hinting at 12sp remain unverified until Phase 01.

### 2.2 Type ramp — corrected per owner instruction

Sizes in `sp`. Line heights and tracking are design values derived from the reference.

| Role | Size | Weight | Line height | Tracking | Src |
|---|---|---|---|---|---|
| App wordmark | 19 | 800 | 1.15 | −0.02em | S |
| **Screen title** | **26** (24–26 range permitted) | 800 | 1.18 | −0.02em | **Owner** |
| **Task-card heading (primary)** | **24** | 800 | 1.15 | −0.02em | **Owner** |
| **Tool tile / list heading** | **16** (15–16 range) | 700 | 1.25 | −0.01em | **Owner** |
| Section heading | 16 | 700 | 1.3 | −0.01em | D |
| **Body** | **15** | 400 | 1.5 | 0 | **Owner** |
| **Subtitle** | **14** | 400 | 1.45 | 0 | **Owner** |
| **Input label** | **14** | 500 | 1.3 | 0 | **Owner** |
| **Input value** | **16** | 600 | 1.2 | 0, tabular | **Owner** |
| **Measurement unit** | **13** | 500 | 1.2 | 0.02em | **Owner** (12–13 range) |
| **Major numerical result** | **28** | 800 | 1.05 | −0.02em, tabular | **Owner** |
| Stat label | 12 | 500 | 1.2 | 0.02em | D |
| Chip label | 11 | 700 | 1.2 | 0.06em | D |
| **Bottom-nav label** | **12** | 600 | 1.2 | 0.01em | **Owner** |
| Caption / legal | 12 | 400 | 1.4 | 0 | D |

**Owner-approved changes from the previous draft:**

| Role | Was | Now | Effect |
|---|---|---|---|
| Subtitle | 12.5 | **14** | +12% — more readable supporting text |
| Input label | 12.5 | **14** | +12% — labels no longer strain |
| Input value | 14 | **16** | +14% — the number a user just typed is prominent |
| Nav label | 10 | **12** | +20% — the previous size was below comfortable reading |
| Major result | 27 | **28** | Slightly larger hero number |
| Unit | 11.5 | **13** | Units legible without competing |
| Tool/list heading | 15 | **16** | More confident tile labels |

**Rules**
- Minimum rendered text size anywhere: **12sp** (captions and nav only).
- Maximum three weights per screen.
- All measurements and results use `FontFeature.tabularFigures()`.
- Units are a smaller muted suffix directly after the value — never in the label text.
- **Text scaling:** every size above is `sp` and must reflow. No fixed-height text container.
  At 200%: titles wrap to two lines, stat cards stack to one per row, nav labels may drop to
  icon-only *with* a semantic label (never silently truncated).

---

## 3. Spacing

Base 4dp grid, 8dp rhythm. Margins and gutters are **`S`** — measured from the reference.

| Token | Value | Usage |
|---|---|---|
| `s1` | 4 | icon↔text gap |
| `s2` | 8 | inside chips |
| `s3` | 12 | list-row vertical padding |
| `s4` | 16 | **screen margin**, card padding |
| `s5` | 20 | between major blocks |
| `s6` | 24 | section gap |
| `s7` | 32 | above bottom action bar |

Screen margin **16dp at every width**. Card gutter **12dp**. Dashboard card gap **12dp**.

---

## 4. Shape, elevation, stroke

| Token | Value | Notes |
|---|---|---|
| `radiusCard` | 18 | Task cards, stat cards, content cards |
| `radiusTile` | 16 | Tool tiles, project cards |
| `radiusField` | 12 | Inputs, dropdowns |
| `radiusButton` | 14 | Primary/secondary buttons |
| `radiusChip` | 8 | Status chips |
| `radiusPill` | 999 | Search field, segmented control |
| `radiusSheet` | 24 (top) | Bottom sheets |
| `borderWidth` | 1 | Every card and field outline |

Shadows — soft, wide, low opacity (`D`, tuned to the reference's depth):

```
card    0 4 16 rgba(15,42,80,0.06)
tile    0 2 8  rgba(15,42,80,0.05)
fab     0 8 24 rgba(15,42,80,0.18)
```

White-on-canvas surfaces always carry **both** a 1px border and the card shadow.
No shadow on inputs or chips.

---

## 5. Iconography

### 5.1 Family — Material Symbols Rounded (approved D4)

| Property | Value |
|---|---|
| Set | Material Symbols Rounded (variable font) |
| Licence | Apache 2.0 — commercial use, no attribution required |
| Flutter | `material_symbols_icons` package |
| Axes | `fill` 0→1 · `weight` 400/500 · `opsz` 24 |
| Visual sizes | 22dp nav · 24dp tiles and actions · 26dp header actions |
| Touch target | 48×48dp minimum, enforced by wrapper |

### 5.2 Custom mechanical pictograms (approved D4)

Specialised tool tiles use **bespoke pictograms**, not font glyphs — because no icon font contains
a bearings-identifier, a sheet-metal stack or a welding torch in the reference's style.

Per owner D4: *"Material Symbols Rounded for general interface icons, with custom high-quality
mechanical pictograms for specialized tools."*

| Where | Count | Assets |
|---|---|---|
| Tools screen tiles | 6 | P-01 … P-06 |
| Calculator tiles | 11 | P-07 … P-17 |
| Thread profiles | 4 | P-18 |

These are **externally produced** (owner D8). Until supplied, tiles must not ship with a
substituted glyph presented as final — the gap is reported, not hidden.

---

## 6. Bottom navigation — corrected

Previous specification was wrong on two counts: the inactive colour was far too light
(`ink400` ≈ `#8A97A9` against a real `#2A3A50`), and the selected state was described as an
icon-only pill with a coloured label. The reference shows a **solid blue tab containing both the
icon and the label in white.**

Measured from `references/nav-active-state@4x.png`:

| Property | Value |
|---|---|
| Bar height | 64dp + safe-area inset |
| Bar background | `surface50` `#F9FAFD`, 1dp top border `#DCE4EE` |
| Item layout | 4 equal flex items; icon above label, 3dp gap |
| Icon size | 22dp |
| Label | 12sp / 600 |
| **Active tab** | Filled rounded rectangle **74 × 44dp**, radius 16dp, gradient `180° #076DD1 → #0359AF`, white icon, white label |
| **Inactive item** | No background. Icon and label in `navInactive` `#2A3A50` |
| Transition | Active tab position animates 180ms easeOutCubic; label/icon colour cross-fades |
| Semantics | Each item exposes `selected` state and a 48dp-tall hit area |

**Prohibited:** colour-only differentiation, an icon-only pill without the label, a light-grey
inactive state, an underline indicator, or any 5th destination.

---

## 7. Motion

| Transition | Duration | Curve |
|---|---|---|
| Route push / pop | 260 / 220ms | easeOutCubic |
| Card press | 120ms | linear, scale 0.99 |
| Nav tab slide | 180ms | easeOutCubic |
| Sheet rise | 300ms | easeOutCubic |

No count-up numbers, confetti, parallax or animated gradients. Reduced-motion → 0ms.

---

## 8. Layout breakpoints

| Width | Behaviour |
|---|---|
| 320dp | 2-up tool grid retained; stat cards stack 2+1; task-card artwork 96dp; nav labels 12sp retained |
| 360dp | Reference target — exact composition |
| 390–412dp | Same composition, more whitespace |
| ≥600dp | Content column max 600dp centred; tool grid 3-up |

Screens scroll; content is never compressed to fit one viewport.

---

## 9. Theme scope (approved D6)

**Light theme only for Phase 01.** The reference's Settings screen shows an "Appearance —
Light · Dark · System" row, but no dark screen was supplied.

Per owner instruction: **hide the Appearance row entirely.** Do not ship it disabled, greyed or
non-functional. It returns when a dark reference is approved.

---

## 10. Change control

Any change to a value in this file requires a written reason, owner approval, and a `CHANGELOG.md`
entry. Approved visual identity is not altered silently between phases.
