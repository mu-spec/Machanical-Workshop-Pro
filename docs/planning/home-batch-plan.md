# Phase 01 · Batch 1 — Home Screen Implementation Plan

**Status:** planned, NOT started. Awaiting explicit owner authorisation.
**Scope:** the Home screen and only the technical foundation it requires.

---

## 1. Definition of done

A user launches the app, sees the Home screen matching the approved reference, taps one of the three
task cards, and arrives at an honest "not yet available" state. Recent projects shows the user's real
projects, or a designed empty state. Nothing is faked.

---

## 2. What is built in this batch

| # | Item | Notes |
|---|---|---|
| 1 | Project skeleton | `pubspec.yaml` pinned, analysis options, Gradle, minSdk 24, arm64-v8a, targetSdk 36, `com.mwp.workshop` |
| 2 | Theme layer | `tokens.dart` + `MwpTheme` (`ThemeExtension`). No colour literal anywhere else. |
| 3 | Fonts | Manrope 400/500/600/700/800 bundled, `OFL.txt`, `LicenseRegistry` entry |
| 4 | Icons | `material_symbols_icons`, subset at build |
| 5 | Home screen | Header, search field, three task cards, Recent Projects section, bottom nav |
| 6 | The 5 components Home needs | `TaskCard`, `SearchField`, `BottomNav`, `AppBar`, `EmptyState` |
| 7 | Drift schema v1 | `projects`, `app_settings` only — the minimum Home needs |
| 8 | Project repository | create, list, rename, archive, delete (soft) |
| 9 | Home wiring | Recent Projects reads from Drift via a `StreamProvider` |
| 10 | Router | `StatefulShellRoute`, four destinations; three of them render the honest stub |
| 11 | Placeholder destinations | See §5 — explicit "not in this build" states |
| 12 | Tests **written, not run** | Domain + widget + golden files for the Home screen |
| 13 | Asset integration | 3 heroes + thumbnail committed to `assets/img/`, recorded in the manifest |

---

## 3. What is explicitly NOT built

No Tools screen content, no Library, no Settings screen, no search results, no backup/restore, no
onboarding, no attachments, no bearing catalog, no calculators, no fabrication, no diagnostics.

Those arrive in later batches. **Nothing from them appears in the UI as a dead control.**

---

## 4. Home screen — exact composition

```
┌─────────────────────────────────────────────┐
│ [logo] Mechanical Workshop Pro      🔔  ⚙  │   header, 56dp
│        Design · Fabricate · Diagnose        │   19/800 + 11/500
├─────────────────────────────────────────────┤
│  ⌕  Find a part, tool or calculation        │   search pill, 52dp
├─────────────────────────────────────────────┤
│ ╔═════════════════════════════════════════╗ │
│ ║ Find a Part                             ║ │   TaskCard, 132dp
│ ║ Bearings · Fasteners                    ║ │   gradient 135°
│ ║ Seals · Standard Parts        [bearing] ║ │   artwork 112dp right
│ ╚═════════════════════════════════════════╝ │
│ ╔═════════════════════════════════════════╗ │
│ ║ Fabricate                               ║ │
│ ║ Patterns · Developments      [reducer]  ║ │
│ ║ Reducers · Transitions                  ║ │
│ ╚═════════════════════════════════════════╝ │
│ ╔═════════════════════════════════════════╗ │
│ ║ Diagnose                                ║ │
│ ║ System Checks · Faults        [motor]   ║ │
│ ║ Maintenance                             ║ │
│ ╚═════════════════════════════════════════╝ │
│                                             │
│  Recent Projects              View All  ›   │   16/700 + link
│  ┌───────────────────────────────────────┐  │
│  │ 📄 Reducer R-204                    › │  │   real project only
│  │    Cut plan · 3 parts                 │  │
│  └───────────────────────────────────────┘  │
├─────────────────────────────────────────────┤
│   [Home]    Tools    Projects    Library    │   active = solid blue tab
└─────────────────────────────────────────────┘
```

Scrollable as a whole. At 320dp: card artwork shrinks to 96dp, cards remain 118dp tall, nothing
compresses.

---

## 5. How unavailable features are presented — no fake functionality

This is the question the owner asked to have explained, so it is answered in full.

### 5.1 The three task cards are real navigation, not decoration

