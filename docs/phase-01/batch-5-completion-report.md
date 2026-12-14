# Phase 01 — Batch 5 Completion Report

**Scope:** Global search · Library foundation · Data & Storage (backup, restore, recovery)
**Status:** Implemented locally; **awaiting your review and a push** — the commits are not on GitHub yet, so **no GitHub Actions run exists for Batch 5**. See §9.
**Commits (local, on top of `f00e0e4`):**
`cdba797` → `4ada775` → `adffe78` → `04ee715` → **`3a92102c08701890867477767a0f615a8767fdef`** (latest)
**Last verified CI run:** [#49270635596](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49270635596) — `f00e0e4`, success, 283 tests (the accepted baseline; it does **not** include Batch 5)
**Local verification:** analyzer `No issues found!`; `flutter test` → **404 passed**.
**Phase 02 has not begun.**

---

## 1. What was delivered

| # | Delivered | Evidence |
|---|---|---|
| 1 | **Global search** — real search over saved projects, the 6 tool modules, and app destinations; 4 filter segments; Parts honest | Previews 01–03; 35 tests |
| 2 | **Home pill wired to search** — replaced the "not wired up yet" dialog; pill appearance unchanged | 2 router tests |
| 3 | **Library** — 4 approved categories, each honest about what is not there yet | Previews 04–05; 9 tests |
| 4 | **Data & Storage** — one screen, coherent flow: overview → export → restore preview → confirm → done/failed; recovery card | Previews 06–10; 14 tests |
| 5 | **`.mwp` backup format** — canonical UTF-8 JSON, SHA-256, strict version acceptance | 30 format tests |
| 6 | **Restore policy** — verified pre-restore recovery snapshot, one SQLite transaction, rollback on failure | 28 repository tests |
| 7 | **Android document access** — SAF via `file_picker`; no storage permission; app-private recovery snapshot | §5 |
| 8 | **TD-011 review** — unreadable settings now fails the backup honestly instead of silently omitting preferences | 2 + 28 tests |
| 9 | **Post-restore sync** — dashboard, Home, search, units, onboarding all reload | 3 tests |
| 10 | **10 real widget previews** | §8 |

---

## 2. Decisions applied

All seven owner decisions were applied as written:

| ID | Decision | Outcome |
|---|---|---|
| D1 | `.mwp` JSON v1 / schema 2, accept only exact versions | Implemented; older and newer both rejected as unsupported |
| D1a | Add `crypto` for SHA-256 | Added direct (`crypto: ^3.0.3`) |
| D2 | Keep Parts honest-empty | Parts segment states Phase 02; never returns a fabricated part |
| D3 | Library honest-empty now | 4 categories, availability lines, no records/counts |
| D4 | Replace-with-verified-pre-restore-snapshot | Implemented as a fixed step order (§4) |
| D5 | Verification as a flow state, not a new screen | `_Failed` is a state of Data & Storage; no separate route |
| D6 | `file_picker` (SAF) instead of a hand-written platform channel | **Recorded:** one new dependency for Android document access; no permission declared; see §5 |
| D7 | Settings subtitle "Back up and restore your projects." | Applied; the two tests asserting the old copy updated |

---

## 3. Backup format specification — `.mwp`

**Encoding:** UTF-8 JSON, canonical (object keys sorted lexicographically, no whitespace). Deterministic, so the checksum is stable for the same data.

**Top level**

| Key | Type | Value |
|---|---|---|
| `format` | string | `mwp-backup` |
| `formatVersion` | int | `1` — the only accepted value |
| `schemaVersion` | int | `2` — the only accepted value |
| `createdAt` | string | ISO-8601 UTC |
| `appId` | string | `com.mwp.workshop` |
| `manifest` | object | `projectCount`, `liveProjectCount`, `deletedProjectCount`, `settingsRecords` (1 or 0) |
| `contents` | object | `projects[]`, `settings` (object or `null`) |
| `checksum` | string | lowercase hex SHA-256 of the canonical form with `checksum` removed |

**Project record** — `id` (1–64 chars, trimmed), `name` (non-empty, ≤120), `createdAt`, `updatedAt`, `deletedAt` (null or ISO-8601). Sorted by `id`. **Soft-deleted projects are included.**

**Settings record** — `unitSystem` (`metric` | `imperial`), `onboardingCompleted` (bool), `createdAt`, `updatedAt`. An absent row is `settings: null` with `settingsRecords: 0`.

**Size limit** — `kBackupMaxBytes = 8 MB`, checked before parsing.

**What a backup is not:** it is not encrypted, not signed, and contains no attachments, calculations, catalogue records or artefacts — none exist. A checksum detects corruption; it does not prove who made the file, because anyone editing the file can recompute it. The UI says so in those words.

---

## 4. Restore and recovery guarantees, and the evidence

**Fixed order** — each step aborts the whole operation, and **nothing is written to the database before step 4**:

1. Snapshot the current database (plain read).
2. Write the snapshot to app-private storage (temp file, flush, length check, atomic rename).
3. **Read it back from storage and parse it** — verified, not assumed.
4. Replace everything in **one SQLite transaction** (`delete`, then `insert`: projects + settings).

| Guarantee | Evidence |
|---|---|
| No DB change before full validation | 28 repository tests; validation tests assert the DB is unchanged |
| No transaction open while the user is deciding | validation and preview are plain reads; the transaction wraps only step 4 |
| Snapshot is exactly the pre-restore state; overlapping operations cannot interleave | serial queue; "two overlapping restores are serialised, not interleaved" |
| Interrupted/failed replace leaves the original intact | "a failed replacement transaction rolls back completely" — fails mid-transaction after the delete; original row + settings both present |
| Recovery never overwrites the only usable snapshot | "reports the snapshot it has, then restores it" asserts the snapshot still holds the original |
| Failed recovery preserves state | "a recovery that fails leaves the data as it was" |
| Reported counts are real | counts are read back from the database, not taken from the manifest |
| After success every surface reloads | 3 post-restore sync tests (dashboard, Home, search, units, onboarding; plus absent-settings → defaults) |
| An unreadable settings record cannot be backed up into a lie | `backupReadFailed`; restore aborts before write if the snapshot cannot be built |

---

## 5. Dependencies and native changes

| Change | Detail |
|---|---|
| `crypto: ^3.0.3` | Direct (was transitive). SHA-256 only. |
| `file_picker: ^8.1.2` | Resolved **8.3.7**. Pulls `cross_file 0.3.5+5`, `flutter_plugin_android_lifecycle 2.0.35`, `win32 5.15.0`. SAF: `ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT`. **Superseded:** 8.x hard-codes `compileSdk 34` and broke the owner's release build; CVE-2026-38093 then rejected every version through 10.3.10; now `file_picker: ^13.6.3` — see `batch-5-android-build-correction.md` §10. |
| `pubspec.lock` | +34 / −1 |
| App manifest | **Unchanged — zero `uses-permission`.** No `MANAGE_EXTERNAL_STORAGE`, no FileProvider. |
| `file_picker` manifest | Only `<queries>`; **no permissions**. |
| `MainActivity.kt`, `build.gradle.kts` | **Unchanged.** `app/android/**` untouched. |

**D6 recorded:** `file_picker` was chosen over a hand-written platform channel because a correct SAF implementation must handle activity-result plumbing, URI grant persistence and intent flags; getting that wrong loses user files. It is the only new Android-facing dependency for Batch 5 and it declares no permission.

---

## 6. Files changed

**Production (`app/lib/`)**

| File | |
|---|---|
| `core/providers/app_providers.dart` | M — `allProjectsForSearchProvider`, backup gateway/repository/status providers |
| `core/router/app_router.dart` | M — `/search`, real `/library` + `/library/:id`, `/settings/data` → `DataStorageScreen` |
| `core/router/app_routes.dart` | M — `search` |
| `data/database/app_database.dart` | M — `readAllProjectsForBackup`, `readSettingsRowForBackup`, `replaceAllForRestore` (one transaction) |
| `data/repositories/android_backup_file_gateway.dart` | A — SAF + app-private recovery storage |
| `data/repositories/backup_file_gateway.dart` | A — file boundary interface |
| `data/repositories/backup_repository.dart` | A — export, validate, restore, recover |
| `features/backup/domain/backup_format.dart` | A — `.mwp` format, canonical JSON, checksum, validation |
| `features/home/presentation/home_screen.dart` | M — `_openSearch` replaces the explainer dialog |
| `features/library/presentation/library_screen.dart` | A — Library + category destination |
| `features/search/domain/search_index.dart` | A — index, query, filters |
| `features/search/presentation/global_search_screen.dart` | A — search screen |
| `features/settings/application/data_storage_controller.dart` | A — flow controller |
| `features/settings/presentation/data_storage_screen.dart` | A — Data & Storage |
| `features/settings/presentation/models/data_storage_controller.dart` | A — flow state + honest wording |
| `features/settings/presentation/settings_screen.dart` | M — subtitle |

**Tests (`app/test/`)** — 8 new files, 2 modified (`settings_screen_test.dart` for the approved copy). **Tooling:** `app/tool/preview/batch5_previews.dart`. **Preview images:** `docs/phase-01/batch-5-previews/*.png` (10).

---

## 7. Automated verification — and its limits

**Auto-verified (local, this sandbox):**
- `flutter analyze` → **No issues found!**
- `flutter test` → **404 passed** (283 preserved + 121 new).
- `dart run build_runner build` — not re-run: the schema is unchanged (still v2) and no table or column changed, so there is no generated-code delta. `app_database.g.dart` is unchanged.
- `git diff --check` clean on every commit.

| New test file | Tests |
|---|---|
| `test/features/backup/backup_format_test.dart` | 30 |
| `test/data/backup_repository_test.dart` | 28 |
| `test/data/backup_post_restore_sync_test.dart` | 3 |
| `test/features/search/search_index_test.dart` | 16 |
| `test/features/search/global_search_screen_test.dart` | 19 |
| `test/features/library/library_screen_test.dart` | 9 |
| `test/features/settings/data_storage_screen_test.dart` | 14 |
| `test/core/white_on_white_guard_test.dart` | 2 |

**Genuinely verified vs simulated — stated plainly:**

| Verified automatically | **Not** verified automatically |
|---|---|
| Database logic on real SQLite: transaction atomicity, rollback, constraint failure, serialised restores, recovery, post-restore sync | Android's real document picker: `ACTION_CREATE_DOCUMENT` / `ACTION_OPEN_DOCUMENT`, content-resolver reads/writes, provider failures, revoked grants |
| Format validation, canonicalisation, checksum, every rejection | Real storage-full, unreadable document, interruption, activity recreation |
| Search behaviour and the full route table (real router) | Real device rendering, fonts, density, back gesture, keyboard |
| Library honest states; flow states and confirmations; 320dp/200% layouts | Physical upgrade from your schema-v1 APK (migration is covered by the Batch 4 file-based tests, not run on a device here) |

The file gateway is a fake in every automated test except the Android implementation itself, which is not unit-tested — it needs a device.

---

## 8. Rendered previews

`docs/phase-01/batch-5-previews/` — real widget renders (`flutter test tool/preview/batch5_previews.dart --update-goldens`), real Manrope fonts, Material icon glyphs, real bundled artwork, real in-memory SQLite, fake gateway:

01 search results · 02 Parts honest state · 03 empty query · 04 Library · 05 Library category · 06 Data & Storage overview · 07 restore preview · 08 confirmation dialog · 09 restore done · 10 rejected file

**The previews caught a real defect.** `AppTypography.cardTitle` / `cardSubtitle` are white — they sit over Home's task-card artwork. The new screens first used them on white cards, rendering the titles invisible; the widget tests still passed because the `Text` widgets existed. Fixed to ink tokens matching the existing Settings row, and `white_on_white_guard_test.dart` now refuses any near-white text on these screens.

---

## 9. CI — outstanding

The Batch 5 commits are **local only**. This sandbox has no GitHub credential: `git push` fails with "could not read Username", `TOKEN`/`GH_TOKEN` are unset, and there is no `~/.git-credentials`.

- **Latest Actions run:** `#49270635596` → `f00e0e4`, success, 283 tests. That is the **baseline**, not Batch 5.
- **No Actions run exists for any Batch 5 commit.** The automated verification authority has not yet judged Batch 5.
- Outstanding action: push `f00e0e4..3a92102` to `main`, then monitor that commit's run.

---

## 10. Device verification checklist — all five batches

Not yet performed. Items marked **[auto]** are covered by automated tests; items marked **[device]** can only be confirmed on hardware.

**Install and upgrade**
1. [device] Fresh install on a clean device: app opens, onboarding appears.
2. [device] Install this build **over your schema-v1 APK without uninstalling**: existing projects are all present and unchanged; onboarding is not re-shown if it was completed.
3. [auto] v1 → v2 migration on a real file behind the app's database class (Batch 4 tests).

**Onboarding and preferences**
4. [device] Welcome → Units → choose Imperial → relaunch: Units shows Imperial.
5. [auto] Settings Units and onboarding write the same single row; `CHECK (id='app')`.

**Project management**
6. [device] Create, rename, delete a project; relaunch; state persists.
7. [auto] Name validation, soft delete, dashboard filters/sort/bands, Home recent projects.

**Search**
8. [device] Type in the Home pill → search opens pre-filled and filtered; Back returns to Home.
9. [device] Search a project name (case-insensitive), a tool, and "backup" (finds Data & Storage).
10. [device] Parts segment says the catalogue arrives Phase 02; no invented parts.
11. [device] Clear button clears the field and returns to the empty state; 200% text, 320dp — no clipping.

**Library**
12. [device] Four categories, each with its Phase availability line; tapping opens the category screen; Back returns.

**Android document selection**
13. [device] Export: `ACTION_CREATE_DOCUMENT` opens; save to Downloads; file appears with `.mwp`.
14. [device] Cancel the save dialog → returns to overview, nothing reported as saved.
15. [device] Choose a file via `ACTION_OPEN_DOCUMENT`; pick a non-backup file → "That file could not be read"; your data unchanged.
16. [device] Pick a very large file → "That file is too large" (8 MB limit), nothing read.
17. [device] Rotate / background-and-return during selection; repeated taps do not start two operations.
18. [device] Confirm no storage permission prompt ever appears (there is none in the manifest).

**Backup and restore**
19. [device] Export with projects + a deleted project + preferences; preview shows the file's date, real counts; the confirmation names your current project count.
20. [device] Cancel the confirmation: nothing changes.
21. [device] Confirm: restore completes, reports the real counts, Projects/Home/search/Units all reload.
22. [device] Edit one character in the `.mwp` file and import → checksum error; data unchanged.
23. [device] Restore a backup that has no preferences → Units falls back to defaults.

**Recovery snapshot**
24. [device] After a restore, Data & Storage shows the Recovery copy card.
25. [device] Recover from it → confirms, restores the previous state, and the snapshot is still present.
26. [device] Kill the app mid-restore, reopen: data is either the complete original or the complete restored state — never mixed.

**Offline and privacy**
27. [device] Airplane mode: everything works; no network call is attempted (no INTERNET permission).

**Accessibility and visuals**
28. [device] TalkBack: each row reads as one control; segments announce selected state; clear button reachable.
29. [device] 200% font, 320dp: no overflow on any Batch 5 screen; destructive controls still 48dp.
30. [device] Visual comparison against the approved design references and the 10 previews.

Use disposable projects for all destructive steps.

---

## 11. References reused

- V4 `backup` / `export-preview` / `restore` / `restore-error` / `restore-success` → the one-screen Data & Storage flow and its wording.
- V4 `Global search` → the pill + 4 segments + grouped results.
- V4 `Library` → the 4 category rows.
- Existing `DeleteProjectDialog` → the destructive confirmation pattern (danger action, Cancel always available).
- Existing `SettingsRow` / `SettingsHeaderGear` / `NotAvailableScreen` patterns; existing `AppTypography` tokens (ink ramp; the white `cardTitle`/`cardSubtitle` deliberately **not** used on white cards).
- Existing bundled artwork (`assets/images/tools/*.webp`) for the Library rows — no new artwork generated.

---

## 12. Remaining limitations and technical debt

- Search has no parts, materials or calculation results — none exist. No FTS index; the index is an in-memory list.
- Library categories are honest empty states; the catalogues are Phase 02/03/08.
- Export & Reports and About remain honest placeholders (outside Batch 5 scope).
- A backup is plain text: not encrypted, not signed; the checksum detects corruption, not a deliberate edit with a recomputed hash.
- One recovery point only (the most recent pre-restore snapshot), app-private, replaced by the next restore. No scheduled or background backups.
- Restore accepts only the exact format/schema version; no older-version migration path.
- Android document selection is implemented but not exercised on hardware in this sandbox (§7).
- `core/units` (TD-007) remains the mandatory prerequisite before any dimensional engineering work.
- TD-011 is addressed for the backup path (an unreadable settings record fails the backup honestly); the first-launch gate's "safe, no opinion" behaviour is unchanged and still recorded.

---

## 13. Not done, per instruction

- Phase 02 has not begun.
- No schema migration (still v2).
- No new artwork or redesign; approved Home/Tools designs and the Home pill appearance are unchanged.
- No unrelated dependency upgrades; `app/android/**` untouched.
- Nothing claimed as physically verified.
