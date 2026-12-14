# Technical Debt Register

Deferred items that are known, deliberate and owned. Each entry states what was
deferred, why, what it costs, and what unblocks it.

---

## TD-001 — Flutter 3.50 Material library migration

**Status:** Deferred by owner authorisation, 2026-12-12.
**Severity:** Low now, rises over time.
**Location:** 22 files importing `package:flutter/material.dart`.

### What is deferred

Flutter 3.50 (stable 11 Nov 2026, Dart 3.14) formally deprecated
`package:flutter/material.dart` and `package:flutter/cupertino.dart`. The Material
and Cupertino widgets moved to standalone pub.dev packages, `material_ui` and
`cupertino_ui`. The in-SDK libraries are deprecated but **not removed**, and no
removal date has been announced.

The app still imports the SDK library. In each of the 22 affected files the
import carries one narrowly scoped suppression:

```dart
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
```

### Why not migrated yet

1. **New dependencies.** `material_ui` (and `cupertino_ui` transitively) would
   become direct pub dependencies, versioned independently of the SDK. That is a
   decision about the dependency surface, not a mechanical edit.
2. **Two type systems.** `material_ui` defines its own `ThemeData`,
   `ColorScheme`, `TextTheme`, `AppBarTheme` and `MaterialLocalizations`. It does
   not re-export the SDK types. Values from one cannot be passed to an API typed
   against the other.
3. **Dependency coupling.** `go_router` builds its pages from
   `package:flutter/material.dart`, and `flutter_svg` takes Material types in its
   API. `MaterialUiCompatibilityBridge` only bridges theme and localisation
   reads from `context` — it explicitly cannot reconcile types in public API
   signatures. These two packages therefore decide whether a migration is a
   clean swap or a blocked wait.
4. **Visual risk.** `AppTheme.light()` builds a `ThemeData` from `ColorScheme`,
   `TextTheme`, `AppBarTheme`, `DividerThemeData`, `AppBarTheme` and
   `InkSparkle`/`InkRipple`. Re-verifying all of that against a second type system
   is precisely the kind of change that can disturb the approved Home screen
   visuals.

### Cost while deferred

- 22 suppression comments in source. Each is visible, commented and scoped to a
  single import — not a project-wide rule change.
- Every *other* deprecation in those files is still reported. Only this one lint
  is silenced.
- If a future Flutter release removes the in-SDK libraries, this becomes a hard
  block. No such release is scheduled.

### What unblocks it

Owner approval, then on a branch:

```bash
flutter pub add material_ui
dart fix --apply --code=migrate_design_widgets
dart fix --apply
flutter analyze
flutter test
flutter pub outdated     # check whether go_router / flutter_svg have migrated
```

Then visually verify the Home screen against
`docs/design/previews/exports/v2-home-390-production@3x.png`.

**Explicit instruction on record:** do not migrate, and do not add further
diagnostic suppressions, without separate authorisation.

---

## TD-002 — Text scale clamped at 2.0

**Status:** Open, deliberate.
**Location:** `lib/app.dart`.

`MediaQuery.textScaler` is clamped to a maximum of 2.0 because the owner's
requirement is 200% text scale. Some Android devices allow up to 3.2×. Above 2.0
a fixed card composition cannot keep both legibility and layout integrity, so the
clamp is a declared limit rather than an oversight.

**Cost:** on a device set above 200%, the app renders at 200%.
**Unblocks when:** the owner decides whether to honour >200% by switching the
card to a stacked (text-above-artwork) layout at extreme scales.

---

## TD-003 — Release signing

**Status:** Open, blocking for release only.
**Location:** `android/app/build.gradle.kts`.

The release build type is signed with the debug keystore. Must be replaced with a
real keystore before any distribution. Keystores and `key.properties` are
gitignored.

---

## TD-004 — Artwork usage rights

**Status:** Open, blocking for release only (tracked as B8 in the design record).
**Location:** `app/assets/images/`.

The four supplied mechanical assets and the logo mark are owner-supplied.
Provenance and licence have not been cleared for commercial release. This does
not block development or internal builds.

---

## TD-005 — 16 KB page-size alignment

**Status:** Prepared, unverified.
**Location:** `android/app/build.gradle.kts`.

`extractNativeLibs="false"` and `useLegacyPackaging = false` on AGP 8.7.3. Not
verified by a build or on a 16 KB-page device. `sqlite3_flutter_libs` ships
prebuilt `.so` files; those are the most likely failure point.

---

## TD-006 — Unlocated analyzer diagnostics

**Status:** Open, informational only.
**Location:** reported against `lib/` and `test/`.

A round of `flutter analyze` reported 18 `require_trailing_commas` and 1
`prefer_collection_literals`. Static scanning located and fixed 7 trailing-comma
sites and 1 collection literal. The remainder could not be located without the
raw analyzer output.

**Mitigation:** run `dart format lib test` locally. That lint is essentially
requesting the formatter's own output, so formatting should clear any that remain
without changing behaviour.

**Unblocks when:** the raw `flutter analyze` output is supplied.

---

## TD-007 — Unit conversion and canonical quantities

