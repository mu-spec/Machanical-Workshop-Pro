# Technical Architecture — Mechanical Workshop Pro

**Phase:** 00 finalisation · approved in principle · nothing implemented
**Scope:** Flutter + Dart, Android, offline-first, minSdk 24, arm64-v8a only.

> **Amendment 2026-12-12 (visual direction changed, architecture unchanged):** the architecture
> below was approved in principle and stands. The only additions are the presentation-layer
> requirements needed to deliver the approved white-and-blue visual system — see §13.

> Nothing in this document has been compiled, analysed or executed. It is a design
> contract for Phase 01 onward.

---

## 1. Architectural rule set

Five rules that decide where code lives. Everything else follows from them.

1. **Numerical truth is Flutter-free.** Every formula, geometry development, optimiser and
   cost calculation lives in a pure Dart package with no `flutter` import. If it cannot be
   tested with `dart test` alone, it is in the wrong layer.
2. **The local database is the source of truth.** UI reads from Drift streams. There is no
   network in the core. A screen never holds authoritative state that is not persisted.
3. **Rendering never calculates.** A `CustomPainter` receives finished geometry as immutable
   DTOs. It draws; it does not derive. This is what stops a pretty preview from disagreeing
   with the verified number.
4. **Every artefact references its parent by ID.** No copying of dimensions between stages.
   This is the mechanism behind "no re-entry" and behind immutable issued quotes.
5. **Unverified capability is absent, not disclaimed.** A feature without a licensed
   data source or a signed technical review is not registered in the router at all.

---

## 2. Layers

```
┌──────────────────────────────────────────────────────────┐
│ PRESENTATION   Flutter widgets · go_router · Riverpod    │
│                custom ThemeData · shared components      │
├──────────────────────────────────────────────────────────┤
│ APPLICATION    use-cases / controllers / view-models     │
│                orchestration only, no formulas           │
├──────────────────────────────────────────────────────────┤
│ DOMAIN         pure Dart · units · catalog · geometry ·   │
│                optimize · costing · mechanisms            │
│                typed Result<T, EngineError>              │
├──────────────────────────────────────────────────────────┤
│ DATA           Drift/SQLite · repositories (impl) ·       │
│                migrations · importers · file store       │
├──────────────────────────────────────────────────────────┤
│ PLATFORM       notifications · share/export · camera OCR  │
│                billing · filesystem — all behind ports    │
└──────────────────────────────────────────────────────────┘
```

Dependency direction is strictly downward. Domain never imports data or presentation.
Presentation never imports `drift` directly — only repository interfaces.

---

## 3. Package / folder structure

```
lib/
├── main.dart
├── app/
│   ├── app.dart                 MaterialApp.router, theme injection
│   ├── router.dart              go_router config, feature registration gates
│   ├── theme/
│   │   ├── tokens.dart          generated from design tokens
│   │   ├── theme.dart           ThemeData assembly
│   │   └── typography.dart
│   └── l10n/                    .arb keys, English only at launch
├── core/
│   ├── units/                   Quantity, UnitSystem, conversion, formatting
│   ├── result/                  Result<T>, EngineError, ValidationIssue
│   ├── money/                   Money(minorUnits, currency), no doubles
│   ├── ids/                     UUIDv7 generation, stable ID helpers
│   └── formatting/              locale-aware number/decimal/date
├── domain/                      ── NO FLUTTER IMPORTS ──
│   ├── catalog/                 PartSpec, matching, tolerance ranking
│   ├── geometry/                pattern development, closure validation
│   ├── optimize/                1D cutting, 2D guillotine, feasibility
│   ├── costing/                 BOM, quote arithmetic, markup vs margin
│   └── mechanisms/              kinematics: gears, pulleys, four-bar
├── data/
│   ├── db/                      drift database, tables, DAOs, migrations
│   ├── repositories/            implementations of domain interfaces
│   ├── importers/               catalog import pipeline, backup/restore
│   └── files/                   attachment store, export staging
├── platform/                    ports + adapters (notification, share, ocr, billing)
├── features/
│   ├── home/  tools/  projects/  library/  settings/
│   ├── identify/       Phases 02
│   ├── calculate/      Phase 03
│   ├── fabricate/      Phase 04
│   ├── cutplan/        Phase 05
│   ├── quote/          Phase 06
│   ├── doctor/         Phase 07
│   ├── viewer3d/       Phase 08
│   └── studio/         Phase 09
└── ui/
    ├── components/              MwpCard, MwpField, PrimaryButton, ResultValue…
    ├── painters/                CustomPainters over geometry DTOs
    └── icons/                   AppIcons (Phosphor + pictograms)

test/
├── fixtures/                    engineering reference examples (versioned)
├── domain/                      pure engine tests
└── data/                        repository + migration tests
```

