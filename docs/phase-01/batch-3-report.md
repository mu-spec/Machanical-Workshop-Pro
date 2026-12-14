# Phase 01 · Batch 3 — Project Management

**Gate:** Batch 2 confirmed clean by the owner at `6d24e1d` — analyzer no issues,
153/153 tests, device-approved Home and Tools.

**Scope of this batch:** genuine project management against the frozen schema
`id, name, createdAt, updatedAt, deletedAt`. No migration, no new field, no new
dependency, no artwork generated, Home and Tools untouched.

---

## 1. What was built

| Capability | Where | Backed by |
|---|---|---|
| Projects dashboard | `projects_screen.dart` | `watchProjectList` (SQL) |
| Create (full screen) | `project_form_screen.dart` → `/projects/new` | `ProjectActions.create` |
| Create (Home dialog, preserved) | `new_project_dialog.dart` | same `ProjectActions.create` |
| Project details | `project_detail_screen.dart` → `/projects/:id` | `watchById` |
| Edit / rename | same form → `/projects/:id/edit` | `ProjectActions.rename` |
| Soft delete + confirmation | `DeleteProjectDialog` | `ProjectActions.delete` |
| Search by name | header toggle → `LIKE` with escaping | `watchProjectList(search:)` |
| Sort by name / created / modified | header sheet | SQL `ORDER BY` |
| Date bands All / Today / This Week / Older | segmented control | SQL `WHERE` |
| Empty / loading / error / no-matches | `projects_states.dart` | real async states |
| Home Recent Projects sync | unchanged provider set | same database and streams |

**Every control works.** There is no disabled control, no dead segment, no
placeholder value.

---

## 2. The four owner decisions, implemented

1. **Timestamp chips with genuine date filtering and sorting.** The reference's
   segmented control and chip geometry are preserved exactly — surface100 capsule,
   blue600 selected segment, 22dp pill, 10.5/800 label. The four segments are
   `All / Today / This Week / Older`, mutually exclusive and jointly exhaustive,
   computed from local date components. Chip colours use the reference's own
   status palettes as a recency reading. **Adaptable to Phase 06:** the palettes
   are already status-shaped, and `ProjectFilter` is an enum the status filters
   can join.

2. **Both create entry points, one system.** Home's dialog is preserved and now
   validates through `ProjectName` and writes through `ProjectActions`, rather
   than calling the repository directly. The full-screen route uses the same two
   objects. Neither has its own model. A project created either way appears
   immediately in the dashboard and in Recent Projects, because both read one
   Drift stream.

3. **Neutral folder glyph for every project.** `AppSizes.projectThumb` (76dp)
   well, blue600 folder icon. `project-thumb-reducer.webp` is **not** used as a
   generic thumbnail and remains in the asset set for its proper Phase 06 use. No
   component type is inferred from a project name.

4. **Nothing redesigned.** The dashboard's default composition matches the
   reference: app bar with title and subtitle, segmented bands, project cards with
   a 76dp thumbnail, name, chip and kebab, a floating "+" bottom-right, and the
   nav bar. Search and sort sit in the app bar because the reference has neither
   inline, and putting them in the body would have changed the approved layout.

---

## 3. Where the reference could not be followed, and why

The reference shows four Phase 02–06 artefacts on the details screen: Parts 2,
Designs 1, Cut Plan "Ready", Quote —, and a Material Estimate of 18.4 kg / 4.6 m².

**None is rendered.** They are fabrication and calculation engines that do not
exist, and a fabricated material estimate is the single most dangerous thing a
workshop application could display. The details screen carries the real record —
name, created, last modified, storage — and one honest card stating what is not
available. A test asserts the absence of fabricated values.

Similarly, the reference's `In Progress / Completed / Draft` chips and
`Active / Draft / Completed` segments required a `status` column. The owner
authorised timestamp chips and date bands instead; no status is stored or
invented.

---

## 4. Schema and architecture preservation

- Schema unchanged, no migration, `schemaVersion` still 1.
- `ProjectRepository` gained `watchById` and `watchList`; existing members and
  signatures untouched, so the existing `_FakeRepo` still compiles.
- All filtering, sorting and search happen in SQL, not by loading every row: a
  shop with hundreds of jobs should not materialise the table to show today's.
- `watchList`'s defaults reproduce `watchRecent`'s ordering exactly, so Home
  cannot drift when the dashboard adds options.
- The Today / This Week / Older boundaries are defined once in
  `ProjectDateBands` and used by both the SQL and the UI.
- `ProjectActions` is the only write path; reads stay Riverpod streams.

---

## 5. Tests

Three new files, **no pre-existing test file modified** (verified: `git diff` on
`app/test/` outside `projects/` is empty, so all 153 are structurally intact).

| File | Covers |
|---|---|
| `project_name_test.dart` (21) | empty/whitespace, trimming, newline collapsing, 120-char boundary, rune counting for non-Latin and emoji, date formats, band boundaries, band mutual exclusivity |
| `project_actions_test.dart` (12) | create/rename/delete happy paths, rejection without a database call, no-op rename not moving `updatedAt`, database failure mapped to a result not an exception, both entry points sharing one rule set |
| `projects_screen_test.dart` (14) | empty, populated, error + retry, search, no-matches vs false-empty, date band filtering, sort reordering, row → details, details honesty, delete confirmation (cancel and confirm), create → dashboard → Home sync, rename route loading by id, unknown id, Projects still highlighted |

---

## 6. Static audit improvements (v3.2)

Two false positives found in my own checks by running them against the new code:

- **Raw strings.** `r'\'` was lexed with escape processing, swallowing the
  closing paren and reporting a false `UNCLOSED`. Proven by injection to still
  catch genuine imbalance afterwards.
- **Multi-line imports.** A wrapped `show ProjectFilter;` continuation was
  reported as a directive after declarations.

The directive check was re-proven against the actual Batch 2 defect after the fix.

---

## 7. Verification limitations — read this

**I have not run `flutter analyze`, `flutter test` or a build.** Everything below
is unverified:

1. **That the suite passes.** The three new files add ~47 tests. Test bodies were
   written against production strings and I verified every asserted string exists
   in the source, but a widget test can still fail on a finder, an animation
   frame or a layout overflow.
2. **That `drift_dev` regenerates cleanly.** `app_database.g.dart` is not
   committed. `watchProjectList` uses `Expression<bool>`, `isBiggerOrEqualValue`,
   `isSmallerThanValue`, `like(..., escapeChar:)` and `collate(Collate.noCase)` —
   I verified each against drift's published source, but the generated code is
   only produced on your machine.
3. **Whether `Collate.noCase` on an unindexed column is fast enough** at your data
   size. Correctness is not in doubt; I have no device.
4. **Layout at 320dp and 200% text.** Segments scroll horizontally rather than
   shrinking type, and chips/cards grow rather than clip, but I cannot measure it.

Expected first-run friction: `build_runner` must run before `flutter analyze`
will resolve `$ProjectsTable` and the companion types.

```
cd app && flutter pub get && dart run build_runner build --delete-conflicting-outputs
        flutter analyze && flutter test
```
