# Visual Quality Contract — Mechanical Workshop Pro

Binding rules for every screen, in every phase, for the life of the project.
Derived from the owner's instruction and the approved reference.

> **The approved reference represents the MINIMUM acceptable quality.** Any screen that looks
> cheaper than the reference is a defect, regardless of whether it functions correctly.

---

## 1. Mandatory visual requirements

Every implemented screen must satisfy **all** of the following. A "no" on any line blocks
completion.

### 1.1 Identity
| # | Requirement |
|---|---|
| V1 | Uses the approved white-and-blue palette. No teal, purple, green-brand or orange-brand. |
| V2 | Headings are deep navy (`#0A1930`), never pure black. |
| V3 | Exactly one screen title, 26/800, with at most one subtitle line beneath it. |
| V4 | Brand gradients appear only on dashboard task cards and primary buttons. |
| V5 | No colour introduced that is not in `tokens.md`. |

### 1.2 Imagery
| # | Requirement |
|---|---|
| V6 | Every hero area uses a photoreal mechanical render, not an icon, illustration or stock photo. |
| V7 | Renders are transparent cut-outs or full-bleed photographic areas — never a photo inside a visible frame. |
| V8 | Light direction is consistent (key upper-left) across all renders on a screen. |
| V9 | No cartoon, low-poly, wireframe or placeholder graphic is presented as final art. |
| V10 | No generic stock photography of people, offices or factories anywhere. |

### 1.3 Layout
| # | Requirement |
|---|---|
| V11 | 16dp screen margins; 12dp gutters. Nothing touches the screen edge except intentional full-bleed hero. |
| V12 | Card radius 18dp (cards), 16dp (tiles), 12dp (fields), 14dp (buttons). No other radii. |
| V13 | White cards carry **both** a 1px border and the `card` shadow. |
| V14 | Vertical rhythm follows the 4/8dp scale. No arbitrary gaps. |
| V15 | Screens scroll. Nothing is shrunk to force content onto one viewport. |
| V16 | No crowded dashboards, no card walls. Progressive disclosure for anything advanced. |

### 1.4 Typography
| # | Requirement |
|---|---|
| V17 | One type family (Manrope) — no second display face. |
| V18 | Nothing below 10sp; body never below 12.5sp. |
| V19 | Numeric values use tabular figures and are right-aligned in tables. |
| V20 | Units are a smaller muted suffix beside the value, never in the label. |
| V21 | Max three weights per screen. |
| V22 | Text survives 200% system scaling without clipping or overlap. |

### 1.5 Components
| # | Requirement |
|---|---|
| V23 | All controls ≥48×48dp touch target, regardless of visual size. |
| V24 | Buttons are 52dp tall, radius 14. Primary is gradient blue; secondary is white with border. |
| V25 | Every screen has exactly one primary action, visually dominant. |
| V26 | Status uses tinted chips with text — never colour alone. |
| V27 | Bottom nav active state is the blue pill + blue label. Inactive is grey. |
| V28 | No default Material card, button, chip, dialog or snackbar appears unstyled. |

### 1.6 Engineering illustration
| # | Requirement |
|---|---|
| V29 | Dimension annotations on a technical illustration are bound to real data, not burned into an image. |
| V30 | Diagrams represent the actual object being calculated, at correct relative proportions. |
| V31 | Cut layouts and flat patterns are drawn from real geometry output. |
| V32 | No decorative image stands in for a functional engineering diagram. |

### 1.7 Honesty
| # | Requirement |
|---|---|
| V33 | No fictional project, reading, percentage or diagnostic result appears in a fresh install. |
| V34 | Reference sample values (`6204`, `87%`, `Reducer R-204`) never enter production logic or seed data. |
| V35 | Empty states are designed, not filled with fake content. |
| V36 | Temporary assets are labelled in code and listed in the phase report. |

---

## 2. Prohibited practices

Outright. Not "discouraged" — prohibited.

### Visual
- Generic Flutter template layouts or default Material widgets left unstyled.
- Randomly chosen colours; any colour outside `tokens.md`.
- Mixed icon families, emoji used as icons, wireframe icons presented as final.
- Low-resolution or visibly compressed images.
- Cartoon, game-style or neon-gaming aesthetics.
- Excessive gradients unrelated to the reference; glow effects; glassmorphism.
- Tiny text; weak hierarchy; headings that do not clearly outrank body text.
- Crowded buttons, crowded dashboards, congested card grids.
- Large unused dead space on data screens.
- Purely decorative elements with no information value.
- Long text walls, repeated descriptions, redundant headings.
- Placeholder graphics presented as production assets.

### Functional
- Non-functional buttons in a production build.
- Dead toggles (e.g. a Dark option that does nothing — see reference gap §7).
- Any unapproved change to an approved visual design.
- Replacing a working feature's approved appearance without permission.

### Statistical
- Invented bearing specifications, part numbers, load ratings, material properties, thread
  dimensions, tolerances, formulas, safety limits, diagnostics, compatibility or standards.
- Presenting a visual match as a guaranteed interchangeable replacement.

---

## 3. Per-phase visual gate

Before a phase can be reported complete, the following evidence must exist in the report:

| Evidence | Required |
|---|---|
| Reference screen cited per implemented screen | ✅ |
| Screenshot of implementation (owner-side, not Arena) | ✅ |
| Explicit list of visual differences from reference | ✅ |
| Reason for each difference | ✅ |
| Missing assets listed with the fallback used | ✅ |
| Temporary assets clearly flagged | ✅ |
| Responsive behaviour stated for 320/360/390/412dp | ✅ |
| Remaining visual limitations | ✅ |

**Fidelity is not claimed without local rendering and device review.** The Arena workspace
cannot render Flutter, so no phase may assert pixel accuracy. The owner verifies visuals.

---

## 4. Reference fidelity scoring (proposed, for owner use)

A simple scale the owner can apply when reviewing a screen on device:

| Score | Meaning |
|---|---|
| **5 — Indistinguishable** | Cannot tell the implementation from the reference at arm's length. |
| **4 — Premium equivalent** | Minor differences (spacing ±2dp, render angle) that do not reduce perceived quality. |
| **3 — Acceptable** | Structure correct, decoration weaker (e.g. temporary icon instead of custom). |
| **2 — Below standard** | Visibly cheaper: wrong shadow depth, generic icons, flat cards. **Reject.** |
| **1 — Off-brand** | Wrong palette, wrong type weight, wrong composition. **Reject.** |

Target for release: **no screen below 4.**

---

## 5. Asset honesty rules

1. An asset is **production-ready** only when its rights are documented in `asset_manifest.csv`
   and its visual quality has been reviewed by the owner.
2. An asset generated, rendered or sourced by us is **not** automatically production-ready.
3. If a required asset does not exist, the screen ships with a labelled temporary asset and the
   gap is reported — the quality bar is never lowered to hide the gap.
4. Owner-supplied assets are recorded with provenance like any other.

---

## 6. Escalation

When a visual requirement cannot be implemented faithfully:

1. Stop and report the limitation. Do not silently substitute.
2. State what was attempted, why it fell short, and what would be required.
3. Provide the closest honest alternative and label it as such.
4. Wait for the owner's decision.

Silent visual downgrades are the single most damaging failure mode for this project,
because they are invisible in a passing build.
