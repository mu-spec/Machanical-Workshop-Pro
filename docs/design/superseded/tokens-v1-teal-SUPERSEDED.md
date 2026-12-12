# [SUPERSEDED — DO NOT IMPLEMENT] Design Tokens v1 — teal direction

> **Archived research artefact.** This teal/off-white token set belonged to Concepts A/B/C,
> which the owner rejected on 2026-12-12 as insufficiently premium. It is retained only for
> the record. The in-force token file is `docs/design/tokens.md` (white-and-blue system).

> ## ⚠ STATUS: VALUES NOT APPROVED — STRUCTURE APPROVED (2026-12-12)
>
> The owner **rejected** the visual direction of Concepts A/B/C as insufficiently premium.
> Production visuals will come from **externally supplied high-fidelity references**.
>
> **In force:** the *structure* of this file — the token taxonomy, the 8dp spacing scale,
> the type-ramp roles, radii, elevation, stroke widths, motion durations, component geometry,
> and every accessibility rule.
>
> **Not in force:** every **colour value**, the **font families**, and the specific
> **type sizes/weights**. These will be re-derived from the approved references.
>
> No value from this file may be implemented until it is replaced by an approved value.
> See `docs/design/design_status.md`.

---

**Status:** Structure approved · visual values awaiting external design references
**Source of truth for:** the *structure* of every colour, size, radius, spacing and type value used from Phase 01 onward. Values are pending external design approval.

> Rule: no screen may introduce a value that is not in this file. If a new value is genuinely
> needed, it is added here first, in a commit that says why.

---

## 1. Colour

All values are sRGB hex. Dark-on-light only; no dark theme in Phase 00 scope.

### 1.1 Base surfaces

| Token | Hex | Usage |
|---|---|---|
| `canvas` | `#F4F6F5` | App background, every scrollable surface |
| `surface` | `#FFFFFF` | Cards, sheets, form fields, dialogs |
| `surfaceSunken` | `#EDF1EF` | Group headers, table header rows, disabled fields |
| `surfaceInverse` | `#0F1B21` | Splash, onboarding, PDF cover page only — never a working screen |

### 1.2 Text

| Token | Hex | Contrast on canvas | Usage |
|---|---|---|---|
| `ink` | `#192C35` | 12.9:1 | Headings, values, primary labels |
| `inkSecondary` | `#33474F` | 9.4:1 | Body copy inside cards |
| `muted` | `#536671` | 5.6:1 | Supporting text, captions, unit suffixes |
| `inkDisabled` | `#8A9BA1` | 3.1:1 (non-text only) | Disabled labels — never used for content |

### 1.3 Brand & action

| Token | Hex | Contrast | Usage |
|---|---|---|---|
| `primary` | `#12665F` | 6.7:1 on white | Primary buttons, selected state, links, focus ring |
| `primaryPressed` | `#0E524C` | — | Pressed/hover state only |
| `primaryContainer` | `#E8F0EE` | — | Selected chip background, icon tiles |
| `accent` | `#B65B22` | 4.9:1 on white | **One** technical highlight per screen (offcut candidate, out-of-tolerance flag). Never a second CTA. |
| `accentContainer` | `#FBEEE6` | — | Accent chip background |

### 1.4 Lines & status

| Token | Hex | Usage |
|---|---|---|
| `border` | `#DCE4E3` | Card outlines, dividers, field borders (1px) |
| `borderStrong` | `#B9C6C2` | Focused field, selected card |
| `error` | `#B42318` | Invalid input, destructive action |
| `errorContainer` | `#FBEAE8` | Error banner background |
| `success` | `#18734E` | Completed/ready state |
| `successContainer` | `#EBF4EF` | Ready chip background |
| `warning` | `#8A4218` | Tolerance warning, unverified-content notice |
| `warningContainer` | `#FBEEE6` | Warning banner background |

**Accessibility rules**
- Status is never colour-only. Every error, warning and success carries a label or icon.
- `muted` is the lightest text permitted for content. `inkDisabled` is never used for readable text.
- Minimum text contrast: 4.5:1. Minimum non-text UI contrast: 3:1.

---

## 2. Typography

**Families**
- UI: `IBM Plex Sans` — weights 400, 500, 600 (subsets only)
- Data: `IBM Plex Mono` — weights 400, 600

Both OFL 1.1. Bundled unmodified, subset to Latin + Latin-Ext + needed symbols, OFL notice shipped via `LicenseRegistry`.
If a face is missing at design-review time, fallback is `system-ui` / `ui-monospace` — never a decorative substitute.

**Numerals:** all measured values use `font-feature-settings: 'tnum' 1` (tabular). This is non-negotiable for results, tables and cut lists, because non-tabular digits make columns jitter when values change.

### 2.1 Type ramp

| Role | Family | Size | Weight | Tracking | Line height |
|---|---|---|---|---|---|
| Display (onboarding) | Sans | 32 | 600 | -0.02em | 1.15 |
| Screen title | Sans | 27 | 600 | -0.02em | 1.2 |
| Section title | Sans | 19 | 600 | -0.01em | 1.3 |
| Card title | Sans | 17 | 600 | -0.015em | 1.25 |
| Body | Sans | 16 | 400 | 0 | 1.5 |
| Input value | Mono | 15 | 400 | 0 | 1.2 |
| Label | Sans | 14 | 400 | 0 | 1.35 |
| Caption | Sans | 12 | 400 | 0 | 1.4 |
| Mono micro-label | Mono | 10.5 | 500 | 0.14em (uppercase) | 1.2 |
| Key result | Mono | 34 | 600 | -0.02em, tnum | 1.1 |
| Result secondary | Mono | 12.5 | 500 | 0, tnum | 1.3 |