Each card navigates to a real screen. That screen states, truthfully, what exists in this build.

**`Find a part` → Identify landing (stub)**

```
┌─────────────────────────────────────────────┐
│ ←  Find a part                              │
│                                             │
│         [bearing artwork, muted]            │
│                                             │
│   Part identification isn't available yet.  │
│                                             │
│   It needs a verified parts catalog, which  │
│   isn't licensed yet. Built in Phase 02.    │
│                                             │
│            [ Back to Home ]                 │
└─────────────────────────────────────────────┘
```

- **No disabled fields.**
- **No "coming soon" badge on the Home card itself** — the card works; it opens something honest.
- The wording is plain and short. It tells the user *why*, in one line.

**`Fabricate` → Fabrication landing (stub)** — same pattern, Phase 04.
**`Diagnose` → Doctor landing (stub)** — same pattern, Phase 07.

### 5.2 Why not just hide the cards

Because the Home screen's composition is part of the approved design, and three cards is a hard
requirement. Removing them would leave an empty dashboard — which the quality contract prohibits
as "excessive unused screen space". The cards stay; the destinations are honest.

### 5.3 What is never done

| Prohibited | Why |
|---|---|
| Showing sample projects (Reducer R-204, Hopper H-110, Duct Elbow E-90) | Would be fabricated user data. They are mockup placeholders. |
| A "demo mode" toggle | Invents state the user doesn't own |
| Disabled buttons on Home | Dead controls; prohibited |
| A "coming soon" list screen | Turns the app into a roadmap, not a product |
| Fabricated part numbers, ratings, percentages | Invented engineering data |
| Fake "no results found" on search | Search is not in this batch; the pill is read-only and opens a stub |

### 5.4 Recent Projects — the honest empty state

**When the user has no projects** (a fresh install):

```
        [ghosted line-art of a folder, 8% opacity]

        No projects yet

        Projects hold your parts, designs, cut
        plans and quotes in one place.

        [ Create your first project ]        ← secondary button
```

- Exactly one action.
- No invented project rows.
- `View All` is hidden when there are no projects (nothing to view).

**When the user has projects:** one row, the most recently opened, showing its real name and a real
artefact summary derived from its actual contents. If the project has no artefacts yet, the subtitle
reads "No artefacts yet" — not "Cut plan · 3 parts".

### 5.5 Bottom navigation — three honest destinations

Tools / Projects / Library render a single, consistent stub:

```
              [ghosted line-art]

        Tools arrive in the next batch

        This build covers the Home screen only.

        [ Back to Home ]
```

Tapping a nav destination and finding a truthful statement is better than finding a blank screen,
and far better than finding fake content.

### 5.6 Search

The pill is present because the reference has it and it is part of the approved composition. In this
batch it is **read-only**: tapping opens a stub stating search arrives with the Tools batch. It does
not accept text, so it cannot produce a misleading empty result.

---

## 6. Data model — minimum for Home

```sql
CREATE TABLE projects (
  id            TEXT PRIMARY KEY,      -- UUIDv7
  name          TEXT NOT NULL,
  code          TEXT,
  status        TEXT NOT NULL DEFAULT 'draft',
  notes         TEXT,
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  last_opened_at INTEGER,
  deleted_at    INTEGER,
  version       INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE app_settings (
  id          INTEGER PRIMARY KEY CHECK (id = 1),
  unit_system TEXT NOT NULL DEFAULT 'metric',
  decimals    INTEGER NOT NULL DEFAULT 2
);
```

`last_opened_at` exists solely so Recent Projects can order honestly.

No `customers`, `attachments`, `quotes` yet — they arrive with the batches that use them. Adding a
table a screen doesn't read would be speculative.

---

## 7. Components — build order

1. `AppBar` (C014) — header with logo, wordmark, two actions
2. `BottomNav` (C013) — corrected spec, solid blue active tab
3. `SearchField` (C005) — pill, read-only this batch
4. `TaskCard` (C001) — gradient, artwork bleed, press state
5. `EmptyState` (C020) — ghosted art, one action
6. `PlaceholderScreen` — the honest stub, one component reused for all four destinations

Each is built to the full specification now, so later batches reuse them unchanged.

### 7.1 TaskCard artwork integration — measured decisions

