# Mechanical Workshop Pro — Master Design V4

**Status: coordinated design review candidate, not implementation authorization.**

Open `Master_Visual_Design.html` locally in Chrome or Edge. Expand any batch or search by screen name. Use the width and text-size controls. Review decisions and notes can be exported as JSON. Original Home screenshots and the owner-accepted onboarding V2 preview are preserved. The separate interactive onboarding HTML is in `references/`.

## Contents

- Master visual design — 93 navigable review views; 14 calculator input/result variants and eight fabrication-family editors inside shared templates.
- Screen inventory, design system, navigation flows, detailed screen specifications, asset manifest, and implementation roadmap.
- Existing mechanical artwork and original references for review. Asset licences and final technical render quality still require verification; no font binaries included.

## Scope and acceptance

Source: original 66 phase-table entries from `docs/design/screen_inventory.md`, supplemental Machine Doctor hub, Foundation V3 and 14 added supporting review views. The Foundation grouping expands its 11 entries into 23 review views; Home and onboarding references include combined or duplicate-state views. Count = 23 + 56 + 14 = 93. These are not 93 unique Flutter routes. No Phase 10 pricing, paywall or release decisions are made.

The HTML is a browser prototype, not Flutter source. Buttons that demonstrate an engineering workflow only navigate between preview states. Values, drawings, model geometry, diagnostic content, exports and record mutations are not validated engineering results. Project creation/edit/archive/delete inherited from Foundation are demonstration records only. Width/text-size checks use browser CSS, not native Flutter testing. Technical assets, final data/content review and responsive state completeness remain gates.

Do not replace the approved Home APK layout with any HTML approximation. Preserve no-fake-data and offline-first policy. Final owner sign-off must precede repository placement and implementation. Extract this package at the repository root after approval; it is structured under `docs/final-design/`. Do not overwrite existing source files or `app/assets/` automatically. Arena must read the final design docs and relevant approved assets before each assigned phase; no Arena builds/tests/analysis/emulator/ZIP. No Batch 2 implementation has been authorized.
