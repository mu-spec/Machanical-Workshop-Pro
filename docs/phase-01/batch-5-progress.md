# Batch 5 — progress and state

**Status:** implementation, tests, analyzer and previews complete locally. **Not yet pushed** — see §6.
**Last updated:** 12 December 2026.
**Baseline:** `f00e0e4` (Batch 5 reference audit; CI run `49270635596` success, 283 tests, schema v2).
**Batch 5 commits (local, on top of `f00e0e4`):**

| Commit | What |
| --- | --- |
| `cdba797` | Global search, Library foundation, `.mwp` format, backup + restore/recovery repositories, Android file gateway |
| `4ada775` | Data & Storage flow (one screen, coherent states), Settings subtitle, TD-011 review |
| `adffe78` | 116 new tests; search category/filter/clear-button corrections |
| `04ee715` | Post-restore sync test |
| `3a92102` | Fix white-on-white text the previews caught; 10 real previews |

---

## 1. What was built

### Global search
- Real search over **saved projects** (case-insensitive name), the **six tool modules**, and **app destinations** (Home, Tools, Projects, Library, Settings, Units, Data & Storage, Export & Reports, About).
- One implementation, two entry points: the Home search pill (`_openSearch` → `pushNamed('search', q:)`) and the `/search` route. The old "Search is not wired up yet" dialog was removed.
- Four filter segments kept (All / Tools / Parts / Projects). **Parts** states plainly that the validated mechanical parts catalogue arrives in Phase 02 — no fabricated entries, tools are never relabelled as parts.
- Results grouped under Projects / Tools / Destinations. Destinations get their own category so the Tools filter means tools only.
- Empty-query state, genuine no-results state, clear action, selecting a category with an empty box browses that category.
- `allProjectsForSearchProvider` reads every live project (`watchList()` default), **not** the dashboard's filtered `projectListProvider`.
- No FTS migration; the index is a plain list (`kStaticSearchEntries` + dynamic project entries) so a later catalogue is added by appending entries.

### Library
- Four approved categories in the reference's order: Mechanical parts, Materials, 3D models, Saved references.
- Each row shows an honest availability line (Phase 02 / Phase 03 / Phase 08 / "Nothing saved yet") and opens a real destination (`/library/:id`) with the same statement.
- Artwork reused from existing bundled assets (`assets/images/tools/*.webp`); no new artwork generated, no fabricated counts, grades or designations.
- Categories are data (`kLibraryCategories`), so a future catalogue replaces the honest empty state without changing the screen.

### Data & Storage
- Replaces the placeholder route. One screen, one flow, coherent states: overview → exporting/validating/restoring → exported / restore preview / restore done / recovered / failed. Reference: V4 `backup`, `export-preview`, `restore`, `restore-error`, `restore-success`.
- Overview states what a backup contains (every project record, preferences, deleted projects kept; attachments/calculations/parts: none exist yet) and that the checksum is **integrity, not authenticity or encryption**.
- Restore preview shows the file's creation date, real contents, the **actual current live project count**, and explains that projects absent from the file are removed; preferences are replaced too.
- Destructive confirmation follows the existing `DeleteProjectDialog` pattern (danger-coloured action, Cancel always available).
- Recovery copy card appears when a verified pre-restore snapshot exists, with its own confirmed recovery action.
- Settings subtitle → **"Back up and restore your projects."** (tests updated). Units, Export & Reports and About keep their rows; Appearance stays omitted.

### `.mwp` backup format (v1, schema 2)
UTF-8 JSON, canonical (keys sorted, no whitespace), SHA-256 over everything except the `checksum` field.

Top-level keys: `format` (`mwp-backup`), `formatVersion` (1), `schemaVersion` (2), `createdAt`, `appId` (`com.mwp.workshop`), `manifest { projectCount, liveProjectCount, deletedProjectCount, settingsRecords }`, `contents { projects[], settings|null }`, `checksum`.

- Accepts only format version 1 and schema version 2; older/newer rejected as unsupported.
- Projects sorted by id; all fields preserved at drift precision (epoch seconds): id, name, createdAt, updatedAt, deletedAt.
- Soft-deleted projects included. An absent settings row is `settings: null` + `settingsRecords: 0` — never fabricated.
- `kBackupMaxBytes = 8 MB`, checked before parsing.

### Integrity validation (all before any DB change)
Size → UTF-8 → JSON → top-level object → format id → formatVersion → schemaVersion → appId → createdAt → checksum (before contents are interpreted) → manifest → contents → per-project id/name/timestamps → duplicate ids → settings unit system/boolean → actual vs manifest counts.
`BackupRejection`: `unreadable, tooLarge, notText, malformedJson, notABackup, unsupportedFormatVersion, unsupportedSchemaVersion, invalidStructure, duplicateProjectId, invalidProjectId, invalidProjectName, invalidTimestamp, invalidSettings, countMismatch, checksumMismatch` — each maps to one honest sentence in the UI.