Based on the asset audit:

| Parameter | Value | Reason |
|---|---|---|
| Slot | 112 × 112dp, right-aligned, 8dp inset | Supplied art is centred with padding, unlike the reference's bleed |
| Fit | `BoxFit.contain` | Never clip the motor shaft or bearing rim |
| `cacheWidth` | `(112 × devicePixelRatio).round()` | Avoids decoding 600px into a 112dp box |
| Displacement per card | −4dp vertical nudge on `Fabricate` | Its subject is wider than tall; equalises optical weight |
| Rendering | transparent WebP, no backdrop box | Verified alpha |

Recorded honestly: **the artwork will sit slightly more inset than the owner's reference**, because
the supplied exports are centred squares rather than right-bleeding compositions. Closing that gap
needs re-crops from the 1254×1254 natives (option C in the closure audit §3.5). I am not padding or
stretching the art to fake it.

---

## 8. Tests written but not executed

| Test | Type | Purpose |
|---|---|---|
| `units_test.dart` | unit | mm↔in exactness, storage vs display rounding |
| `project_repository_test.dart` | unit (in-memory Drift) | create / rename / archive / delete / soft-delete |
| `home_recent_projects_test.dart` | widget | empty state vs populated state |
| `home_layout_320_test.dart` | widget | no overflow at 320dp |
| `home_text_scale_200_test.dart` | widget | no clipping at 200% |
| `home_golden_test.dart` | golden | the five Home states |
| `nav_state_test.dart` | widget | active tab, semantics |

**Written only. Not run.** `flutter analyze` and `flutter test` are prohibited in this workspace;
execution belongs to the owner's PC.

---

## 9. Manual QA checklist (owner-side)

1. Clean install, airplane mode → Home renders with 3 cards.
2. Tap each card → honest stub, Back returns to Home.
3. Recent Projects shows the empty state on first launch.
4. Create a project → it appears in Recent.
5. Force-close, reopen → project persists.
6. Delete the project → empty state returns.
7. Rotate to landscape → no overflow.
8. Text scale 200% → no clipping.
9. TalkBack → cards announce title and subtitle as one control.
10. 320dp device or emulator → no horizontal overflow.
11. Compare against `references/crops/01-home.png`.

---

## 10. What I need to start

| # | Item | Status |
|---|---|---|
| 1 | Explicit authorisation to begin Phase 01 Batch 1 | ⛔ required |
| 2 | `logo-mark.svg` | ✅ **received 2026-12-12** — 1,182 bytes, sha256 `e4223266…`, approved in principle with v2 |
| 3 | Confirmation the 3 heroes + thumbnail may be committed to the repo | ⛔ required (AI provenance, B8) — usage-rights review mandatory before commercial release |
| 4 | Decision on artwork framing: A (contain, as-is) or C (re-crop for bleed) | ✅ **settled as A** with per-asset tracing, approved in principle with v2 |
| 5 | Tools pictograms | ✅ deferrable — not used in this batch |

Item 3 is the only genuine blocker left. Authorisation is the only action item.


---

## 11. Binding requirements from final design acceptance (2026-12-12)

These were set by the owner at Phase 00 final acceptance. They are acceptance criteria for this batch,
not suggestions. Each has a stated verification method, because "support 200% text scaling" is a claim
that must be *demonstrated*, not asserted.