**Status:** Open, mandatory prerequisite for the first engineering measurement.
**Raised:** Batch 4, under decision D4.

Batch 4 implements a **persistent unit-system preference** only. `UnitSystem`
records metric or imperial; nothing consumes it dimensionally, because nothing
dimensional exists — a project in this phase has a name and two timestamps.

`architecture.md` §5.3 requires that measurements are never stored as bare doubles
in the entered unit, that canonical SI values are preserved alongside the entered
value and its unit, and that `1 in = 25.4 mm` exactly is defined once in
`core/units`. **None of that is built.** It was deliberately deferred rather than
built empty: a conversion layer with no caller is unexercised code, and unexercised
code is what produced the three defects Batch 3's first real compile caught.

The preference is honest about its own limits: it does not claim to convert
anything. The batch report and the Units screen's own copy state this.

**Before any engineering module stores or displays a measurement, it must deliver:**
distinct quantity types for length, mass, force, pressure, torque and temperature;
canonical storage in SI; the entered value and unit retained separately; display
rounding separate from storage, with explicit half-up rules and a configurable
decimal count; and round-trip tests that a stored value survives metric/imperial
display changes without drift.

---

## TD-008 — Onboarding artwork is composed, not supplied

**Status:** Open, visual approval pending.
**Raised:** Batch 4, under decision D2.

The approved welcome reference shows one photographic plate: a bearing, a conical
reducer and a blue motor composited on a blueprint gradient. No such asset exists in
any manifest. Batch 4 composes the three existing approved renders over the approved
gradient and grid, fitting each by its measured alpha bounds so their subjects stay
proportionate.

This is an authorised composition of existing artwork. It is **not** the reference's
composite plate, and it is reported as an adaptation. Two related gaps are also
painted rather than supplied, under D3: the Units ruler illustration and the Settings
ghosted gear. Both are schematic painters in the app's token language.

Final visual approval of all three remains the owner's, on a device.

---

## TD-009 — Batch 4 defects found only when the tests first executed

**Status:** Resolved in Batch 4 (`d32c35f`). Recorded because the pattern matters.
**Raised:** Batch 4, first real test run after CI went analyzer-clean.

Five defects were committed to `main` in `5ac3587` and passed `flutter analyze` with
zero issues. They were found the moment the new tests actually ran, and none of them
could have been found any other way:

1. **Every settings write threw at runtime.** `customStatement` passes arguments
   straight to `sqlite3`, which rejects `DateTime`; drift only maps values inside the
   typed query builder. Compiles cleanly, fails on first use. Now uses
   `into(appSettings).insert` with a `DoUpdate` clause.
2. **The `unit_system` constraint did not exist in the database.** `withLength(min:,
   max:)` validates inside drift's query builder only; the emitted DDL was plain
   `TEXT NOT NULL`. A raw statement could write any string. Now an explicit SQL
   `CHECK (unit_system IN ('metric', 'imperial'))`.
3. **Settings → Units showed the wrong stored value.** The first read happened before
   the database stream emitted and `??=` then locked the wrong answer in. Now derived
   per build with `ref.watch`.
4. **A failed save could be swallowed.** `await widget.onContinue?.call(...)`
   short-circuits past the await when the callback is null, so the failure path never
   ran. Now a missing callback is a `StateError`.
5. **Two 200% text overflows** in the onboarding header and primary action.

**The lesson, for future batches:** an analyzer-clean push is not evidence that code
runs. In Batch 4 the analyzer gate went green while the feature was entirely broken on
first use. Where a batch touches persistence, the tests that exercise it must run
before the batch is called implemented — which is also why the migration tests are
written against a real SQLite file rather than a fake.

---

## TD-010 — Drift stores date columns at second precision

**Status:** Known limitation, no action.
**Raised:** Batch 4, discovered while writing the migration tests.

Drift writes an integer date column as epoch **seconds** and reads it back with
`DateTime.fromMillisecondsSinceEpoch(seconds * 1000)` (drift 2.31
`SqlTypes.mapToSqlVariable` / `_readDateTime`). The default is therefore not
`storeDateTimeAsText`, so any sub-second component of a `DateTime` is lost on write.

Nothing in the app reads a timestamp back to compare it: `updated_at` orders Recent
Projects and `app_settings.updated_at` is bookkeeping. The migration test compares at
stored precision, which is exact rather than a widened tolerance — asserting
millisecond equality would be asserting precision the schema never had.

**If a future feature needs sub-second ordering** (undo history, sync conflict
resolution), switching to `storeDateTimeAsText` is a schema change requiring its own
migration, not a silent option flip: existing integer values would need converting.

---

## TD-011 — An unreadable settings row leaves onboarding unoffered

**Status:** Open, accepted as safe.
**Raised:** Batch 4 correction, 14 December 2026.

The first-launch gate treats "settings could not be read" as "no opinion" — the
same as "not yet known" — so the app stays on Home. That is safe: nothing shows a
first-run welcome to a returning user, and nothing crashes. But if the settings row
is genuinely corrupt or unreadable for good, onboarding is never offered and the
gate never acts.

