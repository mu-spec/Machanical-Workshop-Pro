# Home Screen — Refinement Pass (v2): Report

**Status:** delivered for owner approval. Phase 00 only. No Flutter code, no build, no analysis, no test, no emulator, no ZIP.
**Date:** 2026-12-12

---

## 1. What to open

| File | What it is |
|---|---|
| `docs/design/previews/home-screen-preview.html` | **The deliverable.** Self-contained: four assets, reference crop, v1 render and Manrope 400–800 all inlined. No network needed. Nine sections. |
| `docs/design/previews/exports/v2-home-390-production@3x.png` | Refined Home, 390 × 844dp, empty Recent Projects — the shipping state. |
| `docs/design/previews/exports/v2-home-390-mockdata@3x.png` | Same, populated — labelled MOCK DATA. |
| `docs/design/previews/exports/v2-home-320@3x.png` | Compact 320 × 768dp. |
| `docs/design/previews/renders/v2-section-01…09.png` | Each section as a flat PNG at 2×. |
| `docs/design/previews/renders/v2-fullpage.png` | Whole sheet, 1500px wide. |

Sections: 1 refined 390dp (both states) · 2 compact 320dp · 3 vs your approved reference · 4 **v1 vs v2** · 5 cards enlarged + gradient breakdown · 6 header/nav detail · 7 temporary logo · 8 measurements · 9 limits.

---

## 2. Your six asks, and what changed

### 1. Mechanical illustrations
All three retained, none regenerated. The old version sized every image to the same **frame**, which is wrong — your exports carry different transparent padding, so equal frames produce unequal subjects. v2 sizes by **visible subject height**:

| | v1 slot | v2 slot | v1 subject | v2 subject | change |
|---|---|---|---|---|---|
| Bearing | 132dp | 130dp | 115.7dp | 114.0dp | −1.5% (optical: round face reads big) |
| Reducer | 130dp | 142dp | 98.4dp | 107.4dp | **+9.1%** |
| Motor | 134dp | 146dp | 102.7dp | 111.9dp | **+9.0%** |

The motor is the largest gain, as requested. Each card now has its own right-hand offset (−9 / −5 / −2dp) tuned so the subject never touches the clipped edge, and measured text clearance is 84 / 52 / 55dp — no overlap anywhere. Card height went 117 → 120dp only, because the enlarged artwork needed the extra 3dp to avoid edge contact.

### 2. Card presentation
Five-stop ramp `#0C79D6 → #0A63BC → #064E9C → #023B7C → #012A5C` replaces the old three-stop, plus two restrained radial skims: a white 20% lift at the top-left where the text sits, and a navy 62% anchor at the bottom-right that grounds the artwork. A 17dp blueprint grid sits over the right two-thirds at 30% opacity, masked to vanish behind the title. A 1dp top chamfer highlight. Shadows are `drop-shadow` on the cut-out, so they follow the machine outline instead of being a rectangle.

No neon, no coloured bloom, no second accent hue, nothing outside the brand blue family. Section 5 of the sheet tabulates every layer and states what is deliberately absent.

### 3. Typography
Manrope kept, still embedded. Subtitle 11.5 → **12.5px** and 86% → **94% white**. Search placeholder `#8A97A9`/500 → **`#5A6B80`/600** — clearly readable while still secondary. Header tagline 10.5 → **11px**, one step darker. Card title 24 → 25px at 800 with tighter tracking. Nav labels 11 → **12px**.

### 4. Header
Logo 38 → 40dp in a 40dp box, wordmark 18 → 18.5px, tagline up and darker, icons 22dp at 1.8 stroke on 40dp targets. **The production screen carries no notification badge** — the badge appears only on the mock-data screen, to show the treatment.

### 5. Bottom navigation
Icons 20 → **23dp**. Tools is now a **wrench**, Library an **open book**. Selected chip unchanged: 180° `#076DD1 → #0359AF`, white icon *and* white label. Labels 12px, chip height 48dp inside a 50dp item, so the touch target comfortably clears 44dp.

### 6. Recent Projects
Organization unchanged. The empty state is reworked: 40dp tinted folder in a dashed ring, 15.5px heading, 12.5px body at higher contrast, and a **filled** primary button rather than the previous outline. On both 390dp and 320dp the whole first screen now fits with zero scrolling — verified: `scrollHeight === clientHeight` on every screen.

---

## 3. Honest notes on this pass

- The logo is now the real vector; section 7 is a size-ladder review of it.
- **Your reference is 2.04:1; a 390 × 844 screen is 2.16:1.** They cannot match pixel for pixel without stretching one. Section 3 shows both at 306dp and says so rather than cropping one to fake a match.
- v1 vs v2 in section 4 is a **true like-for-like**: both are screen-only crops of a 390 × 844dp render at 306dp.
- Three defects I found in my own render and fixed before delivering: the 320dp screen was clipping its empty-state button; the nav preview panel was rendering a nested `<nav>` that crushed three tabs into the left half; and the blueprint texture was heavy enough to read as a UI pattern at 0.5 opacity — dropped to 0.3.

---

## 4. Remaining genuine blockers

| # | Blocker | Effect |
|---|---|---|
| ~~B5~~ | ~~`logo-mark.svg` missing~~ | **CLOSED 2026-12-12** — final vector received and inlined. See `phase-00-closure-report-final.md`. |
| **B8** | Provenance/licence for the four AI-generated assets still pending | Blocks release, not development. Nothing here verifies rights. |
| **B9** | `project-thumb-reducer` is 400 × 280 — too small for a 160dp hero at 3× | Fine at 42dp thumbnail; needs a re-export before any large use. |
| **B10** | Android 16KB page alignment config | Not touched in Phase 00. |

Optional, not blocking: re-export `hero-fabricate` and `hero-diagnose` with ~8% more transparent headroom if you ever want the reference's right-edge bleed. Not needed for the composition shown here.

---

## 5. What this preview does not prove

Not claimed anywhere on the sheet: Flutter rendering, layout behaviour, text scaling at 200%, accessibility compliance of any kind, behaviour on real Android hardware, performance, or that the assets are licensed. Section 9 lists these; that requires your device and a separate audit.

---

## 6. Decision needed

Approve v2 as the Batch 1 Home design, or list the specific refinements still outstanding. Logo SVG still required before any header sign-off.

Stopping here. Phase 01 not started.
