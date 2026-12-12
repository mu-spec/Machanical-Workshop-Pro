# Reconciliation & Correction Record — 2026-12-12

Every discrepancy you flagged, what caused it, what was wrong, and what is now true.
Nothing here is a defence; it is a repair log.

---

## 1. The 58 versus 62 asset count

### What happened
Two different things were being counted as if they were one number.

| Figure | What it actually is |
|---|---|
| **62** | The **screen** count — the inventory of application screens across Phases 01–09. **Nothing to do with assets.** |
| **58** | The **asset manifest row count** — distinct production asset *entries*. |

The two numbers collided in my report because I wrote "62 asset rows" while describing a manifest
of 58. That sentence was simply wrong, and it is the reason the discrepancy reached you.

### What is now true
- **62 screens** — unchanged, in `docs/design/screen_inventory.md`.
- **58 asset manifest rows** — verified programmatically: 58 data rows × 18 columns.
- Asset rows are counted **per deliverable file**, not per screen. One asset can serve several
  screens (e.g. `A-08` serves Home, Projects and Project detail). Conversely, one screen needs
  several assets.

### Broken down
| Category | Rows |
|---|---|
| render | 26 |
| pictogram | 18 |
| glb | 4 |
| brand | 3 |
| font | 2 |
| icon font | 1 |
| package | 1 |
| texture | 1 |
| illustration | 1 |
| catalog dataset | 1 |
| **Total** | **58** |

### Phase split (new column `needed_in_phase`)
| Phase | Rows |
|---|---|
| 01 | 12 |
| 01 optional | 4 |
| 01-or-later | 1 |
| 02 | 8 |
| 03 | 19 |
| 07 | 1 |
| 08 | 6 |
| docs only | 6 |
| not adopted | 1 |

**Of the 12 Phase-01 rows, only 4 are build-blocking.** Stated plainly so the scope of the request
is not mistaken for the size of the manifest.

---

## 2. Incorrectly labelled reference crops

### Two genuine defects, both now fixed

**Defect A — wrong crop boundaries.**
The first crop pass divided the composite into six equal columns of 256 px and seven of 219 px.
The phones are actually **~244 px and ~222 px wide** with dark gutters between them. The result
was that several crops were shifted, clipping content off one edge and including gutter or
neighbouring-phone pixels on the other. The worst affected were the right-hand crops
(`11-3d-viewer`, `12-material-library`, `13-settings`), where the layout was visibly offset.

Fixed by detecting the 13 phone regions with connected-component analysis on bright screen areas
and cropping to those exact bounds. Verified: each crop contains exactly one screen, no crop spans
two phones, nothing is truncated mid-content.

**Defect B — misnamed file.**
`06-project.png` was in fact the **project detail** screen, not the Projects list. Renamed
`06-project-detail.png`. The Projects list is, correctly, `09-projects.png`.

### Full corrected crop manifest

| File | Screen | Source bounds | Output |
|---|---|---|---|
| `01-home.png` | Home | 7,8 → 251,505 | 488×994 |
| `02-tools.png` | Tools & Utilities | 263,8 → 507,505 | 488×994 |
| `03-bearing-finder.png` | Bearing Finder | 519,8 → 762,505 | 486×994 |
| `04-matches.png` | Matches | 775,8 → 1018,505 | 486×994 |
| `05-cut-plan.png` | Cut Plan | 1031,8 → 1274,505 | 486×994 |
| `06-project-detail.png` | Project detail | 1287,8 → 1529,505 | 484×994 |
| `07-bolt-thread.png` | Bolt & Thread Identifier | 6,525 → 228,1013 | 444×976 |
| `08-machine-doctor.png` | Machine Doctor | 238,525 → 458,1013 | 440×976 |
| `09-projects.png` | Projects | 468,525 → 690,1013 | 444×976 |
| `10-calculators.png` | Calculators | 699,525 → 925,1013 | 452×976 |
| `11-3d-viewer.png` | 3D Viewer | 935,526 → 1139,1013 | 408×974 |
| `12-material-library.png` | Material Library | 1149,526 → 1335,1013 | 372×974 |
| `13-settings.png` | Settings | 1344,526 → 1531,1013 | 374×974 |

---

## 3. Reference-to-screen mapping

Verified 1:1. Each of the 13 crops maps to exactly one named screen, and the mapping is recorded in
`approved_visual_references.md` §1 and §9.