Not made a blocker: the database is app-private, the row is written only by this
app through a single validated path, and the realistic failure (a read that simply
has not landed yet) resolves itself. Recorded so the behaviour is a decision rather
than an accident. If a future batch adds health-checking of the database, this is
where to revisit it.

Covered by a test in `app/test/features/onboarding/first_launch_gate_test.dart`
("an unreadable settings row does not trap the user").

---

## TD-012 — The CupertinoIcons font warning at release build

**Status:** Known, no action; nothing in the project references the font.
**Raised:** 14 December 2026, from the owner's release APK build log.

### What the build prints

```
Expected to find fonts for (MaterialIcons, packages/cupertino_icons/CupertinoIcons),
but found (MaterialIcons). This usually means you are referring to font families in
an IconData class but not including them in the assets section of your pubspec.yaml,
are missing the package that would include them, or are missing
"uses-material-design: true".
```

It is a `printStatus` notice from Flutter's own icon tree shaker
(`flutter_tools/lib/src/build_system/targets/icon_tree_shaker.dart`), not an error.
The build exits 0, `MaterialIcons` is still tree-shaken, and the font is
intentionally not bundled.

### Why it happens

The app does not use `CupertinoIcons`. Verified: zero matches across `app/lib`,
`app/test`, `app/tool`, `pubspec.yaml`, and the `lib/` directory of every one of the
102 locked packages present in the pub cache; the app imports
`package:flutter/material.dart` and never `package:flutter/cupertino.dart`.

The reference the tree shaker sees comes from Flutter itself and from `go_router`
(which imports `package:flutter/cupertino.dart` for its Cupertino page builder).
Material's adaptive widgets and Flutter's Cupertino library carry
`CupertinoIcons.*` constants, so those `IconData`s are in the kernel even though
this app never renders them.

### Why no change was made

The fix Flutter's message suggests — add `cupertino_icons` — would add a new direct
dependency and bundle a font (≈250 KB) for a family the app never draws. The
documented alternative is to keep the default code-point fallback the tree shaker
already applies to this family, which is what happens today.

### When to revisit

If a future batch renders an actual `CupertinoIcons` glyph on Android, or adopts an
adaptive Cupertino widget that does, add `cupertino_icons` in that same batch.

---

## TD-013 — file_picker 10.3.10 is pinned for `android.builtInKotlin=false`

**Status:** Superseded the same day — `file_picker` is now `^13.6.3`; see the closing note. Kept as the record of why 10.3.10 was rejected.
**Raised:** 14 December 2026, with the compileSdk-36 correction
(`docs/phase-01/batch-5-android-build-correction.md`).

### The pin

`file_picker` is `^10.3.10` because that is the newest non-retracted 10.3.x that
compiles with `flutter.compileSdkVersion` (36). 10.3.11 is retracted. 11.0.0
breaks the `FilePicker.platform` instance API, and 11.0.1+ applies the Kotlin Gradle
Plugin only when AGP < 9 — which leaves its Kotlin sources uncompiled on this
app's AGP 9 + `android.builtInKotlin=false` build (that regression is upstream
issue #1973, and 10.3.10 is the downgrade target named there).

### Why it is debt

10.3.10's `android/build.gradle` applies `org.jetbrains.kotlin.android`
**unconditionally**. That is what the current build needs, but it is the opposite of
what built-in Kotlin needs: if `android.builtInKotlin=true` is ever set (the built-in Kotlin
migration Flutter documents for AGP 9), the plugin's Kotlin plugin will collide with AGP's built-in Kotlin, as it does for every plugin that still applies
KGP. Flutter's `detectApplyingKotlinGradlePlugin` already warns about exactly this
class of plugin.

### What unblocks it

Move to a file_picker version that no longer applies KGP (11.0.1+ on AGP 9, with
the static `FilePicker.pickFiles()`/`FilePicker.saveFile()` API that the gateway
must be rewritten for), in the same batch that flips `android.builtInKotlin`.
Not before: doing either half alone breaks the release build.

### Carried risk

`file_picker` 10.3.10 ships a consumer keep rule for the whole
`org.apache.tika.**` package (Tika is used for MIME detection in `saveFile`). It
makes the release APK keep those classes. That is the plugin's rule, not the
app's; upstream's request to narrow it (#2195) is not in 10.3.10. The app adds only
the one missing `-dontwarn javax.xml.stream.XMLStreamException` rule that 11.0.0
carries (PR #1968).

**Closing note — 14 December 2026:** CVE-2026-38093 makes every release through
10.3.10 unacceptable, so the pin is gone: `file_picker` is `^13.6.3`. The AGP<9
Kotlin gate above still exists in 11.x, but this app does not use 11.x;
`android_file_picker` (what 13.6.3 resolves on Android) reads the
`android.builtInKotlin` property itself and applies the Kotlin plugin when it is
`false` — this build's configuration — so the "move both halves together"
coupling below no longer applies, and the collision risk in "Why it is debt"
left with Tika and the unconditional KGP. Full reasoning:
`batch-5-android-build-correction.md` §10.
