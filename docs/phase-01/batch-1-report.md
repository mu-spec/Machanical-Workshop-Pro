# Phase 01 · Batch 1 — Implementation Report

**Status:** implementation complete, **not built, not analysed, not run.**
**Date:** 2026-12-12
**Scope:** Home screen + the application foundation it requires. Nothing else.

> **Read this first.** No Gradle build, no `flutter analyze`, no `flutter test`, no
> emulator and no runtime execution was performed, per your standing instruction.
> Everything below describes code that was *written*. The only automated
> verification performed was syntax parsing (tree-sitter Dart grammar, 37/37 files
> clean), import resolution, asset existence, and a geometry proof of the
> artwork sizing. Nothing here is a claim that the app compiles or works.

---

## 1. Implementation summary

37 Dart files, 3,473 lines. Feature-boundary architecture:

```
lib/
  main.dart                  entry, system UI style
  app.dart                   MaterialApp.router, text-scale clamp at 2.0
  core/
    theme/                   colours, spacing/radius/sizes, typography, motion, ThemeData
    router/                  GoRouter config + route name constants
    providers/               the single dependency graph (Riverpod)
    constants/               breakpoints
    utils/                   layout metrics, UUID generation
    widgets/                 BlueprintOverlay / BlueprintBackdrop
  data/
    database/                Drift schema + queries
    repositories/            ProjectRepository interface + Drift implementation
  features/
    home/                    domain (Project, TaskCardData, HomeSection) + presentation
    shell/                   AppShell + AppBottomNav
    placeholder/             the honest "not available yet" screen
assets/                      images (5 supplied files), fonts (5 Manrope TTFs), icons licence
test/                        6 test files, written not executed
android/                     package config, 16 KB prep, manifest, theme
```

### Visual implementation
Every element is a genuine Flutter widget. No HTML, no WebView, no screenshots of
the design used as UI. The card is composed from
`LinearGradient` + two `RadialGradient` layers, a `CustomPainter` blueprint grid
under a `ShaderMask`, an `Image.asset` cut-out, and a gradient chamfer — the same
construction as the approved still, rebuilt natively.

---

## 2. Files created

| Path | Lines | Purpose |
|---|---|---|
| `lib/main.dart` | 34 | Entry, status-bar styling |
| `lib/app.dart` | 43 | Root widget, router, 2.0 text-scale clamp |
| `lib/core/theme/app_colors.dart` | 69 | Colour tokens (brand ramp, gradients, neutrals) |
| `lib/core/theme/app_spacing.dart` | 88 | Spacing, radius, sizes, artwork frame tokens |
| `lib/core/theme/app_typography.dart` | 181 | Manrope type ramp, 12.5 body floor |
| `lib/core/theme/app_theme.dart` | 54 | Single light `ThemeData` |
| `lib/core/theme/app_motion.dart` | 34 | Motion tokens, reduced-motion resolution |
| `lib/core/constants/app_breakpoints.dart` | 16 | 340dp compact threshold, 600dp content cap |
| `lib/core/router/app_routes.dart` | 30 | Route constants incl. reserved future paths |
| `lib/core/router/app_router.dart` | 144 | `ShellRoute` + 9 routes |
| `lib/core/providers/app_providers.dart` | 48 | DB, repository, recent-projects streams |
| `lib/core/utils/layout_metrics.dart` | 77 | Responsive derivation from real width + text scale |
| `lib/core/utils/id.dart` | 27 | UUID v4, no extra package |
| `lib/core/widgets/blueprint_overlay.dart` | 97 | Grid painter + masked backdrop |
| `lib/data/database/tables.dart` | 31 | `Projects` table (soft delete) |
| `lib/data/database/app_database.dart` | 76 | Drift DB, schema v1, migration strategy |
| `lib/data/repositories/project_repository.dart` | 77 | Repository interface + Drift impl |
| `lib/features/home/domain/{home_section,project,task_card_data}.dart` | 139 | Section enum, domain model, card data |
| `lib/features/home/presentation/home_screen.dart` | 179 | The screen |
| `lib/features/home/presentation/new_project_dialog.dart` | 120 | Create-project dialog |
| `.../widgets/task_card.dart` | 247 | Blue task card |
| `.../widgets/home_header.dart` | 133 | Logo, wordmark, tagline, 48dp actions |
| `.../widgets/home_search_bar.dart` | 100 | Search field |
| `.../widgets/recent_projects_section.dart` | 244 | Header + loading/empty/error/list |
| `.../widgets/empty_projects_card.dart` | 185 | Empty state with dashed ring |
| `.../widgets/project_tile.dart` | 115 | Project row |
| `lib/features/shell/presentation/app_shell.dart` | 62 | Scaffold + safe area |
| `lib/features/shell/presentation/app_bottom_nav.dart` | 241 | Four-destination nav |
| `lib/features/placeholder/presentation/not_available_screen.dart` | 117 | Honest placeholder |
| `test/**` (6 files) | 465 | Written, not executed |
| `pubspec.yaml`, `analysis_options.yaml`, `.gitignore` | 131 | Project config |
| `android/**` (9 files) | 260 | Package config, 16 KB prep, manifest, themes |
| `assets/fonts/Manrope-{400..800}.ttf` | — | Converted from the woff2 files |
| `assets/icons/LICENSE-lucide.txt` | 22 | Icon licence |

