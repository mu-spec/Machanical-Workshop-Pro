# Design Decisions — Phase 00

Each entry records a decision, the reasoning, and what it costs. These are the decisions
that all later phases must respect unless the owner formally reopens them.

---

## ⚠ SUPERSEDED — VISUAL DIRECTION REJECTED BY OWNER (2026-12-12)

**Owner decision:** Concepts A (Precision Workshop), B (Blueprint Sheet) and C (Dark Instrument)
are **rejected** as insufficiently premium. They are retained in the repository as research
artefacts only and must **not** be implemented.

**Still in force:** all architecture, token *structure*, spacing discipline, component
specifications, screen inventory, archetypes, module organisation, icon-rule intent,
accessibility rules and research findings.

**Not in force:** every colour value, typeface choice, and the look of the three concepts.

**Blocker:** production visual design is **externally sourced**. No UI implementation may begin
until the owner supplies approved high-fidelity references. See `docs/design/design_status.md`.

The D-00-xx entries below are preserved unmodified for the record. D-00-01 is marked VOID.

---

## D-00-01 · ~~Adopt Concept A (Precision Workshop) as the proposed direction~~ — STATUS: VOID (rejected by owner 2026-12-12)

> Retained for the record only. The recommendation below is **void**. Concept A was rejected
> as insufficiently premium; production visuals will come from owner-supplied external
> references. The reasoning is kept because the *criteria* it used (daylight legibility,
> imagery ROI, accessibility risk, API 24 technical risk) remain valid tests to apply to the
> incoming design.

**Decision:** Recommend the PRD's own direction — light canvas, hairline borders, photography-led hero, one primary action per screen — over Concept B (Blueprint Sheet) and Concept C (Dark Instrument).

**Why:**
- Daylight legibility. A workshop phone is used under strong overhead light with a smudged screen. Light-on-dark loses contrast badly in that condition; dark-on-light holds.
- The PRD requires six photographic hero renders. They do real work only in A. In B the art direction is line-art; in C the photographs fight a near-black palette.
- Lowest accessibility risk. AA contrast is comfortable, and a spacious light layout survives 200% text scaling without re-engineering.
- Lowest technical risk on API 24 hardware: plain Material 3 surfaces, predictable rendering, no custom shader or glow.

**Cost / accepted weakness:** reads as "safe" rather than striking; less distinctive in a store screenshot than C.

**Borrowed from the rejected concepts:** B's mono micro-labels, hairline list separators, numbered tool groups and ruler motif become *detail*. C's amber unit suffix and high-contrast mono result treatment are adopted. A dark theme is explicitly deferred.

---

## D-00-02 · Vendor Phosphor rather than depend on `phosphor_flutter`

**Decision:** Copy Phosphor Regular + Fill TTF files into `assets/fonts/`, declare icon code points in one `AppIcons` class, and register the MIT notice via `LicenseRegistry`.

**Why:** `phosphor_flutter` subclasses `IconData`, which became `final` in current Flutter — the package fails to compile on recent SDKs. Vendoring removes a build-breaking dependency, keeps tree-shaking, and gives a single file to edit if the family is ever swapped.

**Cost:** we own the code-point table and must capture TTF checksums at vendoring for the manifest.

---

## D-00-03 · Bundle IBM Plex unmodified

**Decision:** Ship IBM Plex Sans (400/500/600) and IBM Plex Mono (400/600), subset to Latin + Latin-Ext + symbols, unmodified, with `OFL.txt`.

**Why:** OFL 1.1 expressly permits bundling in commercial applications. Keeping the fonts unmodified avoids the Reserved Font Name restriction on "Plex" entirely, so no renaming is needed.

**Cost:** subsetting produces a modified file. **Subsetting is a modification**, so either (a) ship full files and accept ~700 KB, or (b) rename internal font names when subsetting. **Recommendation: ship full Latin-only files unmodified** — simpler and unambiguous.

---

## D-00-04 · Exit from the split ABIs question

**Decision:** Record `arm64-v8a` only as locked per owner instruction, and state the consequence in the report rather than silently accepting it.

**Why:** ARM64-only excludes 32-bit devices. Combined with minSdk 24 this materially narrows reach in price-sensitive markets that are likely part of the target workshop audience. It is the owner's call, but it must be a *conscious* call.

---

## D-00-05 · Remove `INTERNET` from the manifest for Phases 01–07

**Decision:** No network permission at all until a phase genuinely needs it.

**Why:** The strongest possible proof of "offline by default" is an app that *cannot* phone home. It is also a defensible store-listing claim and removes an entire class of privacy questions.

