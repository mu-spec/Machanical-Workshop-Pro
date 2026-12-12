# Phase 00 — Closure Report

**Date:** 2026-12-12
**Status:** design accepted in principle by owner. Phase 00 closed. Phase 01 authorised? **No — awaiting explicit authorisation.**
**Not performed, by instruction:** no `.dart`, no `pubspec.yaml`, no APK/AAB, no `flutter analyze`, no tests, no emulator, no runtime verification, no ZIP.

---

## 1. What was accepted

On 2026-12-12 the owner reviewed the rendered v2 Home screen and accepted, in principle: the overall design, the mechanical artwork, the blue gradients, the screen organisation, the typography and the professional presentation. The instruction was to **preserve this visual direction** and not redesign or regenerate the illustrations.

**Final logo received and applied.** `logo-mark.svg` — 1,182 bytes, sha256 `e42232661104e5bcfe5c9830f560716ad9899ff8810d29b427fa6bc107d705b5`, stored at `docs/design/assets/logo-mark.svg` and mirrored to `assets/img/logo-mark.svg`. Blocker **B5 is closed**.

---

## 2. Final logo — the assessment

The mark is a single-path gear ring with a wrench cut-out on a 100 × 100 viewBox, geometry inset to 3.58–96.42, solid `#0057B8`, even-odd fill so the ring is a true counter-form rather than a stroke.

Rendered live from the vector at 96 / 40 / 32 / 24 / 20 / 16dp in section 7 of the preview:

- **40dp — the header size: pass.** Gear teeth, ring gap and wrench head all resolve cleanly. Negative space between wrench and ring stays open. No bespoke small-size cut needed for the header.
- **32dp — compact header: acceptable.** The wrench head is legible but the shaft thickens optically.
- **16–20dp: the wrench degrades to a diagonal counter-form.** Fine as a favicon; not usable as a tap target or a nav icon.

Two honest observations, neither a defect:

1. The mark's geometry runs to the edge of its viewBox, so at 40dp the outer teeth touch the edge of the box. The optical gap to the wordmark therefore comes entirely from the flex gap. If you want slack, a viewBox of `-4 -4 108 108` adds 4 units without touching your geometry.
2. Solid `#0057B8` is the most saturated element on the light header. It sits in the same blue family as the wordmark (`#0B1B33`) and the selected chip (`#076DD1 → #0359AF`), so nothing clashes. I did not alter your colour.

The vector is inlined in all five headers on the sheet. Nothing on the sheet is a stand-in any more.

---

## 3. Changes made in response to final acceptance

| # | Change | Where |
|---|---|---|
| 1 | Final `logo-mark.svg` inlined in every header — production, mock, compact, enlarged detail, size ladder | Sections 1, 2, 6, 7 |
| 2 | Section 7 rewritten from "temporary logo, cannot be finalised" into a real size-ladder review with verdict | Section 7 |
| 3 | Compact card subtitle 11.5 → **12.5px**; type-floor copy corrected to match | Section 2, `.screen.compact` |
| 4 | Header note updated to state the logo is the real vector | Section 6 |
| 5 | "What this does not prove" corrected — the logo claim was inverted while the file was missing | Section 9 |
| 6 | Duplicated clause removed from the section 1 card-change callout | Section 1 |
| 7 | Phase 01 batch plan: R1–R8 recorded verbatim as acceptance criteria, with verification methods | `docs/planning/home-batch-plan.md` §11 |

---

## 4. Requirement R7 — external Cloudflare scripts

**Verified, not assumed.** Two independent checks:

- **Static:** the preview contains **no `<script>` tags at all**, and no occurrence of `cloudflare`, `cdnjs`, `jsdelivr`, `unpkg`, `googleapis`, `gstatic`, `integrity=` or `crossorigin`. Every image and font is a `data:` URI. The only `http://` string in the file is the SVG namespace `http://www.w3.org/2000/svg`, which is an identifier, not a fetch.
- **Runtime:** loaded with all non-`file:`/`data:` traffic intercepted and aborted — **zero blocked requests, zero console errors, 23/23 images decoded, Manrope resolved everywhere, no Times fallback.**

Any Cloudflare-issued script you saw came from the hosting layer around the preview, never from the file. The file is fully offline-safe.

---

## 5. Renders produced this pass

| File | Size |
|---|---|
| `previews/exports/v2-home-390-production@3x.png` | 1224 × 2820 |
| `previews/exports/v2-home-390-mockdata@3x.png` | 1224 × 2880 |
| `previews/exports/v2-home-320@3x.png` | 1170 × 2652 |
| `previews/renders/v2-section-01…09.png` | 2× per section |
| `previews/renders/v2-fullpage.png` | 1500 × 7919 |

Fit re-verified after the subtitle change: `.homescroll` scrollHeight == clientHeight on all five screens (609/609 at 390dp, 542/542 at 320dp 768dp-tall).

---

## 6. Blocker status at closure

| ID | Blocker | Status |
|---|---|---|
| B1 | Parts-catalogue licence | open — Phase 02+ |
| B2 | Technical reviewer | open |
| B3 | Formula sources | open |
| ~~B5~~ | ~~`logo-mark.svg` absent~~ | **CLOSED 2026-12-12** |
| B8 | Artwork provenance / usage rights | **open — mandatory before commercial release**, does not block development |
| B9 | `project-thumb-reducer` 400 × 280 too small for a 160dp hero at 3× | open — fine at 42dp thumbnail |
| B10 | Android 16 KB page alignment | open — config work, Batch 1 |

**Remaining Phase 01 entry requirement:** authorisation, plus confirmation the four assets may be committed to the repo (B8). Framing is settled as Option A.

---

## 7. What Phase 00 does not prove

A static HTML composition cannot demonstrate Flutter rendering, layout engine behaviour, 200% text scaling, TalkBack semantics, touch-target hit-testing, performance, or behaviour on real Android hardware. The owner's requirement that these be verified locally is correct and remains owner-side. Nothing in this report should be read as runtime verification, because none was performed.

Deferred by owner approval: graphical assets for every screen other than Home, to be produced within their own implementation batches. Full Master PRD scope is retained and nothing has been descoped.

---

---

## 9. Correction — compact subtitle measurement (raised by owner)

The owner measured the compact card subtitle at **10.7px**, not the 12.5px my earlier report claimed. **The owner was right; my report was wrong.**

Cause: the compact screens carried a hard-coded inline `font-size:10.7px` on each `.sub` element, inherited from the generator. Inline styles beat the `.screen.compact .card .sub{font-size:12.5px}` rule I had added, so the CSS change never took effect on that frame. My verification at the time measured `scrollHeight`/`clientHeight` fit, which passed, and I did not re-read the computed font size after editing — the edit appeared to work because the CSS rule was present.

Fixed: all three inline declarations now read 12.5px, verified by computed style (`12.5px` × 3) with the screen still fitting at 542/542. The Flutter implementation uses 12.5 logical px as the value of record and does not depend on this file.

## 10. State

Phase 00 is closed. The v2 Home design and the final logo are the approved baseline. Phase 01 has not started, no Flutter artefacts exist in this workspace, and no build or analysis has been run.

**Awaiting explicit authorisation to begin Phase 01 Batch 1.**