Rules
- Never more than **three** type sizes on one screen (title / body / label).
- Uppercase is reserved for mono micro-labels only. Never uppercase a sentence or a button.
- No text below 12sp. Captions are the floor.
- At 200% text scale, mono results wrap rather than clip; no `maxLines` on a result value.

---

## 3. Spacing

Base unit **8dp**. The only permitted sub-step is **4dp**, used exclusively for optical
alignment of icons against text baselines.

| Token | Value | Usage |
|---|---|---|
| `space1` | 4 | icon↔label gap |
| `space2` | 8 | inside a compact row |
| `space3` | 12 | between form fields, card inner pad (compact) |
| `space4` | 16 | card padding, card gap |
| `space5` | 20 | **screen margin** (portrait, all widths) |
| `space6` | 24 | section gap |
| `space7` | 32 | major section break |
| `space8` | 40 | above a bottom-fixed primary action |

**Screen margin stays 20dp at every width from 320dp to 430dp.** Content reflows; margins do not shrink. At ≥600dp (tablet / API 36 large window) the content column caps at 560dp and centres.

---

## 4. Shape, elevation, stroke

| Token | Value | Usage |
|---|---|---|
| `radiusSm` | 8 | chips, small badges |
| `radiusMd` | 12 | inputs, buttons, inner tiles |
| `radiusLg` | 16 | cards, sheets, hero panels |
| `radiusPill` | 999 | nav pill, filter chips |
| `borderWidth` | 1px | every card and field outline |
| `strokeFocus` | 2px | focus ring, offset 2px |
| `elevationCard` | 0 + 1px border | cards never float |
| `elevationSheet` | y=8, blur=24, 8% black | bottom sheets only |
| `elevationNav` | y=-1, blur=0 (1px top border) | bottom navigation only |

Rationale: physical workshop devices are viewed at an angle in poor light. Hairline borders
survive that better than soft shadows, which read as blur.

---

## 5. Iconography

| Property | Value |
|---|---|
| Family | Phosphor Regular (primary), original engineering pictograms (supplementary) |
| Grid | 24 × 24dp, 1.7dp stroke, square caps for pictograms, round caps for Phosphor |
| Visual size | 24dp default · 20dp dense list · 32dp empty state |
| Touch target | 48 × 48dp minimum, enforced by wrapper — never by padding alone |
| Fill usage | exactly one case: the selected bottom-nav destination |
| Semantics | every icon requires `semanticLabel`; decorative icons use `excludeFromSemantics` |

**Original pictograms required** (drawn for this project, not sourced): bearing, fastener/bolt,
seal, belt, reducer, gearbox, pump, flange/fitting, flat pattern, cut layout.
Style rule: single-weight outline, no fills, no gradients, drawn to read at 20dp.

**Forbidden:** emoji, mixing icon families, icon-only destructive actions, colour-only state,
rasterised icons.

---

## 6. Component specifications

### 6.1 Task card (Home)
```
height      ≥120dp (hero) / ≥96dp (secondary)
padding     16dp
radius      16dp
border      1dp border
title       17 / 600
support     12 / muted
icon tile   32dp, radius 8, primaryContainer bg
press       surfaceSunken + scale 0.995, 100ms
```

### 6.2 Number field
```
height      48dp  (also the touch target)
padding     12dp horizontal
radius      12dp
border      1dp border → borderStrong on focus
text        Mono 15
unit        Mono 11, muted, trailing, inside the field
error       error text below (12sp) + error border + error icon
```
Never place the unit in the label. Never rely on a placeholder as a label.

### 6.3 Primary button
```
height      48dp (44dp inside dense editors)
radius      12dp
bg          primary
text        Sans 15 / 600, white
disabled    surfaceSunken bg, muted text
full-width  always, except inside a 2-up action row
```
One primary button per screen. Secondary actions are ghost buttons or text.

### 6.4 Result value block
```
label       Mono 10.5 / 0.14em / uppercase / muted
value       Mono 34 / 600 / tnum
unit        Mono 11 / muted, baseline-aligned, 4dp gap
context     Sans 12 / muted (dimensions, source)
```
The result is its own screen. It is never a toast, a snackbar or an inline expansion.

### 6.5 Grouped index row
```
height      ≥56dp
padding     16dp vertical 12dp
divider     1dp border, inset left 16dp
title       16 / 500
meta        Mono 11 / muted
trailing    chevron 16dp, muted
```

### 6.6 Status chip
```
height      24dp, padding 0 8dp, radius 6
style       container bg + 1px border + matching text colour
content     text label, optional 12dp icon
```

---

## 7. Motion

| Transition | Duration | Curve |
|---|---|---|
| Route push (forward) | 240ms | easeOutCubic |
| Route pop | 200ms | easeOutCubic |
| Bottom sheet rise | 260ms | easeOutCubic |
| Chip / selection | 120ms | linear |
| Value change (result) | 180ms | fade only, no count-up animation |

Only these five exist. Reduced-motion (platform flag) drops all durations to 0ms except route opacity.
**Prohibited:** celebratory animation, confetti, count-up numbers, parallax, auto-playing 3D.

---

## 8. Layout breakpoints

| Width | Behaviour |
|---|---|
| 320dp | Minimum. Two-up card rows stack. Margins stay 20dp. |
| 360–412dp | Reference target. Two-up secondary cards. |
| 430dp | Same as above, more breathing room. |
| ≥600dp | Content column capped 560dp, centred; editors may use two panes. |

Landscape: shell screens keep portrait layout in a scrollable column; **editors** (fabrication,
cut plan, 3D, design studio) reflow to a split canvas + inspector.

---

## 9. Change control

Any change to a value in this file requires:
1. A written reason (what failed without it).
2. Owner approval.
3. An entry in `CHANGELOG.md`.

Approved visual identity is not to be altered silently between phases.