**Cost:** no crash analytics, no remote config, no update check before Phase 10. Acceptable.

---

## D-00-06 · Five archetypes, not 62 bespoke screens

**Decision:** Every screen is one of five archetypes (task home, grouped index, input+action, result, artefact workspace) plus four canvas/viewer screens.

**Why:** Coherence at scale. A user learns the pattern once and it holds for calculators they have never opened. It also means Phase 03's 14 calculators share one template rather than becoming 14 designs.

---

## D-00-07 · Units rendered inside the field, never in the label

**Decision:** The unit is a trailing, muted, mono suffix inside the number field; the label names the quantity only ("Inner diameter", not "Inner diameter (mm)").

**Why:** It survives translation, it survives unit switching, and it removes the most common metric/imperial error in competitor apps — a number whose unit is implied by context.

---

## D-00-08 · Results get their own screen

**Decision:** Every tool output is a full screen with headline value, spec grid, Details disclosure and Save/Export. No toasts, no snackbars, no inline expansion.

**Why:** "Hidden results" is one of the observed competitor complaints. A result you can hold, screenshot and export is the product.

---

## D-00-09 · Absence over disclaimers

**Decision:** An unverified family, formula or fault tree does not appear in the UI at all. It is not shown greyed-out with "coming soon".

**Why:** PRD rule: unreviewed features are hidden in production, not shipped with a disclaimer instead of correctness. A disabled button implies imminent arrival and invites support questions about a capability that does not exist.

**Cost:** early builds look sparse. That is honest and correct.

---

## D-00-10 · No fifth navigation tab

**Decision:** Home · Tools · Projects · Library stay fixed. Settings lives in the Home header. Every future module must find a home inside these four.

**Why:** The PRD fixes this, and it is the main defence against the app becoming an unstructured calculator collection.

---

## D-00-11 · Prototype in HTML/SVG, not Flutter

**Decision:** Phase 00 screens are static HTML/CSS/SVG prototypes, delivered as a review document.

**Why:** The owner's rules forbid running any Flutter code in this workspace, so a Flutter prototype could not be shown or validated. HTML prototypes are exactly viewable, embeddable and revisable, and they map 1:1 onto the token file so Phase 01 can translate them mechanically.

**Cost:** a prototype is not a widget tree; Phase 01 will re-implement, not copy.

---

## D-00-12 · Generated renders are samples, not assets

**Decision:** The six renders are labelled direction samples in the manifest and marked `production_ready = NO`.

**Why:** The PRD requires owner-created 3ds Max work or properly licensed libraries, with author/source/licence/attribution per asset. Generated imagery cannot be represented as satisfying that contract, and pretending otherwise would corrupt the asset trail the PRD treats as a product feature.

**Cost:** Phase 01 may have no hero photography unless the owner licenses these samples or commissions a set.

---

## OWNER DECISIONS — APPROVED 2026-12-12

| ID | Decision | Effect on documentation |
|---|---|---|
| D1 | White-and-blue palette approved | `tokens.md` §1 becomes binding, not proposed |
| D2 | Manrope typography approved | `tokens.md` §2.1 |
| D3 | **Option A** — Manrope tabular numerals, no mono face | F-02 JetBrains Mono marked NOT ADOPTED |
| D4 | Material Symbols Rounded + custom mechanical pictograms for specialised tools | `tokens.md` §5 |
| D5 | Error colour pair approved (`#FBE7E6` / `#B42318`) | `tokens.md` §1.3 |
| D6 | Light theme only; **hide** the Appearance row; no dead controls | `tokens.md` §9 |
| D7 | Uncovered screens designed and approved during their own implementation phase | Replaces the earlier "propose all 45 up front" plan |
| D8 | Owner supplies artwork externally; no inferior placeholders as final | `phase-01-asset-request.md` |
| D9 | Package ID `com.mwp.workshop` approved | `architecture.md` §9 |

### Typography corrections (owner-specified)
Screen title 24–26 · task-card heading 24 · tool/list heading 15–16 · body 15 · subtitle 14 ·
input label 14 · input value 16 · unit 12–13 · nav label 12 · major result ~28.
Applied in `tokens.md` §2.2 with a before/after table.

### Navigation corrections (owner-specified)
Solid/graduated blue selected tab with **white icon and white label**; readable navy for inactive
destinations; no weak inactive colour; no generic icon-only pill. Home · Tools · Projects · Library
preserved. Applied in `tokens.md` §6 and `component_specifications.md` C013.