**Feature gate.** `router.dart` holds one boolean per feature, driven by build-time config
and a runtime capability registry. A phase that has not passed its gate contributes no routes,
no Tools entries and no Home card. Dead buttons cannot exist because unbuilt routes do not.

---

## 4. State management

**Riverpod 3.x**, feature-scoped providers.

| Concern | Pattern |
|---|---|
| DB streams | `StreamProvider` over a Drift `watch()` query |
| Derived UI state | `Provider` / `NotifierProvider`, no side effects |
| Form state | `AutoDisposeNotifier` per editor, autosave on debounce |
| Long jobs (optimiser, import) | `AsyncNotifier` + isolate via `compute`, cancellable |
| Settings | `NotifierProvider` backed by a single row in `app_settings` |

Rules: no global mutable singletons; no `BuildContext` inside a notifier; no business logic
in a widget's `build`. Providers are never the source of truth — the database is.

---

## 5. Data model

### 5.1 Entities (all 25 carried from the PRD)

```
Project, Customer, PartSpec, PartMatch, CatalogSource, MaterialGrade,
CalculationRun, FabricationDesign, Pattern, StockItem, CutPlan, Offcut,
Quote, QuoteLine, Machine, Inspection, ServiceRecord, FaultCase,
InventoryItem, StockTransaction, Attachment, ModelAsset, MechanismDesign,
AppSettings  (+ sync-less local audit tables: stock movement, import log)
```

### 5.2 Cross-cutting column contract

Every business table carries:

| Column | Type | Purpose |
|---|---|---|
| `id` | TEXT (UUIDv7) | Time-ordered, index-friendly, no server needed |
| `created_at`, `updated_at` | INTEGER (epoch ms) | ordering, backup diffing |
| `version` | INTEGER | optimistic concurrency, quote immutability |
| `deleted_at` | INTEGER NULL | soft delete → honest restore/audit |
| `project_id` | TEXT NULL | links artefacts to a job |
| `unit_system` | TEXT | `metric` / `imperial` as entered |
| `source_revision` | TEXT NULL | catalog/formula version used |

### 5.3 Measurement storage

Measurements are **never** stored as bare doubles in the entered unit.

```dart
// stored columns
value_si        REAL      // canonical SI (metres, kilograms, seconds, kelvin…)
value_entered   REAL      // exactly what the user typed
unit_entered    TEXT      // 'mm', 'in', 'rpm', 'Nm' …
```

Display rounds; storage does not. Rounding is applied at the formatting boundary only, with
explicit half-up rules and a configurable decimal count per quantity type. `1 in = 25.4 mm`
exactly, defined once in `core/units`.

### 5.4 Money

`Money { int minorUnits; String currency; }` + decimal arithmetic helpers. No `double` in any
costing path. Markup and margin are distinct operations with distinct functions.

### 5.5 Stock integrity

`InventoryItem` holds no mutable balance. Balance is derived from an append-only
`StockTransaction` ledger (receipt, reserve, consume, adjust, return, reverse). This is what
makes "no duplicate deduction on retry" checkable rather than hopeful.

### 5.6 Migrations

Drift `schemaVersion` bump per phase, step-by-step `onUpgrade`, exported schema fixtures,
and a migration test per step. Backup files carry their schema version and the importer
refuses a file from the future.

---

## 6. Domain engines (interfaces only in Phase 00)