---

## 3. Architecture and dependency decisions

| Decision | Rationale | Cost accepted |
|---|---|---|
| **GoRouter with `ShellRoute`** | The nav bar and its selected chip must persist across tab switches. A push-per-screen router would rebuild the bar and lose that. | One more dependency than `Navigator` alone. |
| **Riverpod 2** | Compile-safe, testable overrides; the whole graph is one file (`app_providers.dart`) so tests override the repository, not the UI. | Boilerplate vs. `Provider`. |
| **Drift** | The schema is the product's core; hand-written SQL would leak into UI code. Drift gives typed queries and a real migration path for later batches. | Requires `build_runner` before first analysis — see §9. |
| **Repository interface + Drift impl** | Widget tests never open SQLite; swapping persistence later touches one file. | One indirection layer. |
| **Assets bundled locally** | Offline-first. No font CDN, no image CDN. | ~440 KB in the APK. |
| **No `INTERNET` permission** | The strongest possible statement that Batch 1 makes no network calls. | Must be added deliberately later if a feature needs it. |
| **Light theme only, explicit** | `themeMode: ThemeMode.light` so an OS dark-mode device cannot swap in an unspecified theme. Night launch styles mirror light ones to avoid a black splash. | A dark theme is deferred. |
| **Text scale clamped to 2.0** | You required 200%. Some devices allow 3.2×, where no fixed composition survives. Clamping is documented, not accidental. | Above 2.0 the OS setting is not fully honoured. Flagged for your call. |
| **Nav icons from Lucide, inlined as SVG paths** | Material icons mix stroke and fill and offer no wrench/open book at the needed weight. Lucide is ISC-licensed and geometrically verified. Material `Checkbox`-style inked paths are not what the design shows. | 4 short SVG path strings in one file, licence file included. |

---

## 4. Graphical asset integration

All five supplied files are used **byte-identical** — copied, never re-encoded,
resized or retouched.

| File | Use | Size |
|---|---|---|
| `logo-mark.svg` | Header, all breakpoints | 1,182 B |
| `hero-find-a-part.webp` | Card 1 artwork | 67,452 B |
| `hero-fabricate.webp` | Card 2 artwork | 74,092 B |
| `hero-diagnose.webp` | Card 3 artwork | 74,370 B |
| `project-thumb-reducer.webp` | Available for project rows — **not** used as a generic icon | 22,288 B |

### The artwork sizing bug I caught in my own code

My first pass used flat frame heights of 96/92/96dp. **That was wrong, and it would
have reintroduced the exact defect fixed in Phase 00.** Measured alpha bounds of
the three 600×600 files:

| Asset | Visible subject fraction of frame |
|---|---|
| bearing | 88.0 % |
| reducer | 75.8 % |
| motor | 77.0 % |

With `BoxFit.contain` and one shared frame size, the bearing subject would render at
88 % of the slot while the reducer rendered at 76 % — a ~16 % imbalance, motor
reading small. Recomputed frame sizes, holding the v2-approved subject ratios
(114.0 : 107.4 : 111.9):

| Asset | Frame | Subject rendered | Fits 108dp card interior |
|---|---|---|---|
| bearing | 109dp | 95.9dp | yes |
| reducer | 119dp | 90.2dp | yes |
| motor | 122dp | 93.9dp | yes |

Compact variants (92/100/103dp) verified the same way: 81.0 / 75.8 / 79.3dp
subjects inside a 92dp interior. Full geometry is in
`docs/phase-01/artwork-geometry-proof.txt`.

A token harness rendered at the exact token values is at
`docs/phase-01/token-harness.html` if you want to eyeball the composition before
building.

---

## 5. Implemented functionality

**Real:**
- Home composition at 320 / 360 / 390 / 412dp and wide screens (column capped at
  600dp and centred — the design is not stretched on tablets).
- Create a project → written to SQLite → appears in Recent Projects, newest first.
- Soft delete at the data layer (no UI yet).
- Recent Projects has four genuine states: loading, empty, error-with-retry, and list.
- Relative timestamps ("2 h ago", then a date after a week).
- Bottom navigation to four destinations with the approved chip treatment.
- Push navigation from the three task cards to honest placeholders.
- Search field takes focus and accepts text; submitting shows what search will
  cover and that it does not exist yet.
