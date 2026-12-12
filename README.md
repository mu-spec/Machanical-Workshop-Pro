# Mechanical Workshop Pro

An offline-first engineering workshop companion for finding parts, fabricating
from sheet metal, and diagnosing machines. Android-first, Flutter.

**Status: Phase 00 closed, Phase 01 Batch 1 implemented — not yet built or run.**
Nothing in this repository has been compiled, analysed or tested by the author;
see `docs/phase-01/batch-1-report.md`, which states exactly what was and was not
verified.

---

## What exists today

| Area | State |
|---|---|
| Design baseline (Phase 00) | Complete and approved — full record in `docs/design/` |
| Home screen + app foundation (Batch 1) | Implemented in `app/`, awaiting local build and device verification |
| Tools, Projects, Library, Settings | Not implemented. Placeholders state what is missing rather than faking it |

## Repository layout

```
app/                  Flutter application (the deliverable)
  lib/                source — see below
  test/               tests, written but never executed
  android/            package config, 16 KB page-size prep
  assets/             supplied imagery, Manrope TTFs, icon licence
docs/                 the engineering and design record
  design/             tokens, component specs, references, approved previews
  planning/           phase plans, incl. Batch 1 acceptance criteria
  architecture/       architecture decisions
  product/            PRD and operating rules
  qa/                 QA checklists
  phase-01/           Batch 1 report, artwork geometry proof, token harness
assets/img/           staged source imagery
uploads/              original owner-supplied files, untouched
```

### Application source

```
lib/
  core/      theme (colours, spacing, typography, motion), router, providers, utils
  data/      Drift schema, queries, repositories
  features/  home, shell (bottom nav), placeholder
```

Feature-boundary architecture: a feature never imports another feature's
presentation layer, and nothing outside `data/repositories/` touches the
database.

## Getting it running

Requires Flutter ≥ 3.27 / Dart ≥ 3.6.

```bash
cd app
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # REQUIRED: generates Drift code
flutter analyze
flutter test
flutter run -d <device>
```

`dart run build_runner build` is not optional. `lib/data/database/app_database.dart`
declares `part 'app_database.g.dart'` and that file does not exist until the
generator runs.

## Principles this codebase holds to

- **Offline-first.** No `INTERNET` permission in the manifest, so the app cannot
  make a network call even by accident.
- **No fabricated content.** No seed projects, no fake notification counts, no
  invented part numbers, no placeholder calculations presented as real. Every
  unimplemented destination says so plainly.
- **Design tokens, not magic numbers.** Colour, spacing, type and motion live in
  `lib/core/theme/`; widgets do not hard-code them.
- **Accessibility is a requirement, not a polish pass.** 48dp targets, a 12.5px
  body floor, reduced-motion support, and layouts that grow at 200% text scale
  instead of clipping.

## Design record

The visual direction was locked in Phase 00 against a supplied reference. The
approved Home composition, the refined variants and the measurement tables behind
every number are in `docs/design/previews/home-screen-preview.html` — a
self-contained file, openable offline in any browser.

## Licensing and rights

**The four photographic/mechanical assets and the logo mark are supplied by the
project owner. Their provenance and usage rights are NOT yet cleared for
commercial release** — recorded as blocker B8 in the design documentation and
mandatory to resolve before any public distribution.

Application source is private/unpublished (`publish_to: none`). Navigation icons
are from [Lucide](https://lucide.dev) under ISC — see `app/assets/icons/LICENSE-lucide.txt`.
