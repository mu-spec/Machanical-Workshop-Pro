# Design Status — Phase 00 outcome

**Date:** 12 December 2026
**Status:** ✅ **FINALISED.** Approved visual references received and analysed. White-and-blue
system extracted. Awaiting owner approval of proposed tokens and asset decisions before Phase 01.
**Superseded header below retained for history — see §7 for the current state.**

---

## 1. Owner decision (verbatim intent)

| Statement | Effect |
|---|---|
| "Technical architecture and application organization are approved in principle." | `docs/architecture/architecture.md`, the module organisation and navigation are **approved**. |
| "I reject the current visual design concepts… too generic… do not meet my premium UI/UX expectations." | Concepts A, B and C are **rejected**. Not to be implemented. |
| "Preserve all existing Phase 00 documentation, architecture, functionality and research." | Nothing is deleted. Rejected work is retained as research record. |
| "Do not create further UI concepts at this stage." | **No new concepts, no revisions, no alternative palettes.** Zero UI ideation. |
| "I will provide externally designed, approved high-fidelity visual references for implementation." | Production visuals are an external input. We implement, we do not design. |
| "Do not start Phase 01… wait for my approved visual design references." | Project is **held**. |

---

## 2. What is now APPROVED and frozen

| Asset | Location | Status |
|---|---|---|
| Technical architecture | `docs/architecture/architecture.md` | ✅ Approved in principle |
| Module organisation / four-verb model (Identify · Fabricate · Diagnose · Engineer) | review doc §09 | ✅ Approved |
| Navigation structure (Home · Tools · Projects · Library; settings in header) | review doc §09 | ✅ Approved |
| Five layout archetypes + screen inventory (62 screens) | `docs/design/screen_inventory.md` | ✅ Approved (structure only) |
| Technical validation matrix | review doc §13 | ✅ Approved |
| Platform lock (minSdk 24, arm64-only, targetSdk 36) | review doc §12 | ✅ Approved |
| Research findings and competitor failure→rule mapping | review doc §01 | ✅ Retained |
| Icon *rules* (one family, 24dp grid, 48dp targets, semantic labels, no emoji) | `docs/design/tokens.md` §5 | ✅ Retained — family TBD |
| Spacing scale (8dp grid, 20dp margins), radii, motion durations, component geometry | `docs/design/tokens.md` §3,4,6,7 | ✅ Retained as defaults, subject to reference override |
| Accessibility rules (AA contrast, 200% scaling, status never colour-only) | `docs/design/tokens.md` §1, review doc §14 | ✅ Retained — non-negotiable |

---

## 3. What is now VOID and must not be implemented

| Asset | Status | Note |
|---|---|---|
| Concept A — Precision Workshop | ❌ Rejected | Do not build |
| Concept B — Blueprint Sheet | ❌ Rejected | Do not build |
| Concept C — Dark Instrument | ❌ Rejected | Do not build |
| Colour palette `#F4F6F5 / #12665F / #B65B22 / #192C35` | ❌ Not approved | Reference only; may be replaced entirely |
| IBM Plex Sans / Mono as the app typeface | ❌ Not approved | Font choice reopens with the references |
| The HTML prototypes | ❌ Reference only | Never to be translated into Flutter |
| Six render samples as art direction | ❌ Rejected as direction | Not to drive any production asset |

**Preserved on disk, clearly marked.** Existing Phase 00 documentation stays intact per instruction — `design_decisions.md` carries a SUPERSEDED banner and `tokens.md` will carry the same header, so no future phase can mistake rejected visuals for approved ones.

---

## 4. What unblocks implementation

When you have the external design, the following are the only things I will need to implement against it faithfully. Anything missing becomes a written question, not a guess.