```dart
abstract interface class BearingMatcher {
  Result<List<PartMatch>> match(BearingQuery q);
}

abstract interface class PatternEngine {
  /// Returns null-safe geometry or a typed error for non-developable input.
  Result<FlatPattern> develop(PatternRequest request);
}

abstract interface class CutOptimizer {
  Stream<OptimizerProgress> solve(CutJob job, {CancelToken? cancel});
}

abstract interface class QuoteCalculator {
  Result<QuoteTotals> totals(Quote quote, CostContext ctx);
}

abstract interface class KinematicSolver {
  Result<MotionState> advance(MechanismDesign design, double dt);
}
```

Every result type is a `Result` — never an exception crossing a layer boundary, never a null
where a computed value was expected. `EngineError` carries a code, a human message and the
offending field so the UI can place the error next to the input.

---

## 7. Rendering

- **2D:** `CustomPainter` over immutable DTOs (`FlatPattern`, `CutLayout`). Painter is pure
  drawing — same DTO in, same pixels out. Exports render the *same* DTO through a PDF canvas,
  so screen and DXF/PDF cannot disagree.
- **Scale truth:** a single `ScaleTransform` owns the mm→px mapping. Any zoom/pan is applied
  to that transform, never to geometry.
- **3D (Phase 08):** offline glTF surface, orbit/pan/zoom, explicit reset. Renders real
  geometry only; section views derive from mesh, never from a shader trick.
- **Fallback:** if GPU/decoder unavailable, show a static 2D projection + a clear notice.
  Never a blank canvas.

---

## 8. Platform ports

| Port | Phase | Notes |
|---|---|---|
| `Exporter` (PDF/DXF/CSV) | 04 | Share sheet via `share_plus`; no storage permission |
| `Notifier` | 07 | Local notifications only; reschedule on boot/TZ change |
| `OcrReader` | 02, 07 | Permission-gated, on-device, manual confirmation required |
| `BillingAdapter` | 10 | Entitlement cached locally; core tools never gated |
| `CrashReporter` | 10 | Opt-in; never collects job contents |

Each port has a no-op adapter so Phases 01–07 build and run with zero network permission.

---

## 9. Android configuration

```kotlin
android {
    compileSdk = 36
    ndkVersion = flutter.ndkVersion      // must resolve to r28+ for 16 KB alignment
    defaultConfig {
        applicationId = "com.mwp.workshop"   // OWNER CONFIRMATION REQUIRED
        minSdk = 24
        targetSdk = 36
        ndk { abiFilters += listOf("arm64-v8a") }
    }
    packaging {
        // ensure native libs stay 16 KB zip-aligned
    }
}
```

- `arm64-v8a` only — no `armeabi-v7a`, no `x86` splits.
- No `INTERNET` permission for Phases 01–07. This is a deliberate, publishable claim.
- No storage permissions; app-private directories + share sheet only.
- Edge-to-edge mandatory; `SafeArea` per screen.
- 16 KB page-size audit: run `zipalign -c -P 16 -v 4` on the release AAB's natives before
  Play submission. Deadline 1 Feb 2027.

---

## 10. Dependencies (proposed, pin in Phase 01)

| Purpose | Package | Note |
|---|---|---|
| State | `flutter_riverpod` | compile-safe, testable |
| Routing | `go_router` | declarative, back-stack control |
| Database | `drift`, `drift_dev` | typed SQL, migrations, FTS5 |
| Immutable models | `freezed`, `json_serializable` | DTOs, backup format |
| Files | `path_provider`, `share_plus` | no broad storage perms |
| PDF | `pdf` | vector, true-scale |
| CSV | `csv` | cut plans, exports |
| Icons | vendored Phosphor TTF | **not** `phosphor_flutter` (IconData is final) |
| Fonts | vendored IBM Plex | OFL, subset |

Every native dependency must be re-checked for 16 KB ELF alignment at Phase 01.

---

## 11. Testing strategy (written in later phases, never run in the Arena workspace)