- Reduced-motion honoured via `MediaQuery.disableAnimations`.
- Haptic feedback on card, nav and header taps.

**Not faked:** no projects are seeded, no badge on the bell, no calculations, no
parts, no diagnosis. Every unimplemented destination states what is missing and why.

---

## 6. Deferred functionality

| Deferred | Where it lands |
|---|---|
| Projects browser, project detail, editing | Projects batch |
| Tools hub, Bearing Finder, calculators, Fabrication Studio, Machine Doctor | Tools batches |
| Library content | Library batch |
| Settings, units, theme | Settings batch |
| Dark theme | After light is verified on device |
| Project thumbnails on rows | Needs per-project artwork, not the one reducer thumb |
| Search across parts and tools | Blocked on the catalogue licence (B1) |
| Project delete/rename UI | Repository methods exist; no UI yet |
| Notifications | No system in Batch 1 by design |

---

## 7. Known limitations and technical blockers

| # | Item | Severity | Notes |
|---|---|---|---|
| L1 | **`app_database.g.dart` does not exist yet** | **Blocking** | Generated by `build_runner`. Until you run it, analysis will fail on `part 'app_database.g.dart'`. This is the first command in §9 and nothing else works before it. |
| L2 | **Not built, analysed or run** | — | By instruction. No claim of success is made anywhere. |
| L3 | 16 KB page-size compatibility **prepared, not verified** | Medium | `extractNativeLibs=false`, `useLegacyPackaging=false`, AGP 8.7.3. Verifying needs a real build and a 16 KB-page device. `sqlite3_flutter_libs` ships prebuilt `.so` files — those are the ones to inspect. |
| L4 | Text-scale clamp at 2.0 | Low | Deliberate; see §3. Above 200% is not honoured. |
| L5 | `description` returns "Project" for every row | Low | No artefact counts exist yet; the mock data in the design showed "3 parts", which the app cannot know. |
| L6 | Release build is signed with the debug key | **Blocking for release** | Must be replaced before distribution. |
| L7 | Artwork rights (B8) | **Blocking for release** | Provenance review still mandatory before commercial release. Not a development blocker. |
| L8 | R8 minification enabled with hand-written keep rules | Medium | Rules are a reasonable first pass and untested. Expect to iterate on them. |
| L9 | `flutter_svg` version unverified against your SDK | Low | Pinned to `^2.0.16`; resolve may pick a different patch. |
| L10 | Landscape | Low | Supported by scrolling; no separate landscape composition. |

---

## 8. Acceptance criteria checklist

Honest status. "Code" means written; nothing is "verified" because nothing ran.

| # | Requirement | Status | Where |
|---|---|---|---|
| 1 | Home + foundation only, no future screens | ✅ code | Router registers 9 routes, 3 of them real placeholders |
| 2 | Flutter/Dart, Riverpod, GoRouter, Drift | ✅ code | §3 |
| 3 | `com.mwp.workshop`, minSdk 24, targetSdk 36, arm64-v8a | ✅ config | `android/app/build.gradle.kts` |
| 4 | Offline-first, light only, no ads/accounts/analytics | ✅ | No `INTERNET` permission; `ThemeMode.light` |
| 5 | 16 KB page-size prepared, not claimed verified | ✅ prepared | §7 L3 |
| 6 | Final SVG logo, 2-line wordmark, tagline | ✅ code | `home_header.dart` |
| 7 | White/cool off-white bg, Manrope, header, search | ✅ code | tokens + widgets |
| 8 | Three blue cards, individual artwork positioning | ✅ code | per-asset frames, §4 |
| 9 | Rich gradients, blueprint, controlled shadows | ✅ code | `_CardGradient`, `BlueprintBackdrop`, `drop-shadow` |
| 10 | Recent Projects, 4-destination nav, blue chip | ✅ code | §5 |
| 11 | Genuine widgets, not HTML/WebView/screenshots | ✅ | §1 |
| 12 | Exact supplied assets unmodified | ✅ | §4, byte-identical |
| 13 | Responsive 320/360/390/412 + larger | ✅ code | `layout_metrics.dart`, tests written |
| 14 | 48dp touch targets | ✅ code | header 48×48, action 48, nav cell full-height |
| 15 | Readable compact subtitles | ✅ **12.5px, not 10.7px** | §below |
| 16 | 12sp nav labels | ✅ | `AppTypography.navLabel` |
| 17 | Safe area | ✅ | `app_shell.dart` + nav bottom inset |
| 18 | Vertical scrolling, no forced single viewport | ✅ | `CustomScrollView` |
| 19 | 200% text scaling without clipping | ✅ code, ⚠️ unverified | card height is a minimum; artwork yields space |
| 20 | Consistent icon size/stroke | ✅ | 23dp, 1.85dp effective |
| 21 | Micro-interactions, reduced motion | ✅ | `AppMotion.resolve` |
| 22 | Loading / empty / error states | ✅ | four real states |
| 23 | No fictional data, counts or calculations | ✅ | §5 |
| 24 | Reusable components, central tokens, no hardcoded dims | ✅ | `core/theme/*` |
| 25 | Files not excessively large | ✅ | largest 247 lines |
| 26 | Tests written, not executed | ✅ | 6 files, 465 lines |
| 27 | No Cloudflare / web-hosting code | ✅ | zero network references in `lib/` |