| # | Input | Why it is needed |
|---|---|---|
| 1 | **High-fidelity references** | Screen images per screen in the inventory — PNG/PDF/Figma export. Raster is fine; I read pixels. |
| 2 | **Coverage list** | Which of the 62 screens the references cover. Uncovered screens will follow the approved archetype until drawn. |
| 3 | **Colour values** | Hex or swatch per role (background, surface, primary, text primary/secondary, border, error, success, warning). If the references are images only, I will sample them and submit the extracted palette for your confirmation before implementing. |
| 4 | **Typeface names + licence** | Family, weights used, and whether they are bundled, licensed, or mapped to a fallback. A premium face without a redistribution licence cannot ship. |
| 5 | **Icon family** | Which set the references use. If it is not Phosphor, I need the package and its licence — the icon-rule intent (one family, semantic labels) still applies. |
| 6 | **Imagery spec** | Whether the references contain mechanical renders, and who owns them. Current imagery rights remain **blocker B4**. |
| 7 | **Component states** | If drawn: pressed, disabled, error, empty, loading. If not drawn, I will derive them from the token structure and flag them for review. |
| 8 | **Spacing/density preference** | If the reference is denser or airier than the 8dp/20dp default, say so — I will re-derive the scale rather than override values ad hoc. |

---

## 5. How I will translate a reference into Flutter (no redesign)

1. **Extract, don't interpret.** Pull exact colours, sizes, radii, and type metrics from the reference.
2. **Map to tokens.** Rebuild `tokens.dart` from the extracted values, replacing the rejected palette. No value enters code that is not in the token file.
3. **Rebuild the five archetypes** in the new visual language — one component library, reused across all 62 screens.
4. **Submit a token sheet + one rendered screen for confirmation before building the rest.** A single early check costs minutes; 62 wrong screens costs weeks.
5. **Report gaps in writing.** Any state the reference does not define — error, empty, 200% text, 320dp — is listed for your decision rather than invented silently.

Design decisions stay yours. I will not "improve" the reference.

---

## 6. Current project state

| Item | State |
|---|---|
| Phase 01 | **Not started** — held pending references |
| Flutter code | None exists |
| Builds / APK / AAB | None |
| Analyze / test / emulator | Not run |
| New UI concepts | None created, per instruction |
| Documentation | Preserved in full; rejected visuals marked |

**Holding. No further work until the approved references and instructions arrive.**


---

## 7. UPDATE — 2026-12-12, approved references received

The owner supplied `uploads/Mechanical Workshop Pro UI Showcase.png` (13 screens) and approved it
as the **primary visual source of truth**. Concepts A/B/C stay rejected.

### Now approved and extracted
| Item | Location |
|---|---|
| Reference analysis, visual DNA, per-screen spec, coverage map | `docs/design/approved_visual_references.md` |
| White-and-blue token system (proposed values) | `docs/design/tokens.md` |
| Binding quality rules and prohibited practices | `docs/design/visual_quality_contract.md` |
| 24 reusable component specifications | `docs/design/component_specifications.md` |
| 58-row asset inventory with licences | `docs/design/asset_manifest.csv` |
| External production request with full art direction | `docs/design/asset_production_requirements.md` |
| Drift analysis vs. the rejected direction | `docs/design/reference_comparison.md` |
| Coverage mapping (13 of 62 screens) | `docs/design/screen_inventory.md` |
| Phase 01 plan | `docs/planning/phase-01-plan.md` |
| Rejected teal tokens, archived | `docs/design/superseded/tokens-v1-teal-SUPERSEDED.md` |

### Still not approved — needs the owner
1. Exact hex values (sampled from a compressed PNG — see `tokens.md` note).
2. Manrope as the typeface; Option A (tabular figures) vs Option B (+ JetBrains Mono).
3. Material Symbols Rounded as the icon family.
4. Error-state colour (not present in the reference).
5. Light-only for Phase 01 (no dark reference supplied).
6. The 45 screens with no reference — proposals required.
7. Production of the mechanical artwork (the blocking gap).


---

## 8. CLOSURE — 2026-12-12

Phase 00 closed. Home artwork received and verified. Implementation plan for the Home batch prepared.

| Deliverable | Location |
|---|---|
| Closure audit (PRD requirement-by-requirement) | `docs/design/phase-00-closure-audit.md` |
| Home batch implementation plan | `docs/planning/home-batch-plan.md` |
| Reconciled asset manifest (58 rows, owner rows merged) | `docs/design/asset_manifest.csv` |
| Supplied assets, staging copies | `assets/img/` |
| Composite verification evidence | `docs/design/references/_hero-on-gradient-check.png` |

**Open before Batch 1 can start:** logo SVG (B5) · artwork rights (B8) · framing decision · authorisation.
