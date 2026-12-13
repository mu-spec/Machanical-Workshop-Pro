# Phase 01 · Batch 2 — Tools Dashboard

**Status:** implemented, awaiting owner-side verification. No Flutter analysis, tests,
builds or dependency changes were run in the authoring workspace.

---

## 1. What was built

| # | Item | Notes |
|---|---|---|
| 1 | Tools dashboard | Six tiles, fixed two-column order, `ToolsScreen` |
| 2 | Six module routes | Dedicated path each, one shared `ToolModuleScreen` |
| 3 | Artwork integration | Six pre-existing files copied unchanged into `assets/images/tools/` |
| 4 | Optical normalisation | Per-tile alpha-mass multipliers, measured not guessed |
| 5 | Honest unavailable states | Each module states why it cannot work and lists planned capability |
| 6 | Back navigation | App-bar arrow, inline button, system back, cold-start fallback |
| 7 | Theme tokens | 8 new type tokens, 7 new spacing/size tokens, no literal colours |
| 8 | Tests written, **not run** | 32 new; 114 existing preserved → **146 registered** |
| 9 | Provenance record | `selected-artwork.csv` + `toolArtworkProvenance` constant |

---

## 2. What is explicitly NOT built

No calculators, no part catalogue, no fabrication geometry, no optimiser, no material
data, no 3D viewer. **No module screen contains an input, a result, a disabled field or
a control that does nothing.** The only interactive elements on a module screen are the
two back controls. Phase 02 is not started.

---

## 3. Composition

```
┌─────────────────────────────────────────────┐
│  Tools & Utilities                          │   17/800
│  Engineering tools for design, …            │   12.5/600
│                                             │
│  ┌───────────────┐  ┌───────────────┐       │
│  │   [artwork]   │  │   [artwork]   │       │   92dp frame
│  │  Calculators  │  │Part Identifier│       │   14/800 (12.5 compact)
│  │ Gear ratio ·  │  │ Bearings ·    │       │   12.5/600, wraps freely
│  │ torque · speed│  │ fasteners …   │       │
│  └───────────────┘  └───────────────┘       │
│  ┌───────────────┐  ┌───────────────┐       │
│  │Fabrication    │  │Cutting        │       │
│  │Tools          │  │Optimizer      │       │
│  └───────────────┘  └───────────────┘       │
│  ┌───────────────┐  ┌───────────────┐       │
│  │Materials      │  │3D Viewer      │       │
│  │Library        │  │               │       │
│  └───────────────┘  └───────────────┘       │
├─────────────────────────────────────────────┤
│  [Home]      [Tools]     Projects  Library  │   unchanged 66dp bar
└─────────────────────────────────────────────┘
```

Geometry at 390dp: gutter 18 · tile gap 10 · tile width 172 · artwork frame 92.
At 320dp: gutter 14 · tile width 141 · artwork 78. At 412dp: gutter 18 · tile width 186.

The page gutter and column cap (**600dp**) are the **same tokens Home uses**, so the two
dashboards share one column on tablets.

---

## 4. Artwork provenance

All six files pre-date this batch. Nothing was drawn, generated, upscaled or re-encoded.

| Tile | File in app | Source in package | Register |
|---|---|---|---|
| Calculators | `engineering-calculator.webp` | `asset-production/tile-256/` | A003 |
| Part Identifier | `part-identifier.webp` | `asset-preparation/reuse-candidates/` | A004 |
| Fabrication Tools | `fabrication-tools.webp` | `assets/tool-fabrication.webp` | A005 |
| Cutting Optimizer | `cutting-optimizer.webp` | `asset-production/tile-256/` | A006 |
| Materials Library | `materials-library.webp` | `assets/tool-materials.webp` | A007 |
| 3D Viewer | `exploded-assembly.webp` | `asset-production/tile-256/` | A008 |

Exact bytes, dimensions and SHA-256: `docs/final-design/tools-tiles/selected-artwork.csv`.

### 4.1 The rights gate — still open, and it blocks release

Every asset manifest marks these six as **"AI-generated decorative candidate; owner
review and technical/rights review pending"**. Owner visual approval of the composition
did **not** clear rights, and this batch does not claim otherwise.

The requirement is recorded in three places, deliberately:

1. `toolArtworkProvenance` in `tool_module.dart` — asserted by a test.
2. A visible line at the foot of every module screen.
3. This document and `selected-artwork.csv`.

**Routing note.** Three module paths reuse the URLs Batch 1 reserved
(`/tools/calculators`, `/tools/fabrication-studio`, plus `/tools` itself). The fourth,
`/tools/machine-doctor`, is **not** remapped to a tile: Machine Doctor is not one of the
six, and pointing that URL at a different module would misdescribe it. It stays
unregistered, so it cannot be reached.

---

## 5. Optical balance

The six files arrive at two resolutions and with very different weight. Measured alpha
mass as a fraction of the frame:

| Tile | Native | Alpha coverage | Multiplier |
|---|---|---|---|
| Calculators | 256² | 50.1% | 0.923 |
| Part Identifier | 512² | 47.8% | 0.945 |
| Fabrication Tools | 256² | 40.9% | 1.022 |
| Cutting Optimizer | 256² | 39.5% | 1.039 |
| Materials Library | 256² | 45.0% | 0.974 |
| 3D Viewer | 256² | 35.4% | 1.097 |

