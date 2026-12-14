# Projects — Phase 01 Batch 3 design presentation

**Status:** design presentation for owner approval. **No production code has been written.**
Batch 3 implementation remains gated on (a) owner re-verification of Batch 2 at `89d1b7e`,
and (b) approval of this presentation.

Open `projects-design.html`.

---

## What this covers

Eight screens against the schema we already have — `id`, `name`, `createdAt`, `updatedAt`,
`deletedAt`. No migration, no new column, no new dependency.

| # | Screen | States shown |
|---|---|---|
| 1 | Projects dashboard | populated, timestamp chips, segmented filter |
| 2 | Project details | facts, honest unavailability note, rename/delete |
| 3 | Create project | valid, focused, counter |
| 4 | Edit / rename project | invalid state with inline error |
| 5 | Project actions (⋮) | sheet with three real actions |
| 6 | Delete confirmation | dialog, scrim, safe default |
| 7 | Empty · Loading · Error | three separate screens |
| 8 | Search results · No results | live count, clear |

---

## Design authority used

Nothing here was invented. Every value traces to an approved source:

- `references/09-projects.webp` — the approved Projects dashboard
- `references/06-project-detail.webp` — the approved Project details screen
- `docs/final-design/Design_System.md` — palette, typography ramp, layout, accessibility
- `docs/design/component_specifications.md` — C007 Segmented, C008 StatusChip,
  C011 ProjectCard, C012 ArtefactRow, C020 EmptyState, C021 LoadingSkeleton, C022 SheetScaffold
- `docs/final-design/Master_Visual_Design.html` — `.chip`, `.seg`, `.vrow`, `.danger` treatments
- The existing Flutter token file `app/lib/core/theme/` — reused, extended only by addition

**Artwork is existing, not generated.** The per-machine thumbnails come from
`docs/final-design/asset-completion/native-crops/` — ten photographic renders already in the
repository that no screen currently uses. Nothing was drawn, generated or replaced.

---

## The one conflict, and how it is resolved

The approved references show **status chips** (In Progress / Completed / Draft), a
**status segmented filter** (All / Active / Draft / Completed), **artefact rows** (Parts 2,
Designs 1, Cut Plan Ready, Quote) and a **material estimate** (18.4 kg / 4.6 m²).

None of those can be built from `id, name, createdAt, updatedAt, deletedAt`. Status,
customer and job number are Phase 06 fields by the owner's own instruction, and the artefact
rows and material estimate belong to engines that do not exist yet.

The presentation neither drops them silently nor fakes them:

| Reference element | Resolution |
|---|---|
| Status chip | **Kept the exact C008 geometry**, filled from real timestamp arithmetic — "Edited today" / "Created 2 days ago" / "Edited 4 days ago". Nothing stored. |
| Status filter | **Kept the exact C007 geometry**, segments become a real time filter — All / Today / 7 days / Older. All four return real result sets. |
| Artefact rows | **Not rendered.** Replaced by one honest "not available yet" statement in the app's own voice. |
| Material estimate | **Not rendered at all.** No em dash pretending to be a value. |
| Per-machine thumbnails | **Real artwork we own**, selected by project-name keyword; folder glyph otherwise. Never a random machine. |

---

## Decisions requested

See §13 of the presentation. Five items, each with options:

1. Status chips — keep timestamp-derived, no chip, or date only
2. Segmented filter — time-based, sort-only, or none
3. Per-machine artwork — keyword match, or folder glyph everywhere
4. Create entry point — full screen, existing dialog, or both
5. Recent Projects limit on Home — keep 5, raise, or show 3 with "View all"

---

## Deliberately absent

No project status · no customer, job number, due date or notes · no parts, designs, cut plans
or quotes as live rows · no material estimate, BOM, cost or diagnostic data · no archive,
duplicate or share · no hard delete and no undo restore · no pre-filled example project.

There is no fourth "demo" state anywhere: mock projects appear in this document only and are
never compiled into the app.

---

## If approved, the implementation will

Create, read, rename and soft-delete projects with Drift persistence that survives restart;
search by name; filter by time segment; sort by edited / created / name; validate with inline
errors; confirm before deleting; keep `createdAt` and `updatedAt` accurate; stay in sync with
Home's Recent Projects through the same stream; handle empty, loading, error and no-results
states; and hold 320–412dp at 100–200% text.

Home and Tools will not be modified.