One mapping deserves an explicit note, because it was previously vague:

| Crop | Screen shown | Not to be confused with |
|---|---|---|
| `06-project-detail.png` | A single project opened, showing its artefacts | `09-projects.png` — the **list** of projects |

---

## 4. Sampled versus derived colours

The token file previously listed a single hex table with no provenance. That was ambiguous, and
you were right to flag it: a sampled value is *evidence*, a derived value is *my judgement*, and
the two must not look identical.

Every colour now carries a provenance tag:

| Tag | Meaning | Example |
|---|---|---|
| **`S` SAMPLED** | Read from reference pixels via region median | `blue600 #0057B8` — CTA button fill |
| **`D` DERIVED** | Computed from samples by interpolation or a stated shift | `blue400 #3B82D6` — midpoint of blue500/blue200 |
| **`P` PROPOSED** | No counterpart in the reference | error pair |
| **`A` APPROVED** | A `P` value you have approved | `#FBE7E6 / #B42318` (D5) |

Counted: **31 sampled · 9 derived · 1 proposed-and-approved.**

A new token was added as a direct consequence of your navigation review: **`navInactive #2A3A50`
(SAMPLED)**. The previous `ink400 #8A97A9` was a derived value applied where a sampled one existed,
and it produced exactly the weak contrast you observed.

---

## 5. What was wrong, in my own words

| # | Defect | Severity | Cause |
|---|---|---|---|
| 1 | "62 asset rows" for a 58-row manifest | Reporting error | Two counts conflated in prose |
| 2 | Even-division crops clipping screen content | **Substantive** | Assumed uniform phone spacing instead of detecting it |
| 3 | `06-project.png` misnamed | Naming | Misread the screen during cropping |
| 4 | No provenance distinction in tokens | **Substantive** | Presented evidence and judgement identically |
| 5 | Inactive nav colour far too light | **Substantive** | Used derived `ink400` instead of sampling the reference |
| 6 | Nav described as icon-only pill | **Substantive** | Description did not match the reference image |
| 7 | Type ramp smaller than the reference | Substantive | Under-measured given the composite's scale |
| 8 | "2 assets production-ready" understated | Reporting | A third (F-01) is now approved, so the manifest read inconsistently |

Defects 2, 4, 5, 6 and 7 were all **me failing to look closely enough at the reference before
specifying it.** The fix in each case was to measure the image instead of describing my impression
of it.

---

## 6. Verification — what was and was not checked

### Actually performed
- Manifest parsed programmatically: **58 rows, 18 columns**, no malformed entries.
- Phone bounds detected by image analysis; all 13 crops regenerated and **visually inspected**.
- Crop dimensions measured and recorded.
- Colours re-sampled from specific regions with median filtering.
- Inactive nav labels sampled at `#193047`/`#171D37`/`#293951` → consolidated to `#2A3A50`.
- Active tab gradient sampled: `#076DD1` top → `#0359AF` bottom.
- Font and icon licences re-checked against published terms.

### NOT performed — and I will not claim otherwise
- **No font file has been downloaded, opened, or rendered.** Manrope's glyph coverage, hinting at
  12sp, and tabular-figure quality are **unverified**. The font is approved by name and licence,
  not by inspection.
- No icon font installed; Material Symbols Rounded rendering unverified.
- No Flutter project exists. No screen rendered at any width. 320dp and 200% text behaviour remain
  design assertions.
- Contrast ratios computed arithmetically, not tool-measured.
- No device, emulator, build, analyze or test of any kind.
- No asset supplied or received, so no asset licence file is held on disk.

---

## 7. Documentation updated by this correction

| File | Change |
|---|---|
| `tokens.md` | Rebuilt: provenance tags, corrected nav tokens, corrected type ramp, light-theme-only |
| `component_specifications.md` | C013 BottomNav replaced; type sizes raised |
| `approved_visual_references.md` | Crop correction notice, crop manifest, owner decisions D1–D9 applied |
| `asset_manifest.csv` | Rebuilt: 58 rows × 18 cols, `needed_in_phase` added, sample IDs renamed `P0-R*` |
| `phase-01-asset-request.md` | **New** — prioritised Phase 01 request |
| `design_decisions.md` | D1–D9 recorded as approved |
| `qa/phase-00.md` | Corrections appended |
| `CHANGELOG.md` | Correction entry |
