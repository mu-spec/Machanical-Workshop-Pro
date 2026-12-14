# Phase 01 — Batch 4 Completion Report

**Scope:** Onboarding (Welcome + Units) and Settings
**Status:** Implemented, verified in CI, **awaiting your review**. Batch 5 has not started.
**Verified commit:** `f0967f16932ef211b37ce8ec769fe7e31cfd99ec` — `main`, the commit this report ships in
**Actions run:** [#49249202690](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49249202690) — **success**, `No issues found!`, `+268`
Earlier green runs on the same code: [#49248940262](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49248940262), [#49244829063](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49244829063)
**Flutter 3.50.3 / Dart 3.14.3** (the same toolchain Batch 3 was verified on)

---

## 1. Summary

The first-launch experience and a real, persistent measurement-system preference now
exist and behave. Nothing about them is a placeholder: the choice is stored in SQLite,
survives relaunch, and drives what Settings displays.

Six things were built:

| # | Delivered | Evidence |
|---|---|---|
| 1 | **Welcome screen** — approved headline, subtitle, three benefit rows, both exits | Rendering 01 |
| 2 | **Units step** — the two systems with approved copy, pending selection, single commit | Rendering 02 |
| 3 | **Settings screen** — four honest rows, ghosted gear header | Rendering 03 |
| 4 | **Units from Settings** — immediate persistence, no commit step | Rendering 04 |
| 5 | **v1 → v2 database migration** — additive, existing projects preserved | 9 migration tests on a real file |
| 6 | **First-launch gate** — `/welcome` only for an un-onboarded install | Router tests + 17 flow tests |

The honest-failure work is as much of the deliverable as the happy path: a save that
fails says so, in place, and does **not** record completion — so the app cannot claim
"welcome back" and then show the welcome screen again.

---

## 2. The six resolved decisions, and what each produced

From the accepted audit (`docs/phase-01/batch-4-reference-audit.md`).

**D1 — Welcome hero is a composition, not a supplied plate.**
The reference shows one photographic plate (bearing, reducer, motor on a blueprint
gradient). No such asset exists in any manifest. Batch 4 composes the three existing
approved renders over the approved gradient and drafting grid. Each render is fitted by
its **measured alpha bounds** rather than a guessed box: the drawn frame is
`subject / visibleFraction` with fractions 0.880 / 0.758 / 0.770 and subjects at
0.74 / 0.70 / 0.73 × card height, `BoxFit.contain`, square box. Nothing is stretched
and no artwork was regenerated. This is an **adaptation**; see §9.

**D2 — No replacement mechanical objects were drawn.**
The benefit-row icons are Material symbols in the app's ink ramp, not bespoke
mechanical illustrations. Where the reference implies an object that does not exist as
an asset, the screen states the idea in type instead of inventing artwork.

**D3 — Two painted elements are authorised, and labelled as painted.**
The Units ruler illustration and the Settings ghosted gear are `CustomPainter`s in the
app's own tokens, not bitmaps. Both are documented as schematic inside the source and
produce no numbers: the ruler's ticks are laid out by position, not calibration, and
its caption says so.

**D4 — One Units screen, two entry points.**
`UnitsScreenMode{onboarding, settings}`. Identical cards, copy, illustration and
persistence; only the chrome and the commit behaviour differ. This is why onboarding
and Settings cannot disagree about what the options are — there is one implementation
of each.

**D5 — A missing row means "nothing chosen yet", never a silent default written on read.**
Reads never write. An absent row maps to `AppSettingsSnapshot.initial` (Metric, not
onboarded). This single rule is what makes relaunching safe: no read path can overwrite
a preference.

**D6 — The preference is a preference, not a conversion engine.**
Only the typed `UnitSystem` is stored. `core/units` is **not** built and is recorded as
TD-007, a mandatory prerequisite before any module stores or displays a measurement.
Nothing in the app claims metric/imperial conversion works, because there is no
engineering data yet to convert.

---

## 3. Behaviour, exactly

**Skip** → `completeOnboarding()` → Home. Preserves a stored unit; seeds Metric only
when no row exists.

**Get started** → Units step. Nothing is written by navigation.

**Continue** → `completeOnboardingWithUnit(system)` → Home **only on success**. One
statement writes both the unit and completion, so the app cannot end up onboarded with
the wrong units. On failure the message appears inline and the user stays on the step,
able to retry.

**Back from Units** → Welcome, flow still unfinished. There is no back affordance on
Welcome: a control with nowhere to go is forbidden here, and a test asserts its absence.

**Settings → Units** → the tap is stored immediately. No Continue button; a test asserts
its absence.

**The gate:** `null` → no redirect (still loading, so nothing flickers). `!completed &&
atHome` → `/welcome`. `completed && atOnboarding` → `/`. Every other route untouched.

**What Settings shows:** four rows — Units (subtitle derived from the **stored**
preference), Data & Storage, Export & Reports, About. The last three say plainly that
the thing they name does not exist yet ("Backups arrive in a later batch", "PDF,
drawings and cut plans are not built yet", "Version and licences are not shown yet").
No invented version number, no invented licence. Appearance is **absent**: Phase 01 is
light-theme only and no dark reference was ever supplied, so a theme control would be
an affordance that does nothing.

---

## 4. Migration

Additive v1 → v2 only. No reset, no drop, no recreation, no data deletion.

```
app_settings
  id                    TEXT     PRIMARY KEY          -- always 'app'
  unit_system           TEXT     NOT NULL CHECK (unit_system IN ('metric','imperial'))
  onboarding_completed  INTEGER  NOT NULL DEFAULT 0 CHECK (onboarding_completed IN (0,1))
  created_at            INTEGER  NOT NULL
  updated_at            INTEGER  NOT NULL
```

`onUpgrade` runs `createTable(appSettings)` **only** for `from < 2`. A fresh install runs
`onCreate`, which builds both tables at v2. The single-row rule is the primary key, not
a convention.

**The tests build a genuine schema-1 file** with bare `sqlite3` — never through
`AppDatabase` — so the file on disk is exactly what a 1.x install left behind and the
upgrade path is what reopens it. They then assert that three live projects and one
soft-deleted project survive **field for field**, that no settings row is seeded, that
Recent Projects still answers, that migrating twice is safe, and that a fresh install
gets the same schema. Nine tests, all on a real SQLite file.

> A note on precision: drift stores an integer date column as epoch **seconds**. The
> migration test compares at that precision because it is exact, not a widened
> tolerance — asserting millisecond equality would demand precision the schema never
> had. Recorded as TD-010.

---

## 5. References reused

| Reference | Reused as |
|---|---|
| `13-settings.webp` | Settings layout: back+title, ghosted gear top-right, one card of icon-tile rows |
| `Welcome_Units_V2.png` screen 01 | Welcome copy verbatim, benefit triplet, footer, gradient hero |
| `Welcome_Units_V2.png` screen 02 | Units copy verbatim, chips, order, info line |
| Home task cards | The card gradient and radius, so the hero belongs to the existing language |
| Home header | `logo-mark.svg` via the same renderer, so the mark is identical on both screens |
| Existing ink ramp / type scale | All new type and colour; **no new palette, no new scale** |
| `BlueprintOverlay` | The ruler illustration's ground — the same drafting grid Home uses |

No asset was added, replaced, regenerated or stretched.

---

## 6. Files changed

`b5b1679` (audit) → `00d9b22`: **30 files, +4,945 / −17**.

*New production code (14):*
`features/settings/domain/unit_system.dart`,
`data/repositories/settings_repository.dart`,
`core/widgets/icon_tile.dart`,
`settings/presentation/{settings_screen, units_screen}.dart`,
`settings/presentation/widgets/{unit_option_card, equivalent_length_diagram, settings_row, settings_header_gear}.dart`,
`onboarding/presentation/{onboarding_scaffold, welcome_screen, onboarding_flow_screen}.dart`,
`onboarding/application/onboarding_flow.dart`.

*Modified (10):* `tables.dart`, `app_database.dart`, `app_database.g.dart`,
`app_providers.dart`, `app_router.dart`, `app_routes.dart`, `app_colors.dart`,
`app_spacing.dart`, `app_typography.dart`, `app.dart`.

*New tests (4):* `settings_migration_test.dart`, `settings_repository_test.dart`,
`onboarding_flow_test.dart`, `settings_screen_test.dart`.

*Tooling (1):* `app/tool/preview/preview_capture.dart` — the screenshot harness,
deliberately **outside `test/`** so it never runs in CI.

*Dependencies:* `sqlite3` added as a **dev** dependency (already present transitively via
drift; the migration test imports it directly). Lockfile diff is one line —
`transitive` → `direct dev`. No version moved. No Gradle, Android or SDK change.

---

## 7. Evidence that nothing existing was broken

- **Zero pre-existing test files were modified.** All 1,434 inserted test lines are the
  four new files; `git diff` on `app/test` shows additions only. The 201-test baseline is
  therefore not merely still green, it is untouched.
- **No change to Home, Tools or Projects.** Their files are absent from the diff.
- **No change to the shared theme tokens' existing values** — only additions.
- **No change to `verify.yml`**, `pubspec` versions, Gradle, or Android config.
- The router's existing routes and redirects are unchanged for every path except the
  onboarding gate, and its tests still pass.

---

## 8. Tests

| | Count |
|---|---|
| Baseline at Batch 3 | **201** |
| New in Batch 4 | **67** |
| **Total, passing** | **268** (`+268: All tests passed!`) |

The 67 new tests: migration 9, repository 16, onboarding flow 17, settings screen 13,
plus 12 layout variants generated across four widths. Declarations went 132 → 187 (+55,
consistent with the parameterised cases).

Coverage of the enumerated requirements: real migration on a real file; preservation of
live and soft-deleted projects field-for-field; fresh-install schema; the `CHECK`s; five
launches without overwriting a preference; reads never writing; Skip preserving an
stored Imperial choice; atomic completion; a failed save not recording completion and
saying so; Back leaving the flow unfinished; one combined write from Continue; immediate
write in Settings mode; semantics `isChecked`, `Step 1 of 2`, `Step 2 of 2`; 48dp
targets; and no overflow at 320/360/390/412 dp at 100% **and** 200% text.

---

## 9. CI — and what it took

Final: **[#49249202690](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49249202690) — success** on `f0967f1`, the commit this report ships in.
`No issues found!`, `+268`. Diff check clean. The preceding run
([#49244829063](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49244829063)) was
equally green on the code-only commit `00d9b22` and wrote 141 codegen outputs; the later run only
regenerated 2 because the generated file was already committed and unchanged.

It took five runs, and the middle of that history is worth your attention:

| Run | Result |
|---|---|
| `49241113350` | 5 analyzer errors + 57 lints |
| `49241480918` | 6 infos |
| `49241738818` | Analyze **clean**, tests fail: 38 |
| `49244829063` | **success** |

**The important thing about run 3:** the analyzer was completely clean while the feature
was completely broken. Running the tests for the first time found five genuine defects
that had been on `main` since the feature commit:

1. **Every settings write threw at runtime.** `customStatement` hands arguments straight
   to `sqlite3`, which rejects `DateTime`; drift only maps values inside the typed query
   builder. It compiled perfectly and failed on first use. Now uses
   `into(appSettings).insert` with a `DoUpdate` clause.
2. **The `unit_system` constraint did not exist in the database.** `withLength(min:,
   max:)` validates inside drift's query builder only — the emitted DDL was plain
   `TEXT NOT NULL`. A comment claimed a database guarantee that was not there. Now an
   explicit SQL `CHECK` naming both legal values, and the comment says what is actually
   enforced.
3. **Settings → Units showed the wrong stored value.** The first read happened before the
   database stream emitted and `??=` locked the wrong answer in — Imperial displayed as
   Metric, permanently. Showing a stored value incorrectly is a misrepresentation, not a
   cosmetic bug. Now derived per build with `ref.watch`.
4. **A failed save could be swallowed.** `await widget.onContinue?.call(...)`
   short-circuits past the await when the callback is null, so the failure path never ran
   and the inline message never appeared. Now a missing callback is a `StateError`.
5. **Two 200% text overflows**, in the onboarding header and the primary action.

Recorded as TD-009 so the lesson survives: *an analyzer-clean push is not evidence that
code runs.*

---

## 10. Rendered previews

Produced by `app/tool/preview/preview_capture.dart` — a real widget render at 390×844 @3×
with the **bundled Manrope faces, the Material icon glyphs and the actual WebP artwork**
loaded. All four are in `docs/phase-01/batch-4-previews/`.

| File | Screen |
|---|---|
| `01-welcome.png` | Welcome, step 1 of 2 |
| `02-units-onboarding.png` | Choose your units, step 2 of 2 |
| `03-settings.png` | Settings |
| `04-units-settings.png` | Units, from Settings |

Reproduce with:
`flutter test tool/preview/preview_capture.dart --update-goldens`

Two honest caveats. The harness is **outside `test/`** so it cannot turn into a golden
that has to be regenerated on every theme tweak, and it never runs in CI. And a naive
test-side screenshot is worth nothing visually: without loading the fonts explicitly,
every glyph renders as a solid black box and every icon as an empty square.

**These renderings are not approval.** They are what the widget tree draws. See §11.

---

## 11. Remaining limitations

**Visual — needs your eye, on a device**
- **Welcome hero (D1)** is a composition of three existing renders, not the reference's
  single photographic plate. It is the closest honest approximation; it is not the
  reference. TD-008.
- **Units ruler illustration and Settings gear (D3)** are painted schematics, visibly not
  photographic. TD-008.
- Any difference in optical balance, weight or spacing between these renderings and the
  reference is mine to correct on your word — not something the tests can adjudicate.

**Physical device — not verified at all**
No device or emulator was used. Haptics, real font hinting at device pixel ratio,
gesture-inset behaviour on a notch device, and keyboard interaction are all unverified.
Per your instruction this stays consolidated into the final Phase 01 milestone.

**Technical**
- `UnitSystem` is stored but **nothing converts anything** — deliberately. `core/units` is
  TD-007, a hard prerequisite for any engineering module. The app does not claim otherwise
  anywhere on screen.
- Date columns are second-precision in storage (TD-010). Harmless today; a schema change
  if sub-second ordering is ever needed.
- Three Settings rows are honest dead ends by design, not failures.
- `workflow_dispatch` and `pull_request` triggers on `verify.yml` remain unproven — only
  `push` has ever fired.
- Six Tools artworks are still under rights review (TD-004), untouched this batch.

---

## 12. Not done, per instruction

Batch 5 has not been started. No unrelated change was made to Home, Tools or Projects. No
independent redesign was performed. No artwork was regenerated. No destructive migration,
no dependency beyond the one dev dependency already in the tree, no Gradle or Android
change. No force-push, squash or history rewrite: `main` is linear from `b5b1679` through
`5ac3587 → 93a4e20 → d7a383b → d32c35f → 00d9b22`.

**Awaiting your review and approval of Batch 4.**
