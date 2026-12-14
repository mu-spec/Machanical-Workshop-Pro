# Phase 01 — Batch 5 Reference Audit

**Scope:** Global search · Library foundation · Data & Storage · Backup creation ·
Backup verification · Safe restore · Settings integration · Final foundation
integration and QA.

**Status:** Audit and preparation only. **No Batch 5 production implementation has
been written, and none may begin until the scope and the decisions in §11 are
approved.**

**Verified baseline this audit was taken against** — `f0967f1` for the accepted
Batch 4 scope, the two Batch 4 corrections you asked for in `43706ea`
(Actions run [#49269108835](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49269108835)),
and this audit committed as `58c9326`
(Actions run [#49270239589](https://github.com/mu-spec/Machanical-Workshop-Pro/actions/runs/49270239589) —
`No issues found!`, `+283`). §1 records what those corrections were and why.

---

## 0. How to read this

There are three separate authorities for this batch, and they disagree in places —
by design, because they were written at different times and cover different things.

| Authority | What it governs | Weight |
|---|---|---|
| `docs/final-design/` (Master Design V4) | The visual design of the Foundation screens | **Layout authority**, but the package itself says *"Status: coordinated design review candidate, not implementation authorization"* and *"Every preview is subject to owner approval"* |
| `docs/product/PRD.md` + `docs/architecture/architecture.md` | What the feature must do and how it is built | **Requirement authority** |
| The app as it exists on `43706ea` | What is actually implemented and tested | **Fact** — scope starts from here |

Where the V4 package says "simulated" or "review states only", it is describing its own
browser prototype, not the feature. The feature is real; the prototype is a picture of
it. That distinction is the single most important thing to hold onto in this batch,
because the prototype's backup screens are explicitly *not real file operations* and its
search results are explicitly *illustrative*.

---

## 1. Batch 4 clarifications — asked, checked, and corrected

You asked two direct questions. Both turned out to be genuine defects. Both are fixed
and verified in `43706ea`; the 268 tests from the accepted baseline are preserved and
15 more were added, for **283**.

### 1.1 Can asynchronous initialisation or a cold-start deep link bypass onboarding?

**No longer.** Before the correction, the answer was *yes, on a real device*.

**What was wrong.** `createAppRouter` passed no `refreshListenable`, so the redirect
was consulted exactly once — when the router processed its first location, before the
settings stream had emitted. It read `null`, returned "no opinion", and was never asked
again. On a device, the SQLite read loses that race, so a **fresh install landed on
Home instead of the welcome flow**. A synchronous test fake hides it completely, which
is why the baseline suite was green: both existing router tests call `createAppRouter`
without a container, so the redirect returned `null` in every one of them. The gate had
**zero test coverage** while my Batch 4 report claimed router tests evidenced it. That
claim was wrong, and I have corrected the record rather than restating it.

**Why the obvious fix was not enough.** Adding `refreshListenable` made the redirect
run again — and it still saw `completed = null`. The listener fires from inside
Riverpod's notification for `appSettingsProvider`, and a dependent provider's
recomputation is deferred while that notification is in flight. So the gate re-read a
stale value and declined to navigate a second time. The gate now owns the last known
answer itself, which makes the ordering irrelevant.

**Deep links.** The gate also only redirected away from `/`. A cold-start deep link (a
shortcut, a notification, an OS-restored route) on an un-onboarded install would have
reached real screens with onboarding unresolved. It now sends **any** un-onboarded
location to `/welcome`, and leaves every other route alone once completed.

**Flicker.** Three properties are now tested, not asserted:
- while the preference is unknown (`null`), there is **no navigation at all** — the
  answer is never guessed, so no welcome flash for a returning user;
- the destination **converges and stays put** across subsequent frames;
- launching never writes a preference — the gate reads only.

**Fifteen tests** in `test/features/onboarding/first_launch_gate_test.dart`, using a
repository whose first read is deliberately slow. **Eight of them fail with the fix
removed** — I removed it and checked. Coverage: fresh install with a late read;
returning user; unanswered read; unreadable settings row; convergence; four deep-link
targets × both onboarding states; completed install bouncing off `/welcome`; no writes.

**One honest residual.** If the settings row is genuinely unreadable, the error becomes
a `null` preference, so the gate keeps its "no opinion" behaviour and the app stays on
Home rather than blocking behind an exception. That is safe, and tested to not crash,
but it is not ideal — a corrupt preference means onboarding is never offered. Recorded
as **TD-011**.

### 1.2 Does the schema enforce a single settings row?

**It did not. You were right.** `id` was a primary key with no `CHECK`, so `'app'` was
unique but `INSERT ... VALUES ('another', ...)` succeeded — and so did `'APP'`. I proved
it: three settings rows coexisted. The app only ever reads `id = 'app'`, so the
invariant held by luck; but both the code comment and a test claimed the schema enforced
it, and neither was true.

**Fix.** `id` is now `NOT NULL CHECK (id = 'app')`. Only `'app'` can exist, so the table
can hold exactly one row. Verified by probe: `'app'`, `'another'` and `'APP'` are now
all rejected, and the migration test asserts `'another'`, `'APP'`, `' app'` and `'app2'`
are refused against the **emitted DDL**, so both the fresh-install path and v1 → v2 are
covered.

**No schema migration was introduced.** `app_settings` was created in schema 2 and no
build carrying version 2 has been distributed, so this changes the shape schema 2 has
always had rather than altering a shipped table. `schemaVersion` is still `2`.

### 1.3 What is preserved

All Batch 4 functionality and all 268 accepted tests are intact; 283 pass,
`No issues found!`. No Home, Tools or Projects change. No dependency change.

---

## 2. Existing functionality — what Batch 5 inherits

Taken from the source, not from memory.

| Area | State on `43706ea` |
|---|---|
| Shell | Four destinations (Home, Tools, Projects, Library). Library is an honest `NotAvailableScreen`. |
| Home | Approved physical layout, search pill, three task cards, Recent Projects. |
| Tools | Six module routes, each honest-unavailable. |
| Projects | Full CRUD: list with search/filter/sort, create, detail, rename, soft-delete. |
| Settings | Four honest rows. **Units is real**; Data & Storage, Export & Reports and About are honest placeholders with routes. |
| Onboarding | Welcome + Units, persistent, gated (now correctly). |
| Database | Schema **2**. Tables: `projects` (5 columns), `app_settings` (5 columns). No FTS, no attachments, no other tables. |
| Persistence | `DriftProjectRepository`, `DriftSettingsRepository`. Reads never write. |
| Dependencies | `go_router`, `flutter_riverpod`, `drift`, `sqlite3_flutter_libs`, `drift_flutter`, `path_provider`, `path`, `flutter_svg`. |
| Android | `minSdk 24`, `targetSdk 36`, **no permissions declared at all**, no `FileProvider`. |
| Tests | **283** passing. |

Three facts here drive most of this audit:

1. **There is no attachment, artefact or catalogue table.** The only user data in
   existence is `projects` and `app_settings`.
2. **There is no `INTERNET` permission, and that is a deliberate, publishable claim.**
   Nothing in Batch 5 may weaken it. A backup must be a local file, not a sync.
3. **`drift` is pinned at `^2.22.1` (2.31.0 resolved) and the architecture doc names
   FTS5.** Whether Android's bundled SQLite has FTS5 compiled in is not yet verified on a
   device — relevant to §5, not a blocker.

---

## 3. Scope resolution — five naming corrections before anything else

As in Batch 4, the brief's terms do not map one-to-one onto screens.

**3.1 "Global search" is both a feature and a screen.** The V4 package has a
`Global search` review view with a search pill, four filter segments (All / Tools /
Parts / Projects) and grouped results. Home already has a search pill that currently
opens an explainer dialog. These are the same capability reached two ways. One
implementation, two entry points — the pattern Batch 4 used for Units.

**3.2 "Library" is currently a destination, not a feature.** It is one of four bottom
tabs and today renders an honest placeholder. The V4 review view shows three category
rows — Mechanical parts, Materials, 3D models — plus "Saved references". **Every one of
those categories is a Phase 02+ capability.** Unresolved: what a Library *foundation*
actually contains. See §4.

**3.3 "Data & Storage", "Backup creation" and "Backup verification" are one screen's
subjects.** The V4 package has five separate review views for this: `Backup & restore`,
`Export backup`, `Restore backup`, `Invalid backup`, `Restore complete`. The brief's
"Data & Storage" is the entry point; the rest are states of one flow. They must not
become five routes.

**3.4 "Settings integration" is not a screen.** It is the wiring: Data & Storage replaces
a placeholder row, its subtitle becomes truthful, and Units must continue to work
exactly as Batch 4 verified it. No new Settings row is created.

**3.5 "Final foundation integration and QA" is not a batch of code.** It is a milestone:
one consolidated physical-device plan across all five foundation batches (§9). Batch 5
should not invent new features to fill it.

---

## 4. Scope recommendation — what belongs in Batch 5 and what must not

This is the central decision this audit has to put to you.

### 4.1 Global search — build it, scoped to data that exists

**What exists to search:** projects (name, and status/date bands derived from them),
the six tool modules (static metadata: id, title, capability statements), the four
navigation destinations, and the Settings destinations. That is all. There is **no
parts catalogue, no material grades, no calculator index, no standards data.**

**Recommended scope:**
- A real search over **projects** (the only user-generated content) plus **tools and
  destinations** (static, real, and honest about being navigation).
- Results grouped by category, with the four filter segments from the V4 view.
- A real no-results state.
- Home's pill and the search destination share one implementation.
- **What it must not do:** show any invented part, bearing, material grade, standard,
  calculation or specification. The V4 prototype's own `Parts` examples ("Bearing
  Finder", "Fastener & thread identifier") are *tools*, not catalogue hits, and must be
  presented as tool results, not as found parts.

**The hard question:** the V4 view's filter has a `Parts` segment. With no parts
catalogue, that segment can only ever be empty. Options:
- **A** — omit the `Parts` segment until Phase 02 supplies data (honest, changes the
  approved layout);
- **B** — keep the segment and let it show a truthful "Parts search arrives with the
  catalogue" empty state (preserves layout, adds an affordance with no data behind it);
- **C** — treat tool results as the `Parts` segment (I do not recommend this: it
  relabels tools as parts).

This needs your decision — **D2**.

### 4.2 Library — a foundation of honest empty, or defer?

**What the V4 view shows is entirely Phase 02 material.** Mechanical parts, Materials
and 3D models are catalogues that do not and cannot exist yet (PRD roadmaps 02, 03, 08).
Building UI for them now would be building shells for data that is two phases away, and
the project's standing rule is that nothing may look operational when it is not.

**Recommended scope for the Library foundation:** keep it a real destination with its
approved chrome, but its content is the honest-unavailable state for each category —
what the Library *will* contain, owned by which phase, and that nothing is there yet.
No invented entries, no placeholder cards shaped like real records, no fabricated counts.

**The question:** does a "Library foundation" mean this honest-empty destination, or
does it mean deferring Library entirely until Phase 02 and leaving today's placeholder?
The brief lists it as a Batch 5 item, so I read it as the former — but it is your call
(**D3**).

### 4.3 What must not be built, however tempting

- No catalogue entries, no material grades, no standard designations, no bearing
  dimensions, no calculator index — none exist as validated data.
- No attachments in backups. The PRD's backup format mentions attachments; the app has
  **no attachment storage of any kind**. A backup that claims to include them would be
  lying.
- No cloud, no sync, no share-by-link. `INTERNET` is absent on purpose.
- No real cryptographic signing or encryption in Batch 5 — a plain checksum is integrity,
  not security, and the app should not imply it protects a backup.

---

## 5. References and gaps

### 5.1 Approved references for this batch

| Screen | Reference | Status |
|---|---|---|
| Global search | V4 `Global search` review view | **Design review candidate** — grouped results, 4 filter segments. Requires approval. |
| Library | V4 `Library` review view | **Design review candidate** — 3 category rows + Saved references. Content is Phase 02. |
| Data & Storage | V4 `Backup & restore` entry | Layout approved-in-shape. |
| Backup creation | V4 `Export backup` | "Review backup" card with record counts, destination. |
| Backup verification | — | **No reference exists.** The V4 prototype goes from file selection straight to a review card. Verification is a technical requirement (§6), not a designed screen. |
| Safe restore | V4 `Restore backup`, `Invalid backup`, `Restore complete` | Three states of one flow. |
| Settings integration | `13-settings.webp` (original) + V4 Settings | Batch 4 already implemented four rows; only the Data & Storage subtitle changes. |
| Interface states | V4 `Empty / loading / error` | Reusable state patterns, including a "Permission denied" state that references file access. |

### 5.2 Missing designs — gaps this audit cannot close without you

| Gap | Why it matters | Proposal |
|---|---|---|
| **No verification screen** | "Backup verification" is in the brief but not in the design package. The V4 prototype never shows a backup being read back and checked. | Propose: verification is a *state within* the restore flow, not a new screen — a "Checking this file" step before the review card. Needs approval (**D5**). |
| **No confirmation dialog design** | The V4 prototype shows a `confirm:restore` modal button but the destructive-confirmation copy and layout are not specified beyond "explicit confirmation". | Reuse the confirmed-confirmation pattern already used for project delete in Batch 3. Needs your confirmation that one pattern serves both. |
| **No backup-format specification** | The PRD says "versioned JSON backup + manifest/checksums and attachments" but no schema, no field list, no version negotiation is specified. | Propose a minimal format in §7. **This is D1 — the most consequential decision in the batch.** |
| **No restore-policy approval** | The V4 view says twice: *"Proposed replace policy: existing local records would be replaced only after confirmation. This policy requires owner approval."* | This audit does not decide it. §8 puts the options to you (**D4**). |
| **No search-result content for empty Parts** | See §4.1. | D2. |

### 5.3 Asset gaps

- **No new assets are required.** Search, Library, Data & Storage all use existing
  iconography. The V4 `Library` rows reference bearing/metal/motor imagery that already
  exists in `app/assets/images/`.
- If the `Parts` search segment is kept (D2 option B), it needs no artwork — only text.
- Existing asset-rights review (TD-004) is unchanged and out of scope.

---

## 6. Backup and restore safety — the core of this batch

This is the part where a defect means lost workshop records. It is specified here in
full; the audit does not implement it.

### 6.1 What is backed up

Only what exists: **projects** (all rows, including soft-deleted — they are the user's
records) and **app_settings** (the one row). Nothing else is in the database. A backup
format that lists "technical artifacts" or "attachments" would be describing data the
app cannot produce — **it must not**.

### 6.2 Format and version compatibility — D1

Proposal, for your approval:

```
workshop-backup.mwp   (a single JSON file, UTF-8)
{
  "format": "mwp-backup",
  "formatVersion": 1,
  "schemaVersion": 2,          // the database schema the backup was taken from
  "createdAt": "ISO-8601",
  "app": { "name": "Mechanical Workshop Pro" },
  "contents": {
    "projects": [ { "id", "name", "createdAt", "updatedAt", "deletedAt" } ],
    "settings": { "unitSystem": "metric", "onboardingCompleted": true }
  },
  "manifest": {
    "counts": { "projects": N, "settings": 1 },
    "checksum": "<SHA-256 of the canonical JSON of `contents`>"
  }
}
```

Rules the implementation must enforce, each with a test:
- **`format` must equal `"mwp-backup"`** — a JSON file that is not ours is rejected.
- **`formatVersion` must be ≤ the version this build understands.** A backup from the
  future is rejected with a clear message, not partially read (architecture §5.6 says
  the importer refuses a file from the future; that is not negotiable).
- **`schemaVersion` must be ≤ the schema this build has.** A future schema is rejected.
- **Forward-only.** A backup from an *older* schema must be accepted and left for the
  normal migration to handle once restored — or, if the format changed incompatibly, be
  rejected with a message. **Decision needed:** does Batch 5 support only
  `schemaVersion == 2` (simplest, and honest — no backup of any other schema exists yet)
  or `≤ 2`? I recommend **exactly 2** for now, with the format field present so the
  future can widen it deliberately (**D1**).

### 6.3 Integrity verification

- **Checksum is verified before anything else.** The file is parsed, the `contents`
  block is re-serialised canonically, SHA-256 is computed, and compared to
  `manifest.checksum`. Mismatch → rejected, **before any write to the database.**
- **Canonical serialisation must be deterministic** (sorted keys, no whitespace
  variation) or the checksum is worthless. This is the single most common way a
  home-grown integrity check silently fails to detect tampering — so it gets its own
  test: serialise → checksum → mutate one byte → checksum differs.
- **Count verification:** the actual number of projects must equal
  `manifest.counts.projects`. A truncated file that still parses is rejected by its
  own manifest.
- **A checksum is integrity, not authentication.** Anyone who edits the file can
  recompute it. The UI must not call it "verified safe" or imply the file is trusted.
- **Decision needed: is SHA-256 available without adding a dependency?** `dart:convert`
  has no hashing; `crypto` is a small, first-party-adjacent package. This is a
  dependency decision (**D1a**). No alternative that is honest: a hand-written checksum
  is not one.

### 6.4 Corrupted or incompatible backup rejection

All of these must produce the V4 `Invalid backup` state — clear message, existing data
untouched, "Choose another file" and back — each with a test:
- not JSON / file empty / file huge (see §6.9 limits)
- JSON that is not a `mwp-backup`
- `formatVersion` from the future
- `schemaVersion` from the future
- checksum mismatch
- count mismatch
- a project row missing a required field, or with a wrong type
- an unknown `unitSystem` value
- `settings.id` not `'app'`

**Every rejection path must leave the database byte-identical to before.** This is
tested by snapshotting the database before and after.

### 6.5 Safe, transactional restoration

Restoration **must be a single SQLite transaction**:
1. Begin transaction.
2. Validate the parsed payload once more against the live schema constraints.
3. Delete or replace the affected rows **inside the transaction**.
4. Commit.
5. On any error: roll back, and report that **nothing was changed**.

SQLite's transaction is what makes "partial restore" impossible; a restore that deletes
the old projects, then fails to insert the new ones, must not be representable. The test
is adversarial: inject a failure after the delete and assert the original rows survive.

### 6.6 Explicit confirmation before replacing existing data — D4

The V4 package leaves the replace policy unapproved. Options:

- **A — Replace (proposed in the design package, needs your approval).** After preview
  and explicit confirmation, existing local records are replaced by the backup's
  contents. Simple, matches "restore", but destructive: data not in the backup is lost
  forever, and there is no recycle bin.
- **B — Merge.** Backup records are added, matching ids are skipped or updated, existing
  records untouched. Non-destructive but the rules are subtle (which side wins on a
  clash in the same id?) and the user can end up with duplicates.
- **C — Replace, but snapshot first.** Before replacing, write a local automatic
  snapshot of the current database to app-private storage, so a bad restore is
  recoverable. Safest; adds a recovery-management surface the design does not have.

**My recommendation: C.** It is the only option under which a wrong file choice is
recoverable, and the brief specifically asks about "recovery if restoration fails". It is
more work than A and needs a way to say where the snapshot is, but A is a one-way door
and the cost of that is a user's lost workshop records.

**The confirmation itself must be explicit and specific** — naming how many projects
will be replaced/deleted, not a generic "Continue?". And it must be a destructive-styled
dialog, matching Batch 3's project-delete pattern.

### 6.7 Protection against partial restoration and data loss

- Transaction, above.
- **Single write path:** the restore service is the only code that may `DELETE FROM
  projects`. Same discipline as `DriftSettingsRepository` being the only thing that
  touches `app_settings`.
- **The settings row is restored too** — including `onboarding_completed`. A restored
  backup must not re-trigger onboarding for a completed user, and must not skip it for a
  fresh one. Test both.
- **The gate is not bypassed by a restore** (ties to §1.1): if a restore changes
  `onboardingCompleted`, the gate can only act on a navigation; the app must not crash or
  flicker. Test.

### 6.8 Recovery if restoration fails

- Transaction rollback → the original data is untouched. Report failure plainly.
- With option C: the pre-restore snapshot can be restored. That path must itself be a
  transaction and tested.
- With A or B: no recovery — which is why I recommend C.

### 6.9 Offline operation and file selection on Android

- **No `INTERNET` permission stays.** A backup is written to and read from local
  storage only.
- **Android file access: the system picker, not a storage permission.** Android 10+ uses
  the Storage Access Framework — `ACTION_CREATE_DOCUMENT` to export, `ACTION_OPEN_DOCUMENT`
  to import — which needs **no permission declaration**. That is exactly consistent with
  the project's "no broad storage permissions" rule (architecture §9).
- **This requires a package.** Plain Flutter has no document-picker; the candidates are
  `file_picker` or a small platform channel via `share_plus`/`path_provider` (already
  present) for export. Sharing an exported file via the share sheet needs no permission; the *import* path needs the picker. **A dependency decision is unavoidable here — D6.**
- File access can be denied by the user, the activity can be killed mid-pick, and the
  returned URI can be unreadable. Each is an honest state (the V4 package includes a
  "Permission denied" review state for exactly this). Each gets a test.
- **Size limits** — a backup over a sane cap (say 50 MB) is rejected before parsing,
  so a wrongly-selected large file cannot OOM the app.

### 6.10 What a backup cannot contain yet

No attachments, no artefacts, no catalogue data, no calculations — none exist. The backup
must be **exactly** projects + settings, and the screen must say so, not list "technical
artifacts".

---

## 7. Settings integration

- The Data & Storage row subtitle changes from `Backups arrive in a later batch` to a
  truthful summary, ideally reflecting the last backup if one has been made — or a plain
  "Back up and restore your projects" until real backup state exists.
- The `settingsData` route becomes the real Data & Storage screen.
- `Export & Reports` and `About` remain honest placeholders. **Do not** turn Export &
  Reports into a backup entry — the V4 package separates "Export & Reports" (file
  preferences for future PDF/DXF) from "Data & storage" (backup) and they must stay
  separate.
- Units is untouched. The `Appearance` row stays absent (light-only).
- Settings' own persistence is already verified by 16 repository tests; Batch 5 must not
  disturb it.

---

## 8. Test obligations

Roughly in proportion, the new area needs — at minimum — tests for:

- **Backup creation:** produces a file whose JSON validates; counts match; checksum
  matches; round-trips through parse; includes soft-deleted projects; includes exactly
  one settings row.
- **Verification:** the checksum-mutation test; the count-mismatch test; every rejection
  in §6.4.
- **Restore:** the transaction-rollback test (inject failure after delete, original rows
  survive); replacement semantics; settings restored (both onboarding states); restore
  into an empty database; restore over existing different data; the snapshot path if C.
- **Search:** finds projects by name; is case-insensitive; no-results state; empty query;
  does not show invented parts; filters behave; Home pill and destination agree.
- **Library:** honest-empty; no fabricated entries.
- **Settings integration:** the four rows still present and ordered; Data & Storage
  subtitle truthful; no Appearance row.
- **State composition:** the search pill → destination path; backup/restore flow states.
- **Regression:** the 283 existing tests must all still pass, untouched.

---

## 9. Consolidated physical-device verification plan (all five batches)

One plan, for the final Phase 01 milestone. Runs on a physical Android device,
minSdk 24 target. **No part of this is an automated test — that is the point of it.**

**Setup:** clean install on a device with no previous app data; airplane mode on for
the whole run; a second device or a fresh install for the restore tests.

| # | Area | Check |
|---|---|---|
| 1 | Fresh install, offline | Launch in airplane mode. Onboarding Welcome appears — **not Home**. |
| 2 | Onboarding | Get started → Units. Back → Welcome, nothing stored. Skip → Home, online-offline unaffected. |
| 3 | Settings persistence | Set Imperial in Settings → Units. Force-stop, relaunch. Still Imperial; no onboarding. |
| 4 | Projects + migration | Create, rename, delete projects. Verify on a device carrying a pre-Batch-4 install that projects survive the v1 → v2 upgrade field-for-field. |
| 5 | Navigation | All four tabs; every Settings destination; six Tools modules; system back gesture; cold-start deep link respects onboarding. |
| 6 | Backup creation | Export a backup to device storage via the system picker. Confirm the file exists and is the expected file. |
| 7 | Backup verification | Re-import the just-made backup. It verifies. Corrupt one byte externally → import rejected, existing data unchanged. |
| 8 | Safe restore | Restore over existing data: confirmation names the affected count; after restore, records match the backup. |
| 9 | Restore failure | Interrupt the restore (kill the app mid-operation). On relaunch, the pre-restore data is intact — no partial state. |
| 10 | Recovery | With the recommended policy, restore from the pre-restore snapshot and recover. |
| 11 | Accessibility | TalkBack through onboarding, Settings, search, backup flow; 48dp targets; 200% text on every screen at 320dp. |
| 12 | Offline reliability | Every action above with airplane mode on; no network activity possible — the `INTERNET` permission is absent, confirm the manifest and that nothing regressed it. |
| 13 | Storage permissions | Confirm the app declares **no** storage permission and that picker-based file access works without one. |
| 14 | Preserved designs | Home and Tools visual compositions match the approved physical screenshots; spot-compare against the V4 `Home_APK_top`/`Home_APK_scrolled` references. |

Per your instruction, `core/units` conversion remains a **mandatory prerequisite** before
any dimensional engineering — recorded in TD-007 and not started here.

---

## 10. What Batch 5 must not do

- No invented search results, catalogue entries, material grades or specifications.
- No destructive restoration without explicit confirmation, and none that is not
  transactional.
- No automatic data replacement, no background/scheduled backup, no cloud, no sync.
- No new database schema migration without approval. (The single-row CHECK in §1.2 was
  not a migration; any further schema change here *would* be.)
- No dependency upgrade beyond what the audit explicitly puts to you (D1a, D6).
- No independent redesign. Reuse the V4 layouts; where a design is missing (§5.2), ask
  before drawing.
- No change to approved Home or Tools.
- No weakening of the 283 tests.

---

## 11. Decisions required before Batch 5 implementation

| # | Decision | Recommended |
|---|---|---|
| **D1** | Backup format: the §6.2 JSON shape with `format`/`formatVersion`/`schemaVersion`/checksum; accept only `schemaVersion == 2` for now. | Approve as proposed. |
| **D1a** | Add a SHA-256 dependency (`crypto`, already in the lockfile transitively via drift — it would become direct) for checksums, or no checksum? | Add `crypto`; a hand-rolled checksum is not honest. |
| **D2** | Search `Parts` segment with no catalogue: omit it, or keep it as an honest empty state? | Keep it as honest-empty (preserves layout). |
| **D3** | Library foundation: honest-empty destination now, or defer to Phase 02? | Honest-empty now. |
| **D4** | Restore policy: replace (A), merge (B), or replace-with-snapshot (C)? | **C.** |
| **D5** | Backup verification: a state within the restore flow, not a new screen. | Approve. |
| **D6** | Android file picker: which package (or platform channel) for SAF document pick/export? | Needs your call; any choice is a new dependency. |
| **D7** | Settings `Data & Storage` subtitle until backup state exists. | "Back up and restore your projects." |

---

## 12. What happens next

1. You resolve D1–D7 and approve the scope in §4.
2. Only then does Batch 5 implementation begin, within that scope.
3. It is verified by GitHub Actions — codegen, zero analyzer issues, all tests — and
   reported with the same evidence standard as Batch 4.
4. The consolidated §9 device plan runs once, at the final Phase 01 milestone.

**No Batch 5 implementation has been written.**
