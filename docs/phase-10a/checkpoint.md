# Phase 10A — partial source-repair checkpoint

Status: **incomplete; not a compilation or release sign-off**. No analyzer, tests, builds, SDK installation or code generation were run for this checkpoint. Owner-side regeneration and verification are required after the remaining repairs. Do not start Phase 10B on the strength of this checkpoint.

## Source changes in this checkpoint

- Align the declared share_plus and timezone constraints with the owner-supplied resolved versions; file_picker and Android settings are unchanged. The tracked lockfile has not been replaced with the owner-supplied lockfile.
- Correct several Drift table annotations and column builders, migration statement receivers, simple-select ordering signatures, and repository references. Preserve table names and the existing migration paths; no database reset or generated Drift code is included.
- Repair portions of settings and project insertion, catalogue result handling, a backup nullable field, and several UI, Riverpod, Studio and share API call sites. These are source-level edits only, not proof of runtime behavior or data compatibility.

## Remaining work, in priority order

1. **Database, migrations and backup:** complete the analyzer-report-driven review of all generated row/companion contracts, queries and repositories. Verify every schema 1–10 upgrade and backup 1–9 import/export, including attachment recreation, indexes, nullability and constraints. Check the new insert and nullable backup changes against generated types and fixtures. No migration or backup compatibility has been verified.
2. **Shared interfaces and dependencies:** reconcile the tracked lockfile with the full owner-supplied resolution without inventing transitive entries. Repair remaining Riverpod, navigation, design-token and package API diagnostics, including file_picker 13.6.3 URI behavior, share_plus and notifications. Review all imports and call sites.
3. **Calculators, fabrication, cutting and workshop:** resolve the remaining report locations, including geometry/stock typing and syntax, and review units, validation, constraints and safety gates against existing independent expectations. The partial cutting/repository and painter edits here do not complete this batch.
4. **Machine Doctor, 3D, annotation and Studio:** finish report locations for repository and list/set contracts, notification APIs, GLB loader/scene integration and annotations; finish Studio interfaces and verify its existing design and solver behavior. The few corrections here are only a start.
5. **Tests and preview:** update every reported fixture, fake and preview interface to match the actual production contracts, retaining independent expectations and without skipping or weakening tests. None of this batch has been verified.
6. After all source repairs, the owner must regenerate Drift and run their full analysis, migrations/backups, tests and builds. Address newly exposed diagnostics before any completion claim. Prior Phase 02–09 disclosures and Phase 09 deferred regression/accessibility/integration work remain in force.

The full pasted analyzer report and resolved lockfile are the authoritative input, but are not checked into this repository. If they are unavailable in a later session, request them again rather than treating this ledger as an exhaustive list of the 1,012 reported errors. Pure style lint cleanup is deferred.