| Level | Scope | Runs on |
|---|---|---|
| Unit (pure Dart) | units, geometry, optimiser, costing, kinematics | owner's machine |
| Fixture | ~200 hand-computed reference examples | owner's machine |
| DB/migration | create-upgrade-reopen, backup/restore checksums | owner's machine |
| Widget | 320dp, 200% text, error states | owner's machine |
| Golden | six approved screens per phase | owner's machine |
| Integration | project → design → cut → quote flow | owner's machine |

Per the owner's standing instructions, this environment builds, analyses, tests and runs
nothing. Test files will be authored; execution belongs to the owner's local Windows PC.

---

## 12. Known risks

| Risk | Impact | Mitigation |
|---|---|---|
| Catalog licensing unresolved | Phase 02 cannot ship | Keep families hidden; blocker B1 |
| No named technical reviewer | No module can be signed off | Blocker B2 — needs a person |
| ARM64-only + API 24 narrows reach | Fewer installable devices | Recorded as accepted owner decision |
| 16 KB page alignment | Play block from Feb 2027 | Audit at Phase 01, re-audit before release |
| Optimiser quality expectations | "Why is this not optimal?" | Never claim optimality; show feasibility and waste honestly |
| `phosphor_flutter` breakage | Build failure on current Flutter | Vendored fonts + own `AppIcons` |


---

## 13. Presentation-layer additions for the approved visual system

The architecture does not change. These are the concrete additions inside the existing
**Presentation** layer required to implement the owner-approved reference faithfully.

### 13.1 Theme as a single source

```dart
// lib/app/theme/
tokens.dart      // generated constants from docs/design/tokens.md
mwp_theme.dart   // ThemeData + ThemeExtension<MwpTokens>
```
No widget may contain a `Color(0x…)` or raw `EdgeInsets` value. Values come from
`Theme.of(context).extension<MwpTokens>()!`. This is enforced by a lint rule plus review.

### 13.2 Image pipeline

Hero renders are the most demanding asset class in the app (transparent WebP, large, many).
The package split:

| Package | Purpose | Notes |
|---|---|---|
| `flutter_svg` | UI pictograms (P-01…P-20) | Vector, crisp at all densities |
| `cached_network_image` | **Not used** | No network in core |
| `flutter_cache_manager` | **Not used** | Local-only assets |
| native `Image.asset` | WebP heroes | With `cacheWidth` always set |

Rules:
- Every `Image.asset` sets `cacheWidth` from layout width × `devicePixelRatio`, so a 600px asset
  in a 112dp slot is never decoded at full size.
- Hero images use `precacheImage` on the dashboard's first frame.
- No asset above 200 KB is loaded outside a `RepaintBoundary`.

### 13.3 Custom painting boundary

`CutLayoutPainter`, `PatternPainter` and `DimensionOverlay` live in `lib/ui/painters/` and accept
**immutable DTOs from the domain layer only**. They import no repository, no provider and no
`BuildContext` beyond `Canvas`/`Size`. This preserves the architectural rule that rendering never
calculates.

### 13.4 3D surface

Phase 08 only. Options remain open (`flutter_gl`, `model_viewer_plus` avoided because it fetches
Google's model-viewer JS; prefer a local, offline-capable renderer). Decision deferred with a
written comparison to be produced in Phase 08, not now.

### 13.5 Dependency additions vs. the approved list

| Purpose | Package | Verdict |
|---|---|---|
| System icons | `material_symbols_icons` | **Add** — Apache 2.0, maintained, replaces the Phosphor plan |
| Vector pictograms | `flutter_svg` | **Add** — required for P-01…P-20 |
| Fonts | Manrope TTFs bundled | **Add** — no package; `google_fonts` explicitly rejected (HTTP fetch breaks offline-first) |
| Everything else | unchanged | — |

All three additions are API 24 compatible and have no native code, so the 16 KB page-size
question is unaffected.

### 13.6 What did **not** change

Riverpod · go_router · Drift/SQLite · pure-Dart engines · repository boundaries · append-only
stock ledger · no INTERNET permission for Phases 01–07 · arm64-only · minSdk 24 · targetSdk 36.