### The 10.7px correction

You were right and my report was wrong. The compact subtitle was being overridden
by a hard-coded inline `font-size:10.7px` inherited from the generator, which beat
the CSS rule. Fixed in the preview (now verified by computed style: 12.5px × 3, still
fitting at 542/542) and recorded in `phase-00-closure-report-final.md` §9. The
Flutter implementation uses **12.5 logical px** from `AppTypography.cardSubtitle`
at every width, with a test asserting the floor.

---

## 9. Exact commands for local verification

Order matters. Run from the `app/` directory.

```bash
# 0. Toolchain check — these floors are what pubspec.yaml requires.
flutter --version        # need >= 3.27.0 (Dart >= 3.6.0)

# 1. Dependencies
flutter pub get

# 2. GENERATE THE DRIFT CODE — do not skip.
#    Until this runs, lib/data/database/app_database.dart cannot compile
#    (it has `part 'app_database.g.dart'`).
dart run build_runner build --delete-conflicting-outputs

# 3. Static analysis  (this is your instruction to run, not mine)
flutter analyze

# 4. Tests
flutter test

# 5. A single test file, if you want to start narrow
flutter test test/features/home/home_layout_test.dart --reporter expanded

# 6. Debug build onto a connected device
flutter devices
flutter run -d <device-id>

# 7. Release artefact (when you are ready — this is not something I ran)
flutter build apk --release --target-platform android-arm64
```

### 16 KB page-size check (after a build)

```bash
# Confirm the APK's native libs are 16 KB aligned.
# Requires the APK path printed by the build command above.
unzip -l build/app/outputs/flutter-apk/app-release.apk | grep '\.so'
# Then, for each extracted .so:
readelf -l lib/arm64-v8a/libapp.so | grep LOAD
# LOAD segments must be aligned to 0x4000 (16384), not 0x1000.

# Or use Android's official checker if you have it:
# apk-alignment-checker --apk app-release.apk
```

> I have not run any of this. Alignment of third-party prebuilts (particularly
> `sqlite3_flutter_libs`) is the item most likely to fail.

---

## 10. Manual device-testing instructions

1. **Fresh install, airplane mode.** Home must render with three cards and the
   empty state. Airplane mode proves there is no hidden network dependency —
   there is no `INTERNET` permission, so nothing can call out.
2. **Tap each card.** Each opens its honest placeholder. Back returns to Home with
   the nav bar intact.
3. **Tap Tools / Projects / Library.** Placeholder screens; the selected chip
   follows the destination.
4. **Create a project.** Tap "Create your first project", name it, confirm. It
   appears in Recent Projects immediately. Its subtitle should read "Just now".
5. **Force-close and reopen.** The project is still there — this is the real proof
   that Drift and the repository work.
6. **Delete test (data layer only).** There is no delete UI in this batch; the
   repository method exists and is exercised by `project_repository_test.dart`
   when you add it.
7. **Rotate to landscape.** Content scrolls, nothing overflows, nav bar stays put.
8. **Text size 200%.** Settings → Accessibility → Font size, maximum. Check:
   card titles wrap, subtitles are fully visible (not clipped), artwork shrinks,
   cards grow taller. This is requirement R3 and the most likely to need a tweak.
9. **Remove animations.** Accessibility → Remove animations. Transitions should
   collapse to instant, with no motion.
10. **TalkBack.** Each card announces title + both subtitle lines as one control.
    "Create your first project" announces as a button. Nav tabs announce
    name + selected state.
11. **Small screen.** A 320dp device or an emulator at 320×768. Confirm subtitle
    text is genuinely readable — this is the specific defect you caught.
12. **Largest text on smallest screen.** 320dp at 200% is the worst case; confirm
    nothing clips and you can scroll to the action button.

---

## 11. What I did not do

- No `flutter build apk`, no `flutter build appbundle`, no `flutter analyze`, no
  `flutter test`, no `dart test`, no `flutter run`, no Gradle build, no emulator,
  no compilation, no runtime verification.
- No ZIP created. No commit, no push, no remote configured.
- No claim that any of the above succeeded.

**Stopping here. Batch 2 and every other screen are untouched, awaiting your
explicit approval.**