### Restore policy and recovery snapshot
`BackupRepository.restore()` order, each step aborting the whole operation on failure:
1. snapshot current database (read);
2. write snapshot to app-private storage (temp file + flush + length check + atomic rename);
3. **read it back from storage and parse it** — verify, don't trust the write;
4. replace everything in **one SQLite transaction** (`delete` then `insert`, projects + settings).

- No transaction is open while the user decides; validation and preview are plain reads.
- All restore/recovery operations go through one serial queue, so overlapping operations cannot interleave and the snapshot is exactly the pre-restore state.
- Any failure in step 4 rolls back completely (proved by a test that fails mid-transaction after the delete).
- Recovery from the snapshot uses the same transaction and **does not** overwrite the usable snapshot with the state it is replacing.
- After success the UI reports counts **read back from the database**, not from the manifest.
- TD-011 intersection: an unreadable settings record now fails the backup honestly (`backupReadFailed`) instead of silently omitting preferences; a restore whose snapshot cannot be built aborts before any write.

### Android document access
`file_picker` 8.3.7 (SAF: `ACTION_CREATE_DOCUMENT` for `saveFile`, `ACTION_OPEN_DOCUMENT` for `pickFiles`). No `uses-permission` in the app manifest, none in the plugin manifest (only `<queries>`), no `MANAGE_EXTERNAL_STORAGE`, no extra FileProvider, no hand-written platform channel. Recovery snapshot lives in app-private support directory (`recovery/recovery-snapshot.mwp`).

---

## 2. Dependencies and native changes

| Change | Detail |
| --- | --- |
| `crypto: ^3.0.3` | Direct (already transitive via drift). SHA-256 only. |
| `file_picker: ^8.1.2` | Resolved 8.3.7; pulls `cross_file`, `flutter_plugin_android_lifecycle`, `win32`. SAF document access. **Superseded** — 8.x pins `compileSdk 34` and failed the release build; CVE-2026-38093 then rejected versions through 10.3.10; now `file_picker: ^13.6.3`, see `batch-5-android-build-correction.md` §10. |
| `pubspec.lock` | +34 / −1. |
| Android config | **No changes.** `app/android/**` untouched. `MainActivity.kt` unchanged. |

---

## 3. Tests

| File | Tests |
| --- | --- |
| `test/features/backup/backup_format_test.dart` | 30 |
| `test/data/backup_repository_test.dart` | 28 |
| `test/data/backup_post_restore_sync_test.dart` | 3 |
| `test/features/search/search_index_test.dart` | 16 |
| `test/features/search/global_search_screen_test.dart` | 19 |
| `test/features/library/library_screen_test.dart` | 9 |
| `test/features/settings/data_storage_screen_test.dart` | 14 |
| `test/core/white_on_white_guard_test.dart` | 2 |
| **New** | **121** |
| Preserved | 283 |
| **Total** | **404** — all pass |

Analyzer: **No issues found!**

**What is genuinely exercised vs simulated.** The database is real (`NativeDatabase.memory()` behind the app's `AppDatabase`, real schema, real `CHECK (id = 'app')`, real drift transaction). The file gateway is a fake in everything except `AndroidBackupFileGateway`, which is not unit-tested (it needs a device). Android's real document picker, real content resolver behaviour, real storage-full and activity-recreation cases are **not** covered by automated tests — see the device checklist.

---

## 4. Previews

`docs/phase-01/batch-5-previews/` — 10 PNGs rendered from the real widgets (`app/tool/preview/batch5_previews.dart`, real fonts/icons/artwork, in-memory SQLite, fake gateway):

`01-search-results` · `02-search-parts-honest` · `03-search-empty-query` · `04-library` · `05-library-category` · `06-data-storage-overview` · `07-restore-preview` · `08-restore-confirm` · `09-restore-done` · `10-restore-rejected`

Regenerate: `flutter test tool/preview/batch5_previews.dart --update-goldens`

**The previews found a real defect**: `AppTypography.cardTitle`/`cardSubtitle` are white (for Home's task cards over artwork); the new screens first used them on white cards, so titles rendered invisible. Fixed to ink tokens; `white_on_white_guard_test` now refuses near-white text on those screens.

---

## 5. Deliberate limitations

- Search has no parts, materials or calculation results — none exist. No FTS index.
- Library categories are honest empty states; no catalogue data.
- Export & Reports and About remain honest placeholders (unchanged, out of Batch 5 scope).
- A `.mwp` backup is plain text: not encrypted, not signed. A checksum detects corruption, not tampering by someone who recomputes it.
- One recovery point only (the most recent pre-restore snapshot), app-private, replaced by the next restore.
- Restore requires the exact format and schema version; there is no older-version migration.
- `core/units` (TD-007) is still the mandatory prerequisite before dimensional engineering work.

---

## 6. Push / CI state — action required

The Batch 5 commits are **local only**. This sandbox has no GitHub credential (`git push` fails with "could not read Username"; `TOKEN`/`GH_TOKEN` unset; no `~/.git-credentials`). No Actions run exists for any Batch 5 commit.

- Last verified CI run: `49270635596` — `f00e0e4`, success, 283 tests.
- Because the commits are unpushed, **the GitHub Actions verification authority for Batch 5 has not run.** Pushing the branch and monitoring the run is the first outstanding action.