Equal bounding boxes would have made the calculator plate read ~1.4× heavier than the
exploded assembly — the same defect class the owner rejected in Phase 00 when the motor
read small. The multipliers equalise **alpha mass**, which is what the eye integrates.
Every multiplier sits within ±10% of 1.0, so no file is resampled far from its natural
size and sharpness survives. `tools_artwork_test.dart` re-derives all six from the
shipped bytes and fails if they drift more than 6% from the grid mean.

---

## 6. Text and accessibility

- Descriptor is **12.5/600 at every width** — the documented body floor. No compact
  caption variant was introduced, because the owner rejected exactly that in Phase 00.
- Name is 14/800 normal, **12.5/800 compact** (320dp).
- **No `maxLines`, no ellipsis** on name or descriptor. A test asserts both are null. At
  200% text the descriptor wraps and the row grows taller; it is never truncated.
- Every tile is ≥48dp on both axes at 320/390/412dp.
- Artwork yields space as text grows (floor 0.72, matching Home's policy; 56dp floor).
- One semantics node per tile: `"Calculators. Gear ratio · torque · speed"`.
- Artwork is excluded from semantics — the title already names it, so a screen reader
  does not read the object twice.
- All six read correctly at 78dp (measured in the design presentation).

---

## 7. Files

**New**

```
lib/features/tools/domain/tool_module.dart
lib/features/tools/presentation/tools_screen.dart
lib/features/tools/presentation/tools_layout_metrics.dart
lib/features/tools/presentation/tool_module_screen.dart
lib/features/tools/presentation/widgets/tool_tile.dart
app/assets/images/tools/*.webp                                       (6 files)
test/features/tools/tools_artwork_test.dart
test/features/tools/tools_screen_test.dart
docs/final-design/tools-tiles/selected-artwork.csv
```

**Modified**

```
lib/core/router/app_router.dart        ToolsScreen + 6 module routes replace the Tools stub
lib/core/router/app_routes.dart        6 module paths; reservations documented
lib/core/theme/app_spacing.dart        toolTileGap, toolArtwork(+Compact/MaxScale),
                                       toolTileHeight(+Compact), toolTileGrowPerScale
lib/core/theme/app_typography.dart     toolTileTitle(+Compact), toolTileDescriptor, eyebrow,
                                       capabilityHeading, capabilityItem, availabilityBody,
                                       toolsSectionTitle
app/pubspec.yaml                       assets/images/tools/ registered
```

**Untouched:** every file under `lib/features/home/`, `app_bottom_nav.dart`,
`app_shell.dart`, `not_available_screen.dart`, `app_theme.dart`, `app_colors.dart`, all 9
existing test files, Drift schema, Gradle, Android config.

---

## 8. Test accounting

**114 previously registered, all preserved and unmodified. 32 added. 146 total.**

| File | Registered |
|---|---|
| `tools_artwork_test.dart` | 12 |
| `tools_screen_test.dart` | 20 (14 declarations, 1 inside a `for` over 6 modules) |

The additions cover: six tiles in order; two columns at 320/360/390/412; no overflow at
20 width×scale combinations; descriptor floor; no truncation; tiles grow at 200%; 48dp
targets; shared gutters; unchanged nav bar; documented metric values; each module's own
route, data, capabilities and two back controls (×6); back from app bar, inline button and
platform pop; cold start on a module route; no overflow on any module screen at
320dp/200%; no input or result widget on any module screen (×6); asset existence,
dimensions, alpha, decoded mass and equalisation; honest copy; no banned promise words.

### Not verified in Arena

Not run, not analysed, not built. **I am not claiming any test passes.** No assertions
were weakened, skipped or deleted, and nothing in the existing suite was edited.

Owner command:

```
cd app && flutter pub get && flutter analyze && flutter test
```

**Expect 146.** If a count differs from 146, the difference is mine to fix — tell me the
number.

### Known limitations of the new tests

- Two artwork tests use `tester.runAsync` + `decodeImageFromList`, because Dart has no
  built-in WebP decoder and adding a dependency is forbidden. They need a device/test
  engine with image support; if the owner's environment reports a decode failure, the
  assertion message names the file.
- The bottom bar's presence on a module route rests on `ShellRoute` wrapping its subtree.
  That is framework behaviour, not something this batch changed, so no test asserts it.
  The `/tools*` → `HomeSection.tools` mapping is already covered by
  `app_bottom_nav_test.dart`.

---

## 9. Owner QA checklist

1. Tools tab → six tiles, two columns, correct order.
2. Every tile opens its own screen; title, artwork and copy match the tile.
3. Back: app-bar arrow, inline button, system gesture — all return to the dashboard.
4. Kill and relaunch on a module route (deep link) → back still works.
5. 320dp: nothing clipped, descriptors wrap, no ellipsis.
6. Text scale 200%: tiles grow, nothing truncated, artwork still visible.
7. Tools stays highlighted while a module is open.
8. Home screen unchanged, side by side with the approved still.
9. TalkBack: each tile is one control with a name and description.
10. Airplane mode: everything above still works.