| # | Requirement | How it is verified in Batch 1 | Notes on what changes from the static preview |
|---|---|---|---|
| R1 | **Minimum 48dp interactive touch targets**, including header actions and Create Project | Measured widget tests on `RenderBox` size for every tappable, plus a lint-style assertion in `nav_state_test.dart` | The v2 preview shows 40dp icon buttons and an 8dp-separated 40dp Create Project button drawn at design scale. Implementation wraps the 22dp icon in a 48dp `IconButton` with `constraints: BoxConstraints(minWidth: 48, minHeight: 48)`. Create Project becomes a 48dp-minimum `FilledButton` with 20dp horizontal padding. Visual size is preserved; the *hit* box grows. This is the single largest deviation between the still and the build, and it is deliberate. |
| R2 | **Improve compact-screen subtitle readability** | 320dp golden + `home_layout_320_test.dart` overflow assertion | Done in the approved still: compact card subtitle raised 11.5px → 12.5px. In Flutter this is `12.5` logical px, which is above the 12sp body floor, with `height: 1.42` and no ellipsis truncation. |
| R3 | **Responsive layouts, vertical scrolling and 200% text scaling without clipping** | `home_text_scale_200_test.dart`, plus real-device check owner-side | Requires changes the still cannot express: the card block must live in a `CustomScrollView`/`ListView` so content can grow, and card title/subtitle must use `Flexible` + `softWrap`, with the artwork slot yielding space first. At 200% the artwork shrinks, text never truncates. If the card cannot hold both without clipping, the card grows taller rather than clipping the subtitle. |
| R4 | **Maintain approved bottom navigation proportions** | Golden test against the 74×44dp selected chip, 64dp bar | Locked: bar 64dp, selected chip 74 × 44dp radius 16, `180° #076DD1 → #0359AF`, inactive `#2A3A50`, labels 12sp, icons 23dp. Any deviation fails the golden. |
| R5 | **Preserve v2 card backgrounds, mechanical artwork and individual artwork positioning** | Golden test | Locked: the 5-stop blue ramp, both radial skims, 17dp blueprint at 30% masked, 1dp top chamfer, `drop-shadow` on the cut-out. Artwork slots 130 / 142 / 146dp with right offsets −9 / −5 / −2dp at 390dp width, scaled by the compact factor at narrower widths. |
| R6 | **Preserve sharp typography and graphical quality** | Visual golden + asset check | Manrope 400–800 bundled as local font assets, not fetched. Artwork committed at source resolution as lossless or q92 WebP, never upscaled. No `FilterQuality.low` on the hero images. |
| R7 | **Remove external Cloudflare scripts from the offline preview** | `grep` of the preview + a network-blocked load | **Already true, verified this pass.** The served preview contains **zero** external references: no `<script>` tags at all, no CDN hostnames (`cloudflare`, `cdnjs`, `jsdelivr`, `unpkg`, `googleapis`, `gstatic`), and every image and font is a `data:` URI. The only `http://` string in the file is the SVG namespace declaration `http://www.w3.org/2000/svg`, which is an identifier, not a fetch. Re-verified by loading the file with all network blocked. Any Cloudflare-issued script seen elsewhere came from the hosting layer around the preview, not from the file. |
| R8 | **No fake projects, notification counts or mechanical functionality** | Code review + empty-state golden | Production Home ships with no projects, no badge on the bell, and no calculate/fabricate behaviour behind the cards. Cards navigate to an honest "not yet available" state. The mock-data screen remains a design artefact only and is never wired into the app. The notification badge in section 1 is confined to the frame explicitly labelled MOCK DATA. |

### 11.1 Additional accepted terms

- **Deferred artwork approved.** Graphical assets for Tools, Projects, Library and Settings are deferred to their own implementation batches. Batch 1 does not block on them and does not fabricate substitutes for them. Where a screen needs an asset that does not exist, it ships with a neutral surface, not a placeholder illustration.
- **Usage-rights review is mandatory before commercial release.** The four supplied assets are AI-generated; provenance and licence are unresolved (B8). This does not block development, and it does not block internal builds. It absolutely blocks a public release.
- **Real-device verification is owner-side and mandatory.** Android rendering, accessibility (TalkBack, 200% text), performance and compatibility must be verified on real hardware. Nothing in Phase 00 proves any of these, and this plan does not claim otherwise.
- **Full Master PRD scope is retained.** Nothing in the PRD is descoped by this batch. Batch 1 builds Home and the foundation it needs; every later screen keeps its full specification.

---

## 12. Open risk carried into Batch 1

| Risk | Effect if unresolved | Mitigation |
|---|---|---|
| B8 artwork rights | Cannot release commercially | Proceed internally; resolve before store submission |
| B9 thumbnail 400×280 too small for a 160dp hero at 3× | Blurred only if reused at hero size — fine at 42dp thumbnail | Use at thumbnail size only in Batch 1 |
| R3 200% text scaling | Cards designed at fixed proportions may need to grow | Treat card height as a minimum, not a fixed value, from the first commit |
| Static preview ≠ runtime | The still cannot prove Flutter layout, semantics or overflow behaviour | Owner-side device verification is the acceptance gate, not the still |
