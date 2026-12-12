# Home Screen — Phase 00 Visual Preview: Report

**Status:** delivered for owner approval. Phase 00 only. No Flutter code, no build, no analysis, no test, no emulator, no ZIP.
**Date:** 2026-12-12

---

## 1. What to open

| File | What it is |
|---|---|
| `docs/design/previews/home-screen-preview.html` | **The deliverable.** Self-contained: all four of your WebPs, the reference crop and Manrope 400–800 are inlined as data URIs. Renders with no network. 8 sections. |
| `docs/design/previews/exports/home-390-production@3x.png` | Home at 390 × 844dp, empty Recent Projects (the state that ships on a fresh install). |
| `docs/design/previews/exports/home-390-mockdata@3x.png` | Same, Recent Projects populated — labelled mock data. |
| `docs/design/previews/exports/home-320@3x.png` | Compact 320dp. |
| `docs/design/previews/renders/section-01…08.png` | Each section of the HTML as a flat PNG at 2×. |
| `docs/design/previews/renders/home-preview-fullpage.png` | The whole sheet, 1500 × 7529. |

Section order: 1 complete 390dp (both states) · 2 compact 320dp · 3 side-by-side with your reference · 4 Option A vs Option C · 5 cards enlarged · 6 temporary logo · 7 measurements · 8 what this does not prove.

The PNGs were produced by rendering the HTML in headless Chromium. They are screenshots of a web page, nothing more.

---

## 2. Your assets — used as supplied

`hero-find-a-part.webp`, `hero-fabricate.webp`, `hero-diagnose.webp`, `project-thumb-reducer.webp`. Nothing regenerated, redrawn, replaced or simplified. Re-encoded to WebP q92 only so they could be inlined; the full 600 × 600 (400 × 280 for the thumb) resolution is present in the render.

What I measured on your files, and what the preview therefore shows:

| | Bearing | Reducer | Motor | Thumb |
|---|---|---|---|---|
| True alpha cut-out | 50.1% transparent | 50.8% | 51.7% | 57.7% |
| Right-hand transparent padding | 78px / 13.0% | 38px / 6.3% | 36px / 6.0% | — |
| Edge halo on the blue gradient | none | none | none | — |

---

## 3. Fidelity to your reference — measured, not asserted

Reference geometry was re-measured from the 2× Home crop: card bands at y 129–208 / 215–291 / 297–374, card x 12–232, so card = 221px wide, 79–80px tall, 7px gaps, scale ≈ 0.669 px/dp. That gives card ≈ 330dp × ~117dp, gap ~10dp, margin 16dp, radius ~18dp. Those are the numbers in the preview.

**Checks passed:** header (mark + two-line wordmark + tagline), bell with red badge and settings gear, pill search, three blue cards with the 135° gradient and 18dp radius, Recent Projects heading with View All, selected tab as a solid graduated blue chip with white icon *and* white label, inactive nav in readable navy `#2A3A50`.

**One deliberate delta, stated on the sheet:** your reference bleeds the artwork off the card's right edge and lets the card radius crop it. Your exports are centred cut-outs with 6–13% padding, so at a contain fit they sit further inside the card. Section 4 exists to resolve that.

**Two things I corrected after looking at the first render**, rather than shipping them:
- The card chevron sat on top of the motor. Your reference has no chevron on the task cards, so it is gone.
- Card height was 124dp, closer to 132dp than the 117dp measurement. Corrected, which also brought the empty state fully inside 844dp instead of clipping the button.

---

## 4. Option A vs Option C

Both panels use your bearings file untouched. Only the crop window and scale differ.

- **Option A — contain, as supplied.** Subject fills ~74% of a 132dp slot. Nothing can ever be clipped. Slightly quieter than the reference.
- **Option C — scaled ~16% and pushed right.** Matches your reference's composition on the bearing, and costs no mechanical detail: the 13% right-hand padding is empty alpha, so the "bleed" eats nothing.

**But Option C is not safe on all three cards yet.** At a 172dp slot the reducer has ~11dp and the motor ~10dp of safe bleed before the rolled rim and the fan cowl start clipping. I have not forced it and I will not ship a clipped motor.

**Re-export request (only if you want Option C):** re-export `hero-fabricate` and `hero-diagnose` from their 1254 × 1254 natives with the subject shifted left ~8% of frame width, ≥18% transparent headroom on the right, delivered at 700–800px. Framing only — no pixel content needs redrawing. `hero-find-a-part` needs nothing.

Until then my recommendation is **Option A**, which is what sections 1–3 use.

---

## 5. Temporary logo — clearly marked, not approved

`logo-mark.svg` is listed in your manifest but **is not in the workspace** (verified by a full-filesystem search earlier). The mark in the preview is an inline SVG I drew to echo the gear-ring-around-a-crescent in your showcase raster. It is tagged TEMPORARY on the sheet and shown at 38 / 26 / 20 / 14dp.

My honest read: at 14–20dp the inner crescent collapses into a blob and the outline dominates. A plain gear is also a weak differentiator. If you send the real vector I will assess it properly; if it is built the same way I would recommend a small-size simplification.

---

## 6. Typography

Manrope 400/500/600/700/800 is embedded as base64 WOFF2 (SIL OFL 1.1), so what you see is the real Manrope, not a system fallback. Verified in the render: all five faces report `loaded` and `font-family` resolves to Manrope.

---

## 7. Mock data

`Reducer R-204` and `Hopper H-110` appear **only** in the populated variant, which is captioned MOCK DATA and states that production shows saved projects only. The production-truth screen shows the empty state. No invented project will ship.

---

## 8. What this preview does not prove

A static HTML render is evidence of composition and asset quality. It is **not** evidence of:

- Flutter rendering, layout behaviour, or text scaling at 200%.
- Accessibility — no contrast audit, screen-reader order, tap-target or focus-state check has been run.
- Behaviour on real Android devices, gesture insets, safe areas, OEM font fallback.
- Performance — gradient shader cost, image decode, scroll frame times.
- That the four assets are licensed for redistribution (blocker B8 still open).

None of these are claimed anywhere on the sheet, and section 8 says so in the preview itself.

---

## 9. Open questions for you

1. **Framing:** accept Option A for Batch 1, or hold Batch 1 for the two re-exports so Option C can be used on all three cards?
2. **Logo:** send `logo-mark.svg`, or accept a text-only wordmark in the header for the first build?
3. **Commit permission:** confirm the four assets may be committed to the repo.

Stopping here for your approval. Phase 01 not started.
